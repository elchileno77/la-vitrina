"""Lectura de los cuerpos base CC0 (rama local insumos/personas) como mallas numpy (PV-433)."""
import os

import numpy as np

from people_common import Mesh, unit
from people_rig import TABLE, joints, spine_weights

# Tramos de vértices de la malla hm08 de MakeHuman.
BODY = (0, 13379)
EYES = ((14598, 14669), (14670, 14741))
SUIT = (15328, 18001)          # malla auxiliar lisa tipo calza: base de la ropa


class Base:
    """Cuerpo base: `body`, `suit` (Mesh con pesos en el orden de people_rig.NAMES), grupos, articulaciones y ojos."""

    def __init__(self, path, lift=0.):
        """`lift` levanta todo el cuerpo (alto de la suela de las botas)."""
        import bpy
        bpy.ops.wm.open_mainfile(filepath=os.path.abspath(path), load_ui=False, use_scripts=False)
        ob = next(o for o in bpy.data.objects if o.type == 'MESH')
        me = ob.data
        n = len(me.vertices)
        co = np.empty(n * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
        co[:, 2] += lift
        groups = [g.name for g in ob.vertex_groups]
        w = np.zeros((n, len(groups)))
        for v in me.vertices:
            for g in v.groups:
                w[v.index, g.group] = g.weight
        self.groups = {k: w[:, i] for i, k in enumerate(groups)}
        uvl = np.array([u.vector[:] for u in me.uv_layers[0].uv])
        faces = [tuple(p.vertices) for p in me.polygons]
        uvs = [uvl[p.loop_start:p.loop_start + p.loop_total].copy() for p in me.polygons]
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        self.J, self.tips = joints(co)
        W = np.stack([self.groups.get(r[1], np.zeros(n)) for r in TABLE], 1)   # Root no tiene peso
        W = spine_weights(W, co, self.J)
        W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
        self.full = Mesh(co, faces, uvs, W)
        self.body, self.suit = self.part(*BODY), self.part(*SUIT)
        self.eyes = [(co[a:b + 1].min(0) + co[a:b + 1].max(0)) / 2 for a, b in EYES]
        self.eye_radius = float(np.ptp(co[EYES[0][0]:EYES[0][1] + 1, 0]) / 2)
        self.top = co[:BODY[1] + 1, 2].max()

    def part(self, a, b):
        m = self.full.keep([a <= f[0] <= b for f in self.full.faces])
        return m


def to_object(m, name, with_uv=True):
    """Crea un objeto de Blender desde una Mesh (UV incluido)."""
    import bpy
    me = bpy.data.meshes.new(name)
    me.from_pydata(m.co.tolist(), [], m.faces)
    if with_uv:
        me.uv_layers.new(name='UV').uv.foreach_set('vector', np.concatenate(m.uv).astype(np.float32).ravel())
    me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def from_object(ob, evaluated=False):
    """Mesh (sin pesos) desde un objeto de Blender; con `evaluated`, después de sus modificadores."""
    import bpy
    src = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()) if evaluated else ob
    me = src.to_mesh() if evaluated else ob.data
    co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', co)
    uv = [np.zeros((p.loop_total, 2)) for p in me.polygons]
    if me.uv_layers:
        L = np.empty(len(me.loops) * 2); me.uv_layers[0].uv.foreach_get('vector', L); L = L.reshape(-1, 2)
        uv = [L[p.loop_start:p.loop_start + p.loop_total].copy() for p in me.polygons]
    m = Mesh(co, [tuple(p.vertices) for p in me.polygons], uv)
    if evaluated:
        src.to_mesh_clear()
    return m


class Surface:
    """Consultas sobre una malla: punto más cercano, rayos y pesos interpolados."""

    def __init__(self, m):
        from mathutils.bvhtree import BVHTree
        self.m = m
        self.t, _ = m.triangles()
        self.tree = BVHTree.FromPolygons(m.co.tolist(), self.t.tolist())
        self.n = m.normals()

    def nearest(self, p):
        """(punto, normal suave, triángulo, baricéntricas) de cada punto."""
        loc, tri = [], []
        for q in p:
            a, _, i, _ = self.tree.find_nearest(q)
            loc.append(a[:]); tri.append(i)
        loc, tri = np.array(loc), np.array(tri)
        b = self.bary(loc, tri)
        return loc, unit((self.n[self.t[tri]] * b[..., None]).sum(1)), tri, b

    def bary(self, p, tri):
        a, b, c = (self.m.co[self.t[tri][:, k]] for k in range(3))
        v0, v1, v2 = b - a, c - a, p - a
        d00, d01, d11 = (v0 * v0).sum(1), (v0 * v1).sum(1), (v1 * v1).sum(1)
        d20, d21 = (v2 * v0).sum(1), (v2 * v1).sum(1)
        den = np.maximum(d00 * d11 - d01 * d01, 1e-18)
        v, w = (d11 * d20 - d01 * d21) / den, (d00 * d21 - d01 * d20) / den
        r = np.clip(np.stack([1 - v - w, v, w], 1), 0, 1)
        return r / r.sum(1, keepdims=True)

    def weights(self, p):
        _, _, tri, b = self.nearest(p)
        return (self.m.w[self.t[tri]] * b[..., None]).sum(1)

    def ray(self, o, d, far=10.):
        """(punto, normal) del primer choque o None."""
        a, n, i, _ = self.tree.ray_cast(tuple(o), tuple(d), far)
        return None if a is None else (np.array(a), self.n[self.t[i]].mean(0))


def occlusion(m, rays=24, reach=.12, extra=None, seed=3):
    """Oclusión ambiental por vértice en [0, 1] (1 = despejado)."""
    from mathutils.bvhtree import BVHTree
    rng = np.random.default_rng(seed)
    meshes = [m] + (extra or [])
    trees = [BVHTree.FromPolygons(q.co.tolist(), q.triangles()[0].tolist()) for q in meshes]
    n = m.normals(); out = np.zeros(len(m.co))
    dirs = unit(rng.normal(size=(rays, 3)))
    for i, (p, k) in enumerate(zip(m.co, n)):
        d = unit(dirs + k * 1.02)
        o = p + k * .0015
        s = 0
        for q in d:
            hit = min((h for h in (t.ray_cast(tuple(o), tuple(q), reach)[3] for t in trees) if h is not None), default=reach)
            s += min(hit / reach, 1)
        out[i] = s / rays
    return out
