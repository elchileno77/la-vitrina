"""Ropa de trekking de las personas (PV-433): chaqueta, pantalón, botas y detalles (cierres y cordones).

La chaqueta y el pantalón salen de la calza auxiliar del insumo: se cortan, se separan en moldes (costuras), se
sueltan del cuerpo y se simulan como tela para que las arrugas sean reales. La malla simulada fina se hornea en la
textura de normales de la malla final, más liviana.
"""
import numpy as np

from people_base import Surface, from_object, to_object
from people_common import Mesh, merge, smoothstep, subdivide, unit
from people_rig import INDEX, NAMES

ARM = [i for i, n in enumerate(NAMES) if 'Arm' in n or 'Hand' in n]
SOLE = .027            # alto de la suela: todo el cuerpo se levanta esto


# ---------------------------------------------------------------------------------------------------------------
# Corte y moldes.

def clip(m, point, normal, where=None, snap=.005):
    """Recorta por un plano (queda el lado de `normal`), solo en los vértices `where`. Interpola UV y pesos."""
    co = m.co.copy()
    n = unit(np.asarray(normal, float)); d = (co - point) @ n
    if where is not None:
        d = np.where(where, d, 1.)
    near = np.abs(d) < snap
    if where is not None:
        near &= where
    co[near] -= d[near, None] * n; d[near] = 0
    cos, ws, cut = [co], [m.w], {}
    total = [len(co)]

    def crossing(a, b):
        k = (min(a, b), max(a, b))
        if k not in cut:
            t = d[k[0]] / (d[k[0]] - d[k[1]])
            cos.append((co[k[0]] * (1 - t) + co[k[1]] * t)[None]); ws.append((m.w[k[0]] * (1 - t) + m.w[k[1]] * t)[None])
            cut[k] = total[0]; total[0] += 1
        return cut[k]
    faces, uv = [], []
    for f, u in zip(m.faces, m.uv):
        s = d[list(f)]
        if (s >= 0).all():
            if (s > 0).any():
                faces.append(f); uv.append(u)
            continue
        if (s <= 0).all():
            continue
        g, gu = [], []
        for i in range(len(f)):
            j = (i + 1) % len(f)
            if s[i] >= 0:
                g.append(f[i]); gu.append(u[i])
            if s[i] * s[j] < 0:
                t = s[i] / (s[i] - s[j])
                g.append(crossing(f[i], f[j])); gu.append(u[i] * (1 - t) + u[j] * t)
        if len(g) >= 3:
            faces.append(tuple(g)); uv.append(np.array(gu))
    out = Mesh(np.concatenate(cos), faces, uv, np.concatenate(ws))
    return out.keep([True] * len(faces))


def unwrap(m, labels, margin=.012, box=(0, 0, 1, 1)):
    """UV por moldes: cada par de caras con distinta etiqueta queda separado por una costura."""
    import bpy
    ob = to_object(m, 'molde')
    me = ob.data
    owner = {}
    for i, f in enumerate(m.faces):
        for a, b in zip(f, f[1:] + f[:1]):
            owner.setdefault((min(a, b), max(a, b)), []).append(i)
    seam = np.zeros(len(me.edges), bool)
    for e in me.edges:
        o = owner[tuple(sorted(e.vertices))]
        seam[e.index] = len(o) == 2 and labels[o[0]] != labels[o[1]]
    me.edges.foreach_set('use_seam', seam.tolist())
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.unwrap(method='ANGLE_BASED', margin=margin)
    bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(rotate=True, margin=margin)
    bpy.ops.object.mode_set(mode='OBJECT')
    uv = from_object(ob).uv
    bpy.data.objects.remove(ob, do_unlink=True)
    all_ = np.concatenate(uv); lo, span = all_.min(0), np.ptp(all_, 0).max()
    lo2, size = np.array(box[:2]), np.array(box[2:]) - np.array(box[:2])
    return [margin + (u - lo) / span * (1 - 2 * margin) * size + lo2 for u in uv]


def face_mean(m, v):
    return np.array([v[list(f)].mean(0) for f in m.faces])


# ---------------------------------------------------------------------------------------------------------------
# Tela.

