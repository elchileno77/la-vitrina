"""Utilidades compartidas de las personas (PV-433): mallas en numpy, subdivisión, relleno de UV y escritor GLB.

Espacios: las mallas se construyen en el de Blender (Z arriba, mirando a -Y, izquierda en +X) y se escriben en el
de glTF y del juego (Y arriba, mirando a +Z, izquierda en +X) con `to_gltf`.
"""
import json
import struct

import numpy as np


class Mesh:
    """Malla con UV por esquina. co (V,3) · faces [tuplas] · uv (por cara, lista de (n,2)) · w (V, huesos)."""

    def __init__(self, co, faces, uv=None, w=None):
        self.co = np.asarray(co, float).reshape(-1, 3)
        self.faces = [tuple(int(i) for i in f) for f in faces]
        self.uv = uv if uv is not None else [np.zeros((len(f), 2)) for f in self.faces]
        self.w = w

    def copy(self):
        return Mesh(self.co.copy(), self.faces, [u.copy() for u in self.uv], None if self.w is None else self.w.copy())

    def keep(self, face_mask):
        """Submalla con las caras marcadas, sin vértices sueltos. `self.origin` guarda los índices de origen."""
        faces = [f for f, k in zip(self.faces, face_mask) if k]
        used = np.unique(np.concatenate([np.array(f) for f in faces]))
        remap = np.full(len(self.co), -1); remap[used] = np.arange(len(used))
        m = Mesh(self.co[used], [tuple(remap[list(f)]) for f in faces],
                 [u.copy() for u, k in zip(self.uv, face_mask) if k], None if self.w is None else self.w[used])
        m.origin = used
        return m

    def triangles(self):
        """(T,3) índices y (T,3,2) uv, en abanico."""
        t, u = [], []
        for f, uv in zip(self.faces, self.uv):
            for k in range(1, len(f) - 1):
                t.append((f[0], f[k], f[k + 1])); u.append((uv[0], uv[k], uv[k + 1]))
        return np.array(t, int).reshape(-1, 3), np.array(u, float).reshape(len(t), 3, -1)

    def normals(self):
        t, _ = self.triangles()
        a, b, c = (self.co[t[:, k]] for k in range(3))
        fn = np.cross(b - a, c - a)
        n = np.zeros_like(self.co)
        for k in range(3):
            np.add.at(n, t[:, k], fn)
        return unit(n)

    def edges(self):
        """Aristas únicas (E,2) y cuántas caras las comparten."""
        e = np.concatenate([np.stack([np.array(f), np.roll(f, -1)], 1) for f in self.faces])
        return np.unique(np.sort(e, 1), axis=0, return_counts=True)

    def boundary_loops(self):
        """Bordes abiertos como listas ordenadas de vértices, siguiendo el sentido de las caras."""
        count = {}
        for f in self.faces:
            for a, b in zip(f, f[1:] + f[:1]):
                count[(a, b)] = 1
        nxt = {a: b for a, b in count if (b, a) not in count}
        loops = []
        while nxt:
            a = next(iter(nxt)); loop = [a]; b = nxt.pop(a)
            while b != a and b in nxt:
                loop.append(b); b = nxt.pop(b)
            loops.append(loop)
        return loops


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def smoothstep(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def merge(meshes):
    co, faces, uv, w, off = [], [], [], [], 0
    for m in meshes:
        co.append(m.co); w.append(m.w); uv += m.uv
        faces += [tuple(i + off for i in f) for f in m.faces]
        off += len(m.co)
    return Mesh(np.concatenate(co), faces, uv, None if w[0] is None else np.concatenate(w))


def subdivide(m, smooth=True):
    """Un nivel de Catmull-Clark (bordes abiertos suaves); pesos y UV se interpolan en forma lineal.

    Los vértices originales conservan su índice: primero ellos, luego aristas y luego caras.
    """
    nv, nf = len(m.co), len(m.faces)
    key, fe = {}, []
    for f in m.faces:
        row = []
        for a, b in zip(f, f[1:] + f[:1]):
            row.append(key.setdefault((min(a, b), max(a, b)), len(key)))
        fe.append(row)
    E = np.array(list(key)); ne = len(E)
    fp = np.array([m.co[list(f)].mean(0) for f in m.faces])
    cnt, fsum = np.zeros(ne), np.zeros((ne, 3))
    for i, row in enumerate(fe):
        for e in row:
            cnt[e] += 1; fsum[e] += fp[i]
    mid = (m.co[E[:, 0]] + m.co[E[:, 1]]) / 2
    ep, vp = mid.copy(), m.co.copy()
    if smooth:
        inner = cnt == 2
        ep[inner] = (m.co[E[inner, 0]] + m.co[E[inner, 1]] + fsum[inner]) / 4
        n, F, R = np.zeros(nv), np.zeros((nv, 3)), np.zeros((nv, 3))
        val = np.zeros(nv)
        for i, f in enumerate(m.faces):
            for v in f:
                n[v] += 1; F[v] += fp[i]
        for k in (0, 1):
            np.add.at(R, E[:, k], mid); np.add.at(val, E[:, k], 1)
        on = np.zeros(nv, bool); on[E[~inner].ravel()] = True
        i = ~on & (n > 0)
        N = n[i][:, None]
        vp[i] = (F[i] / N + 2 * R[i] / val[i][:, None] + (N - 3) * m.co[i]) / N
        B = np.zeros((nv, 3)); nb = np.zeros(nv)
        for k in (0, 1):
            np.add.at(B, E[~inner][:, k], m.co[E[~inner][:, 1 - k]]); np.add.at(nb, E[~inner][:, k], 1)
        b = on & (nb == 2)
        vp[b] = m.co[b] * .75 + B[b] / 8
    co = np.concatenate([vp, ep, fp])
    w = None
    if m.w is not None:
        w = np.concatenate([m.w, (m.w[E[:, 0]] + m.w[E[:, 1]]) / 2, np.array([m.w[list(f)].mean(0) for f in m.faces])])
    faces, uv = [], []
    for i, (f, row, u) in enumerate(zip(m.faces, fe, m.uv)):
        c, k = u.mean(0), len(f)
        for j in range(k):
            faces.append((f[j], nv + row[j], nv + ne + i, nv + row[j - 1]))
            uv.append(np.array([u[j], (u[j] + u[(j + 1) % k]) / 2, c, (u[j] + u[j - 1]) / 2]))
    return Mesh(co, faces, uv, w)


# ---------------------------------------------------------------------------------------------------------------
# Textura: valores por esquina llevados a la imagen.

def rasterize(uv, values, size):
    """Rellena los triángulos `uv` (T,3,2; v hacia arriba) con `values` (T,3,C). Devuelve (imagen HxWxC, máscara)."""
    C = values.shape[2]
    img, mask = np.zeros((size, size, C)), np.zeros((size, size), bool)
    p = uv * [size, -size] + [0, size] - .5
    lo = np.clip(np.floor(p.min(1)).astype(int), 0, size - 1)
    hi = np.clip(np.ceil(p.max(1)).astype(int), 0, size - 1)
    for i in range(len(p)):
        a, b, c = p[i]
        det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(det) < 1e-9:
            continue
        x0, y0 = lo[i]; x1, y1 = hi[i] + 1
        X, Y = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
        l1 = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / det
        l2 = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / det
        l0 = 1 - l1 - l2
        ok = (l0 > -.01) & (l1 > -.01) & (l2 > -.01)
        if not ok.any():
            continue
        yy, xx = Y[ok], X[ok]
        img[yy, xx] = l0[ok][:, None] * values[i, 0] + l1[ok][:, None] * values[i, 1] + l2[ok][:, None] * values[i, 2]
        mask[yy, xx] = True
    return img, mask


def corner_values(m, per_vertex):
    """Valores por vértice → (uv, valores por esquina) listos para rasterize()."""
    t, u = m.triangles()
    return u, np.asarray(per_vertex, float)[t]


def tangents(m):
    """Tangentes por esquina (T, B) según los ejes u y v de la imagen: B apunta hacia abajo de la imagen (+v de glTF)."""
    t, u = m.triangles()
    a, b, c = (m.co[t[:, k]] for k in range(3))
    d1, d2, e1, e2 = u[:, 1] - u[:, 0], u[:, 2] - u[:, 0], b - a, c - a
    det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    s = np.where(np.abs(det) < 1e-12, 0, 1 / np.where(np.abs(det) < 1e-12, 1, det))[:, None]
    return (e1 * d2[:, 1:] - e2 * d1[:, 1:]) * s, -(e2 * d1[:, :1] - e1 * d2[:, :1]) * s


def dilate(img, mask, steps=12):
    """Extiende los bordes de las islas para que el filtrado no traiga el fondo."""
    img, mask = img.copy(), mask.copy()
    for _ in range(steps):
        acc, n = np.zeros_like(img), np.zeros(mask.shape)
        for ax, d in ((0, 1), (0, -1), (1, 1), (1, -1)):
            mm = np.roll(mask, d, ax)
            acc += np.roll(img, d, ax) * mm[..., None]; n += mm
        new = ~mask & (n > 0)
        img[new] = acc[new] / n[new][:, None]
        mask |= new
    if (~mask).any():
        img[~mask] = img[mask].mean(0)
    return img


def edge_distance(mask, steps):
    """Distancia en píxeles al borde de la isla, hasta `steps`."""
    d, cur = np.full(mask.shape, float(steps)), mask.copy()
    for k in range(steps):
        er = cur & np.roll(cur, 1, 0) & np.roll(cur, -1, 0) & np.roll(cur, 1, 1) & np.roll(cur, -1, 1)
        d[cur & ~er] = k
        cur = er
    d[~mask] = 0
    return d


def value_noise(p, freq, seed=0):
    """Ruido de valor 3D suave en [-1, 1] para puntos (...,3)."""
    q = np.asarray(p, float) * freq + 1000.
    i = np.floor(q).astype(np.int64); f = q - i; f = f * f * (3 - 2 * f)
    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                h = (i[..., 0] + dx) * 374761393 + (i[..., 1] + dy) * 668265263 + (i[..., 2] + dz) * 2147483647 + seed * 1274126177
                h = (h ^ (h >> 13)) * 1274126177
                h = ((h ^ (h >> 16)) & 0xffff) / 32767.5 - 1
                out = out + h * (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) * (f[..., 2] if dz else 1 - f[..., 2])
    return out


def fbm(p, freq, octaves=4, seed=0):
    return sum(value_noise(p, freq * 2 ** k, seed + k) / 2 ** k for k in range(octaves)) / (2 - 2 ** (1 - octaves))


# ---------------------------------------------------------------------------------------------------------------
# GLB: solo lo que entiende src/puma/glbLoader.js (sin extensiones, sin intercalar).

def to_gltf(v):
    v = np.asarray(v, float)
    return np.stack([v[..., 0], v[..., 2], -v[..., 1]], -1)


class GlbWriter:
    def __init__(self, generator):
        self.j = dict(asset=dict(version='2.0', generator=generator), scene=0, scenes=[dict(nodes=[])], nodes=[],
                      meshes=[], materials=[], accessors=[], bufferViews=[], buffers=[{}])
        self.b = bytearray()

    def view(self, data, target=None):
        while len(self.b) % 4:
            self.b.append(0)
        v = dict(buffer=0, byteOffset=len(self.b), byteLength=len(data))
        if target:
            v['target'] = target
        self.b += data
        self.j['bufferViews'].append(v)
        return len(self.j['bufferViews']) - 1

    def accessor(self, a, kind, target=None, normalized=False, bounds=False, shared=None):
        types = {'uint8': 5121, 'int16': 5122, 'uint16': 5123, 'uint32': 5125, 'float32': 5126}
        if shared is None:
            acc = dict(bufferView=self.view(a.tobytes(), target))
        else:      # varios accesores en una sola vista (índice, bytes): menos JSON
            acc = dict(bufferView=shared[0], byteOffset=len(shared[1])); shared[1].extend(a.tobytes())
        acc.update(componentType=types[a.dtype.name], count=len(a), type=kind)
        if normalized:
            acc['normalized'] = True
        if bounds:
            f = a.reshape(len(a), -1)
            acc['min'], acc['max'] = [float(x) for x in f.min(0)], [float(x) for x in f.max(0)]
        self.j['accessors'].append(acc)
        return len(self.j['accessors']) - 1

    def material(self, name, color_srgb, roughness, base=None, normal=None, double=False):
        """`base` y `normal`: (bytes, mime). El color va en baseColorFactor, en espacio lineal, como manda glTF."""
        c = np.array([int(color_srgb[i:i + 2], 16) / 255 for i in (0, 2, 4)])
        lin = np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
        pbr = dict(baseColorFactor=[round(float(x), 5) for x in lin] + [1], metallicFactor=0, roughnessFactor=roughness)
        m = dict(name=name, pbrMetallicRoughness=pbr)
        if base:
            pbr['baseColorTexture'] = dict(index=self.texture(name + '-color', *base))
        if normal:
            m['normalTexture'] = dict(index=self.texture(name + '-normal', *normal))
        if double:
            m['doubleSided'] = True
        self.j['materials'].append(m)
        return len(self.j['materials']) - 1

    def texture(self, name, data, mime):
        for k in ('images', 'textures'):
            self.j.setdefault(k, [])
        self.j['images'].append(dict(name=name, mimeType=mime, bufferView=self.view(data)))
        self.j['textures'].append(dict(source=len(self.j['images']) - 1))
        return len(self.j['textures']) - 1

    def node(self, **kw):
        self.j['nodes'].append(kw)
        return len(self.j['nodes']) - 1

    def skinned_mesh(self, m, material):
        """Primitiva con piel; separa los vértices por esquina (UV) y guarda 4 influencias en 8 bits."""
        t, u = m.triangles()
        nor = getattr(m, 'nor', None)      # el pelo trae normales suaves propias
        nor = m.normals() if nor is None else nor
        key = np.concatenate([t.reshape(-1, 1), np.round(u.reshape(-1, 2) * 8192)], 1)
        _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
        inv = inv.ravel(); vi = t.reshape(-1)[first]; uv = u.reshape(-1, 2)[first]
        order = np.argsort(-m.w[vi], 1, kind='stable')[:, :4]
        ww = np.take_along_axis(m.w[vi], order, 1)
        ww = ww / np.maximum(ww.sum(1, keepdims=True), 1e-9)
        q = np.round(ww * 255).astype(int); q[:, 0] += 255 - q.sum(1)
        order = np.where(q > 0, order, 0)
        idx = inv.reshape(-1, 3)
        idx = idx[(idx[:, 0] != idx[:, 1]) & (idx[:, 1] != idx[:, 2]) & (idx[:, 0] != idx[:, 2])]
        itype = np.uint16 if len(vi) < 65535 else np.uint32
        attr = dict(POSITION=self.accessor(to_gltf(m.co[vi]).astype(np.float32), 'VEC3', 34962, bounds=True),
                    NORMAL=self.accessor(to_gltf(nor[vi]).astype(np.float32), 'VEC3', 34962),
                    TEXCOORD_0=self.uv(np.stack([uv[:, 0], 1 - uv[:, 1]], 1)),
                    JOINTS_0=self.accessor(order.astype(np.uint8), 'VEC4', 34962),
                    WEIGHTS_0=self.accessor(q.astype(np.uint8), 'VEC4', 34962, normalized=True))
        prim = dict(attributes=attr, indices=self.accessor(idx.reshape(-1).astype(itype), 'SCALAR', 34963), material=material)
        return prim, len(idx), len(vi)

    def uv(self, u):
        """UV en 16 bits cuando cabe en [0, 1]; el casquete del pelo repite la textura y va en 32."""
        if u.min() >= 0 and u.max() <= 1:
            return self.accessor(np.round(u * 65535).astype(np.uint16), 'VEC2', 34962, normalized=True)
        return self.accessor(u.astype(np.float32), 'VEC2', 34962)

    def animation(self, name, channels):
        """channels: [(nodo, 'rotation'|'translation', tiempos, valores)]. Las rotaciones van en 16 bits."""
        samplers, out, times = [], [], {}
        shared = (len(self.j['bufferViews']), bytearray())
        for node, path, t, v in channels:
            k = t.tobytes()
            if k not in times:
                times[k] = self.accessor(t.astype(np.float32), 'SCALAR', bounds=True, shared=shared)
            if path == 'rotation':
                acc = self.accessor(np.round(v * 32767).astype(np.int16), 'VEC4', normalized=True, shared=shared)
            else:
                acc = self.accessor(v.astype(np.float32), 'VEC3', shared=shared)
            samplers.append(dict(input=times[k], output=acc, interpolation='LINEAR'))
            out.append(dict(sampler=len(samplers) - 1, target=dict(node=node, path=path)))
        self.view(bytes(shared[1]))
        self.j.setdefault('animations', []).append(dict(name=name, channels=out, samplers=samplers))

    def save(self, path):
        while len(self.b) % 4:
            self.b.append(0)
        self.j['buffers'][0]['byteLength'] = len(self.b)
        head = json.dumps(self.j, separators=(',', ':')).encode()
        head += b' ' * (-len(head) % 4)
        with open(path, 'wb') as f:
            f.write(struct.pack('<III', 0x46546c67, 2, 28 + len(head) + len(self.b)))
            f.write(struct.pack('<II', len(head), 0x4e4f534a) + head)
            f.write(struct.pack('<II', len(self.b), 0x004e4942) + bytes(self.b))


def read_glb(path):
    """JSON y lector de accesores de un GLB, para tomar las animaciones de origen."""
    data = open(path, 'rb').read()
    n = struct.unpack_from('<I', data, 12)[0]
    j = json.loads(data[20:20 + n]); binary = data[28 + n:]
    types = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
    size = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4, MAT4=16)

    def read(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]
        r = np.frombuffer(binary, types[a['componentType']], a['count'] * size[a['type']], v.get('byteOffset', 0) + a.get('byteOffset', 0))
        r = r.reshape(a['count'], -1)
        return r / np.iinfo(r.dtype).max if a.get('normalized') else r.astype(float)
    return j, read