def simulate(m, body, pin, firm, frames=30, loosen=.05, gap=.004, gravity=1., bend=.4):
    """Simula `m` como tela sobre `body` (Mesh). pin (V,) en [0,1]. Devuelve los vértices finales."""
    import bpy
    sc = bpy.context.scene
    sc.frame_start, sc.frame_end = 1, frames
    col = to_object(body, 'cuerpo-col', False)
    c = col.modifiers.new('col', 'COLLISION')
    col.collision.thickness_outer = gap; col.collision.cloth_friction = 12
    ob = to_object(m, 'tela', False)
    g = ob.vertex_groups.new(name='pin')
    for i in np.nonzero(pin > 0)[0]:
        g.add([int(i)], float(pin[i]), 'REPLACE')
    mod = ob.modifiers.new('tela', 'CLOTH'); s = mod.settings
    s.quality = 5; s.mass = .25; s.air_damping = 4
    s.tension_stiffness = s.compression_stiffness = 18; s.shear_stiffness = 6; s.bending_stiffness = bend
    s.tension_damping = s.compression_damping = 12
    s.vertex_group_mass = 'pin'; s.pin_stiffness = 1.5
    # Tela sobrante (arrugas) en el cuerpo de la prenda, pero no en los bordes: basta, puños y cuello quedan parejos.
    k = ob.vertex_groups.new(name='firme')
    for i in np.nonzero(firm > 0)[0]:
        k.add([int(i)], float(firm[i]), 'REPLACE')
    s.shrink_min, s.shrink_max, s.vertex_group_shrink = -loosen, 0., 'firme'
    s.effector_weights.gravity = gravity
    mod.collision_settings.distance_min = gap; mod.collision_settings.collision_quality = 2
    mod.point_cache.frame_start, mod.point_cache.frame_end = 1, frames
    for f in range(1, frames + 1):
        sc.frame_set(f)
    out = from_object(ob, True).co
    bpy.data.objects.remove(ob, do_unlink=True); bpy.data.objects.remove(col, do_unlink=True)
    if not np.isfinite(out).all() or np.abs(out - m.co).max() > .25:
        raise RuntimeError('la tela se escapó del cuerpo')
    return out


def relax(m, steps=1, k=.5):
    """Suavizado laplaciano que no toca los bordes."""
    e, n = m.edges(); fixed = np.zeros(len(m.co), bool); fixed[e[n == 1].ravel()] = True
    for _ in range(steps):
        acc, cnt = np.zeros_like(m.co), np.zeros(len(m.co))
        for a in (0, 1):
            np.add.at(acc, e[:, a], m.co[e[:, 1 - a]]); np.add.at(cnt, e[:, a], 1)
        new = m.co * (1 - k) + acc / cnt[:, None] * k
        m.co[~fixed] = new[~fixed]
    return m


def rim(m, depth=.02, thick=.005):
    """Dobladillo: cada borde abierto vuelve hacia adentro, para que la prenda tenga grosor."""
    n = m.normals(); co, w, faces, uv = [m.co], [m.w], list(m.faces), list(m.uv)
    corner = {}
    for f, u in zip(m.faces, m.uv):
        for i, v in enumerate(f):
            corner[(v, f[(i + 1) % len(f)])] = (u[i], u[(i + 1) % len(f)])
    near = {}
    for f in m.faces:
        for a in f:
            near.setdefault(a, set()).update(f)
    base = len(m.co)
    for loop in m.boundary_loops():
        s = set(loop); L = len(loop)
        into = np.array([m.co[[q for q in near[v] if q not in s] or [v]].mean(0) - m.co[v] for v in loop])
        into = unit(sum(np.roll(into, k, 0) for k in range(-2, 3)))
        p = m.co[loop]
        co += [p - n[loop] * thick + into * thick * .3, p - n[loop] * thick * 1.2 + into * depth]
        w += [m.w[loop]] * 2
        for i in range(L):
            j = (i + 1) % L; a, b = loop[i], loop[j]
            if (a, b) not in corner:      # borde abierto que no cierra
                continue
            ua, ub = corner[(a, b)]
            r1, r2 = base, base + L
            faces += [(b, a, r1 + i, r1 + j), (r1 + j, r1 + i, r2 + i, r2 + j)]
            uv += [np.array([ub, ua, ua, ub])] * 2
        base += 2 * L
    return Mesh(np.concatenate(co), faces, uv, np.concatenate(w))


def decimate(m, tris):
    """Reduce a `tris` triángulos conservando UV; los pesos se toman de la malla de origen."""
    import bpy
    now = sum(len(f) - 2 for f in m.faces)
    if now <= tris:
        return m
    ob = to_object(m, 'reducir')
    t = ob.modifiers.new('t', 'TRIANGULATE')
    d = ob.modifiers.new('d', 'DECIMATE'); d.ratio = tris / now; d.use_collapse_triangulate = True
    out = from_object(ob, True)
    bpy.data.objects.remove(ob, do_unlink=True)
    out.w = Surface(m).weights(out.co)
    return out


def front_panel(m, parts):
    """Molde delantero (True) o trasero de cada cara: delante o detrás del eje de su parte (tronco, manga o pierna).

    `parts`: [(máscara de caras, dirección del eje)]. El eje local es el centro de cada tajada: costuras derechas.
    """
    c = face_mean(m, m.co); out = np.zeros(len(c), bool)
    for mask, axis in parts:
        axis = unit(np.asarray(axis, float)); f = np.array([0, -1., 0]); f = unit(f - axis * (f @ axis))
        s, d = c[mask] @ axis, c[mask] @ f
        for q, k in enumerate(np.nonzero(mask)[0]):
            near = d[np.abs(s - s[q]) < .03]
            out[k] = d[q] > (near.min() + near.max()) / 2
    side = {}
    for k, f in enumerate(m.faces):
        for p, q in zip(f, f[1:] + f[:1]):
            side.setdefault((min(p, q), max(p, q)), []).append(k)
    for _ in range(3):      # quita dientes: cada cara sigue a la mayoría de sus vecinas
        base = np.where(out, 1., -1.); vote = base * 1.5
        for o in side.values():
            if len(o) == 2:
                vote[o[0]] += base[o[1]]; vote[o[1]] += base[o[0]]
        out = vote > 0
    return out


def dist_to(co, pts):
    return np.array([np.sqrt(((pts - p) ** 2).sum(1).min()) for p in co])


class Garment:
    """high: malla fina simulada · low: malla final · rest: posición sin simular de los vértices finos."""

    def __init__(self, high, low, rest, hem):
        self.high, self.low, self.rest, self.hem = high, low, rest, hem


def finish(level0, offset, body, pin_of, sim, shape=None):
    m = level0.copy()
    m.co = m.co + m.normals() * offset(m)[:, None]
    l1 = subdivide(m); high = subdivide(l1)
    if shape is not None:
        high.co = high.co + high.normals() * shape(high.co)[:, None]
    rest = high.co.copy()
    edge = np.concatenate([high.co[l] for l in high.boundary_loops()])
    hem = dist_to(high.co, edge)
    high.co = simulate(high, body, pin_of(high, hem), 1 - smoothstep(.015, .075, hem), **sim)
    relax(high, 1, .35)
    low = Mesh(high.co[:len(l1.co)], l1.faces, l1.uv, l1.w)
    return Garment(high, rim(low), rest, hem)


def jacket(B):
    J, at = B.J, lambda n: B.J[INDEX[n]]
    s = B.suit
    arm = s.w[:, ARM].sum(1) > .5
    hem_z = at('LeftUpLeg')[2] - .045
    s = clip(s, (0, 0, hem_z), (0, 0, 1), ~arm)
    for side in ('Left', 'Right'):
        d = unit(at(side + 'Hand') - at(side + 'ForeArm'))
        mine = (s.w[:, ARM].sum(1) > .5) & (np.sign(s.co[:, 0]) == np.sign(d[0]))
        s = clip(s, at(side + 'Hand') + d * .012, -d, mine)
    neck = at('Neck')
    s = clip(s, (0, neck[1], neck[2] + .022), (0, .42, -1), s.co[:, 2] > neck[2] - .06)
    s = s.keep([True] * len(s.faces))
    sleeve = face_mean(s, s.w[:, ARM].sum(1)[:, None])[:, 0] > .5
    cx = face_mean(s, s.co)[:, 0]
    axis = at('LeftHand') - at('LeftArm')
    front = front_panel(s, [(~sleeve, (0, 0, 1)), (sleeve & (cx > 0), axis), (sleeve & (cx < 0), axis * (-1, 1, 1))])
    s.uv = unwrap(s, front * 1 + np.where(sleeve, np.where(cx > 0, 2, 4), 0))

    def offset(m):
        a = m.w[:, ARM].sum(1)
        waist = np.exp(-((m.co[:, 2] - at('Spine')[2]) / .07) ** 2)
        hip = 1 - smoothstep(hem_z, at('Spine')[2], m.co[:, 2])
        body = .0125 + .009 * waist + .010 * hip
        collar = smoothstep(neck[2] - .05, neck[2] - .005, m.co[:, 2])
        return (body * (1 - a) + .0105 * a) * (1 - collar) + .009 * collar

    def pin(m, hem):
        collar = smoothstep(neck[2] - .07, neck[2] - .035, m.co[:, 2])
        return np.clip(np.maximum(1.25 - hem / .02, 0) + collar, 0, 1)
    body = subdivide(B.suit); body.co = body.co + body.normals() * .009 * (body.co[:, 2] < at('Spine')[2])[:, None]
    g = finish(s, offset, body, pin, dict(loosen=.045, gravity=.5))
    g.hem_z = hem_z
    return g


def pocket_box(p, B):
    """Distancia con signo (negativa adentro) al bolsillo cargo de cada muslo, en metros sobre la tela."""
    k, h = B.J[INDEX['LeftLeg']], B.J[INDEX['LeftUpLeg']]
    z0 = k[2] + (h[2] - k[2]) * .48
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    t = (z - k[2]) / (h[2] - k[2])
    ang = np.arctan2(y - k[1] - (h[1] - k[1]) * t, x - k[0] - (h[0] - k[0]) * t)
    return np.maximum(np.abs(ang - .12) * .085 - .062, np.abs(z - z0) - .078), z - z0


def trousers(B):
    at = lambda n: B.J[INDEX[n]]
    s = B.suit.keep(face_mean(B.suit, B.suit.w[:, ARM].sum(1)[:, None])[:, 0] < .5)
    s = clip(s, (0, 0, at('Spine')[2] - .03), (0, 0, -1))
    ankle = at('LeftFoot')[2]
    s = clip(s, (0, at('LeftFoot')[1], ankle + .022), (0, -.25, 1))
    c = face_mean(s, s.co); knee, hip = at('LeftLeg'), at('LeftUpLeg')
    front = front_panel(s, [(c[:, 0] > 0, (0, 0, 1)), (c[:, 0] <= 0, (0, 0, 1))])
    s.uv = unwrap(s, front * 1 + (c[:, 0] > 0) * 2)

    def offset(m):
        z = m.co[:, 2]
        down = 1 - smoothstep(ankle + .02, hip[2] - .12, z)
        kneeish = np.exp(-((z - knee[2]) / .07) ** 2)
        return .007 + .019 * down - .004 * kneeish + .016 * (1 - smoothstep(ankle + .06, ankle + .17, z))

    def shape(p):
        d, _ = pocket_box(p, B)
        return .0055 * smoothstep(.004, -.006, d)

    def pin(m, hem):
        z = m.co[:, 2]
        return np.clip(smoothstep(hip[2] - .02, hip[2] + .05, z) + np.maximum(1.3 - hem / .016, 0), 0, 1)
    return finish(s, offset, subdivide(B.suit), pin, dict(loosen=.045, gravity=.9, bend=.6), shape)


# ---------------------------------------------------------------------------------------------------------------
# Botas.

def hull(p):
    p = sorted(map(tuple, p))
    def half(q):
        o = []
        for a in q:
            while len(o) > 1 and (o[-1][0] - o[-2][0]) * (a[1] - o[-2][1]) - (o[-1][1] - o[-2][1]) * (a[0] - o[-2][0]) <= 0:
                o.pop()
            o.append(a)
        return o[:-1]
    return np.array(half(p) + half(p[::-1]))


def resample(p, n):
    q = np.vstack([p, p[:1]]); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
    t = np.linspace(0, s[-1], n, endpoint=False)
    return np.stack([np.interp(t, s, q[:, k]) for k in range(q.shape[1])], 1)


def mirror(m):
    """Copia reflejada en X: intercambia los huesos de izquierda y derecha y conserva la UV."""
    swap = [INDEX[n.replace('Left', '#').replace('Right', 'Left').replace('#', 'Right')] for n in NAMES]
    return Mesh(m.co * (-1, 1, 1), [f[::-1] for f in m.faces], [u[::-1] for u in m.uv], m.w[:, swap])


def boot(B):
    """Bota izquierda de caña media con suela: (malla fina, malla final, posiciones de cordones)."""
    at = lambda n: B.J[INDEX[n]]
    foot, toe = at('LeftFoot'), at('LeftToeBase')
    s = B.suit.keep(face_mean(B.suit, B.suit.co)[:, 0] > 0)
    top = foot[2] + .070
    s = clip(s, (0, foot[1], top), (0, .12, -1))
    c = face_mean(s, s.co); n = face_mean(s, s.normals())
    heading = unit((toe - foot) * (1, 1, 0)); side = np.array([-heading[1], heading[0], 0])
    s.uv = unwrap(s, ((c - foot) @ side > 0) * 1 + (n[:, 2] < -.75) * 2, box=(0, .16, 1, 1))
    z = s.co[:, 2]; fwd = (s.co - foot) @ heading
    hidden = smoothstep(foot[2] + .026, foot[2] + .05, z)          # bajo el pantalón la caña va ceñida
    grow = .0085 + .004 * smoothstep(.08, .16, fwd) - .008 * hidden
    s.co = s.co + s.normals() * grow[:, None]
    s.co[:, 2] = np.maximum(s.co[:, 2], SOLE - .004)
    l1 = subdivide(s); high = subdivide(l1)
    e = dist_to(high.co, np.concatenate([high.co[l] for l in high.boundary_loops()]))
    high.co += high.normals() * (.002 * np.exp(-((e - .014) / .009) ** 2))[:, None]        # cuello acolchado
    upper = rim(Mesh(high.co[:len(l1.co)], l1.faces, l1.uv, l1.w), depth=.03, thick=.006)
    # Suela: contorno del pie visto desde arriba, en anillos.
    low = high.co[high.co[:, 2] < SOLE + .02][:, :2]
    ring = resample(hull(low), 36)
    for _ in range(2):
        ring = (np.roll(ring, 1, 0) + 2 * ring + np.roll(ring, -1, 0)) / 4
    ctr = ring.mean(0); out = unit(ring - ctr)
    along = (ring - foot[:2]) @ heading[:2]; t = (along - along.min()) / np.ptp(along)
    arch = np.exp(-((t - .36) / .07) ** 2) * .008; spring = .007 * smoothstep(.82, 1, t) + .003 * smoothstep(.1, 0, t)
    rows = [(SOLE + .011, .0015), (SOLE + .006, .005), (SOLE - .012, .0055), (.004, .003), (0, -.002)]
    co, faces, uv = [], [], []
    for k, (zz, o) in enumerate(rows):
        lug = .0018 * (np.arange(36) % 2) * (k in (2, 3))
        zc = zz + (arch + spring if k >= 3 else spring * .5 * (k == 2))
        co.append(np.column_stack([ring + out * (o - lug)[:, None], np.full(36, 0) + zc]))
    for k in range(len(rows) - 1):
        for i in range(36):
            j = (i + 1) % 36; a, b = k * 36, (k + 1) * 36
            faces.append((a + j, a + i, b + i, b + j))
            v = [.13 - .03 * k, .13 - .03 * (k + 1)]
            uv.append(np.array([((i + 1) / 36, v[0]), (i / 36, v[0]), (i / 36, v[1]), ((i + 1) / 36, v[1])]) * (.96, 1) + (.02, .01))
    last = (len(rows) - 1) * 36
    co.append(np.array([[*ctr, .002]])); mid = last + 36
    for i in range(36):
        faces.append((last + (i + 1) % 36, last + i, mid)); uv.append(np.full((3, 2), .02))
    sole = Mesh(np.concatenate(co), faces, uv)
    sole.w = np.zeros((len(sole.co), len(NAMES)))
    f = smoothstep(-.02, .025, (sole.co - toe) @ heading)
    sole.w[:, INDEX['LeftToeBase']] = f; sole.w[:, INDEX['LeftFoot']] = 1 - f
    for m in (upper, high, l1):
        f = smoothstep(-.02, .025, (m.co - toe) @ heading); g = smoothstep(foot[2] + .0, foot[2] + .07, m.co[:, 2])
        m.w = np.zeros((len(m.co), len(NAMES)))
        m.w[:, INDEX['LeftLeg']] = g; m.w[:, INDEX['LeftToeBase']] = (1 - g) * f; m.w[:, INDEX['LeftFoot']] = (1 - g) * (1 - f)
    return high, upper, sole, dict(foot=foot, toe=toe, heading=heading, side=side, top=top)


# ---------------------------------------------------------------------------------------------------------------
# Detalles: cintas y cordones pegados a una superficie.

def ribbon(points, normals, width, lift, weights):
    """Cinta con cantos, pegada a la superficie: sección de 4 puntos."""
    p, n = np.asarray(points), unit(np.asarray(normals))
    t = unit(np.gradient(p, axis=0)); b = unit(np.cross(t, n))
    sec = [(-.5, -.0015), (-.42, lift), (.42, lift), (.5, -.0015)]
    co = np.stack([p + b * width * x + n * z for x, z in sec], 1).reshape(-1, 3)
    faces = []
    for i in range(len(p) - 1):
        for k in range(3):
            a = 4 * i + k; faces.append((a, a + 1, a + 5, a + 4))
    m = Mesh(co, faces, w=np.repeat(weights, 4, 0))
    if (m.normals() * np.repeat(n, 4, 0)).sum() < 0:
        m.faces = [f[::-1] for f in m.faces]
    return m


def drape(surface, pts, direction):
    """Lleva puntos guía a la superficie con rayos en `direction`."""
    out = [surface.ray(np.asarray(p, float) - np.asarray(direction) * .5, direction, 1.) for p in pts]
    out = [o for o in out if o is not None]
    return np.array([o[0] for o in out]), np.array([o[1] for o in out])


def details(B, jk, bt, lite=False):
    """Cierre central, cierres de bolsillo, tirador y cordones de las botas, en una sola malla."""
    at = lambda n: B.J[INDEX[n]]
    sf = Surface(jk.low)
    parts = []

    def strip(pts, width, lift, direction=(0, 1, 0), surf=sf):
        p, n = drape(surf, pts, direction)
        if len(p) > 2:
            for _ in range(2):
                n[1:-1] = unit(n[:-2] + n[1:-1] * 2 + n[2:])
            parts.append(ribbon(p, n, width, lift, surf.weights(p)))
    k = 12 if lite else 34
    top = at('Neck')[2] + .022 - .42 * .07
    strip([(0, 0, z) for z in np.linspace(jk.hem_z + .004, top - .004, k)], .011, .0028)
    if not lite:
        waist, chest = at('Spine')[2], at('Spine2')[2]
        w = at('LeftUpLeg')[0] / .109
        for s in (1, -1):
            strip([(s * w * (.082 + .030 * t), 0, waist + .065 - .13 * t) for t in np.linspace(0, 1, 10)], .009, .0022)
        strip([(w * (.05 + .062 * t), 0, chest - .028 + .012 * t) for t in np.linspace(0, 1, 8)], .008, .0022)
        strip([(0, 0, z) for z in np.linspace(top - .012, top - .036, 3)], .006, .0055)          # tirador
    high, upper, _, f = bt
    bs = Surface(upper)
    hd, sd = f['heading'], f['side']
    rows = 3 if lite else 7
    for side_of in (1, -1):
        laces = []
        for i in range(rows):
            t = i / (rows - 1)
            fwd = .032 + .078 * t; zz = 0
            pts = []
            for x in np.linspace(-1, 1, 5):
                base = f['foot'] + hd * (fwd + .010 * x * (1 if i % 2 else -1)) + sd * .0155 * x
                pts.append(base)
            d = unit(-hd * .75 + np.array([0, 0, -.66]))
            p, n = drape(bs, np.array(pts) + np.array([0, 0, .03]), d)
            if len(p) > 2:
                laces.append(ribbon(p, n, .0042, .003, bs.weights(p)))
        m = merge(laces)
        parts.append(m if side_of > 0 else mirror(m))
    return merge(parts)
