"""Esqueleto común y animaciones de las personas (PV-433).

Los 53 huesos del insumo (MPFB `game_engine`) se renombran como en el modelo actual del juego (Quaternius) y se
ajustan a las articulaciones de cada cuerpo: el insumo traía el esqueleto corrido de la malla (≈0,87 m más abajo)
y sin ajustar a la mujer. En reposo ningún hueso lleva giro propio, así un mismo clip sirve para los dos cuerpos.
"""
import numpy as np

from people_common import read_glb, to_gltf, unit

# nombre en el juego, nombre en el insumo, padre, cubo de articulación de la malla hm08 (primer vértice)
CENTER = [('Root', 'Root', None, None), ('Hips', 'pelvis', 'Root', 13622), ('Spine', 'spine_01', 'Hips', 13630),
          ('Spine1', 'spine_02', 'Spine', 13646), ('Spine2', 'spine_03', 'Spine1', 13654),
          ('Neck', 'neck_01', 'Spine2', 14534), ('Head', 'head', 'Neck', 14070)]
SIDE = [('Shoulder', 'clavicle', 'Spine2', 14054), ('Arm', 'upperarm', 'Shoulder', 14046),
        ('ForeArm', 'lowerarm', 'Arm', 14038), ('Hand', 'hand', 'ForeArm', 14030)]
FINGERS = dict(Thumb=('thumb', (14006, 13998, 13990, 13982)), Index=('index', (13974, 13918, 13910, 13854)),
               Middle=('middle', (13966, 13926, 13902, 13862)), Ring=('ring', (13958, 13934, 13894, 13870)),
               Pinky=('pinky', (13950, 13942, 13886, 13878)))
LEG = [('UpLeg', 'thigh', 'Hips', 13846), ('Leg', 'calf', 'UpLeg', 13838), ('Foot', 'foot', 'Leg', 13830),
       ('ToeBase', 'ball', 'Foot', 13822)]


def bone_table():
    out = list(CENTER)
    for s, suf in (('Left', '_l'), ('Right', '_r')):
        def add(rows):
            for n, old, parent, cube in rows:
                out.append((s + n, old + suf, parent if parent in ('Spine2', 'Hips') else s + parent, cube))
        add(SIDE)
        for f, (old, cubes) in FINGERS.items():
            add([(f'Hand{f}{k}', f'{old}_0{k}', 'Hand' if k == 1 else f'Hand{f}{k - 1}', cubes[k - 1]) for k in (1, 2, 3)])
        add(LEG)
    return out


TABLE = bone_table()
NAMES = [r[0] for r in TABLE]
INDEX = {n: i for i, n in enumerate(NAMES)}
PARENT = [INDEX[r[2]] if r[2] else -1 for r in TABLE]


def joints(co):
    """Posición de cada hueso y de las puntas de los dedos (espacio de Blender), desde los cubos de articulación."""
    J, tips = np.zeros((len(TABLE), 3)), {}
    cube = lambda i: co[i:i + 8].mean(0)
    for i, (name, _, _, c) in enumerate(TABLE):
        if c is not None:
            J[i] = cube(c) * ((-1, 1, 1) if name.startswith('Right') else (1, 1, 1))
    for f, (_, cubes) in FINGERS.items():
        for s, k in (('Left', 1), ('Right', -1)):
            tips[f'{s}Hand{f}'] = cube(cubes[3]) * (k, 1, 1)
    return J, tips


def spine_weights(w, co, J):
    """Reparte el peso del tronco entre Hips, Spine, Spine1 y Spine2 por altura, con las articulaciones nuevas."""
    from people_common import smoothstep
    idx = [INDEX[n] for n in ('Hips', 'Spine', 'Spine1', 'Spine2')]
    total = w[:, idx].sum(1)
    z = co[:, 2]
    s = [smoothstep(J[i][2] - .06, J[i][2] + .06, z) for i in idx[1:]]
    for i, v in zip(idx, (1 - s[0], s[0] * (1 - s[1]), s[1] * (1 - s[2]), s[2])):
        w[:, i] = total * v
    return w


# ---------------------------------------------------------------------------------------------------------------
# Cuaterniones (x, y, z, w) y matrices.

def quat(R):
    R = np.asarray(R); out = np.empty(R.shape[:-2] + (4,))
    for k in np.ndindex(R.shape[:-2]):
        m = R[k]; t = np.trace(m)
        if t > 0:
            s = 2 * np.sqrt(t + 1); q = ((m[2, 1] - m[1, 2]) / s, (m[0, 2] - m[2, 0]) / s, (m[1, 0] - m[0, 1]) / s, s / 4)
        else:
            i = int(np.argmax(np.diag(m))); j, l = (i + 1) % 3, (i + 2) % 3
            s = 2 * np.sqrt(max(1 + m[i, i] - m[j, j] - m[l, l], 1e-12)); q = [0] * 4
            q[i] = s / 4; q[j] = (m[j, i] + m[i, j]) / s; q[l] = (m[l, i] + m[i, l]) / s; q[3] = (m[l, j] - m[j, l]) / s
        out[k] = q
    return out / np.linalg.norm(out, axis=-1, keepdims=True)


def matrix(q):
    x, y, z, w = np.moveaxis(np.asarray(q, float) / np.linalg.norm(q, axis=-1, keepdims=True), -1, 0)
    return np.moveaxis(np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                                 [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                                 [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]), (0, 1), (-2, -1))


def axis_angle(axis, ang):
    a = unit(np.asarray(axis, float)); h = np.asarray(ang, float) / 2
    return matrix(np.concatenate([a * np.sin(h)[..., None], np.cos(h)[..., None]], -1))


def rot_between(a, b):
    a, b = unit(np.asarray(a, float)), unit(np.asarray(b, float))
    c = np.cross(a, b)
    return np.eye(3) if np.linalg.norm(c) < 1e-9 else axis_angle(c, np.arctan2(np.linalg.norm(c), a @ b))


def frame(a, b):
    x = unit(a); z = unit(np.cross(a, b))
    return np.stack([x, np.cross(z, x), z], 1)


def slerp_to_identity(R, k):
    """Deja la fracción k del giro R."""
    q = quat(R); q = np.where(q[..., 3:] < 0, -q, q)
    ang = 2 * np.arccos(np.clip(q[..., 3], -1, 1))
    ax = q[..., :3]; n = np.linalg.norm(ax, axis=-1, keepdims=True)
    ax = np.where(n < 1e-9, [1., 0, 0], ax / np.maximum(n, 1e-9))
    return axis_angle(ax, ang * k)


# ---------------------------------------------------------------------------------------------------------------
# Clips de «Animated Human» (Quaternius, CC0) llevados al esqueleto nuevo.

# fps de muestreo y fracción de la inclinación del tronco que se conserva. Idle no se toma de aquí: ver idle().
CLIPS = dict(Idle=(8, 1.), Walk=(24, .55), Run=(24, .8), Jump=(24, .8), Working=(12, .9), Punch=(24, .9), Death=(12, 1.))


class Source:
    def __init__(self, path):
        self.j, self.read = read_glb(path)
        nodes = self.j['nodes']; skin = self.j['skins'][0]
        self.parent = {c: i for i, n in enumerate(nodes) for c in n.get('children', [])}
        self.joint = {nodes[i]['name']: i for i in skin['joints']}
        ibm = self.read(skin['inverseBindMatrices']).reshape(-1, 4, 4).transpose(0, 2, 1)
        self.ibm = {i: m for i, m in zip(skin['joints'], ibm)}
        # Pose T de unión del original (mira a +X, izquierda en -Z) → ejes del juego (mira a +Z, izquierda en +X).
        self.C = np.array([[0, 0, -1.], [0, 1, 0], [1, 0, 0]])
        self.rest = {n: self.C @ np.linalg.inv(self.ibm[i])[:3, 3] for n, i in self.joint.items()}
        self.order = []
        def walk(i):
            self.order.append(i)
            for c in nodes[i].get('children', []):
                walk(c)
        for r in self.j['scenes'][self.j.get('scene', 0)]['nodes']:
            walk(r)
        mesh = next(n for n in nodes if 'skin' in n)
        p = [(self.read(q['attributes']['POSITION']), self.read(q['attributes']['JOINTS_0']).astype(int), self.read(q['attributes']['WEIGHTS_0']))
             for q in self.j['meshes'][mesh['mesh']]['primitives']]
        pos, jn, wt = (np.concatenate([q[k] for q in p]) for k in range(3))
        low = pos[:, 1] < np.percentile(pos[:, 1], 25)
        self.foot = (pos[low], np.array(skin['joints'])[jn[low]], wt[low])
        self.height = np.ptp(pos[:, 1])

    def clip(self, name, fps):
        """Giro de cada hueso respecto de la pose T, posición de la cadera y altura del pie más bajo, por cuadro."""
        anim = next(a for a in self.j['animations'] if a['name'].split('|')[-1] == name)
        ch, end = {}, 0
        for c in anim['channels']:
            s = anim['samplers'][c['sampler']]
            t, v = self.read(s['input'])[:, 0], self.read(s['output'])
            if s.get('interpolation') == 'CUBICSPLINE':
                v = v[1::3]
            ch[(c['target']['node'], c['target']['path'])] = (t, v); end = max(end, t[-1])
        n = max(2, int(round(end * fps)) + 1); times = np.linspace(0, end, n)

        def sample(i, path, default):
            if (i, path) not in ch:
                return np.tile(np.array(default, float), (n, 1))
            t, v = ch[(i, path)]
            if path == 'rotation':
                v = v.copy()
                for k in range(1, len(v)):
                    if v[k] @ v[k - 1] < 0:
                        v[k] *= -1
            return np.stack([np.interp(times, t, v[:, k]) for k in range(v.shape[1])], 1)
        W = {}
        for i in self.order:
            nd = self.j['nodes'][i]
            T, R, S = sample(i, 'translation', nd.get('translation', (0, 0, 0))), sample(i, 'rotation', nd.get('rotation', (0, 0, 0, 1))), sample(i, 'scale', nd.get('scale', (1, 1, 1)))
            M = np.tile(np.eye(4), (n, 1, 1)); M[:, :3, :3] = matrix(R) * S[:, None, :]; M[:, :3, 3] = T
            W[i] = W[self.parent[i]] @ M if i in self.parent else M
        skin = {i: W[i] @ self.ibm[i] for i in self.joint.values()}
        k = np.cbrt(np.linalg.det(skin[self.joint['Hips']][0, :3, :3]))   # escala de la armadura
        D = {nm: skin[i][:, :3, :3] / np.cbrt(np.linalg.det(skin[i][:, :3, :3]))[:, None, None] @ self.C.T for nm, i in self.joint.items()}
        hips = W[self.joint['Hips']][:, :3, 3] / k
        pos, jn, wt = self.foot
        low = np.full(n, np.inf)
        ph = np.concatenate([pos, np.ones((len(pos), 1))], 1)
        for f in range(n):
            y = sum(wt[:, c] * np.einsum('ij,ij->i', np.stack([skin[q][f, 1] for q in jn[:, c]]), ph) for c in range(wt.shape[1]))
            low[f] = y.min() / k
        return times, D, hips, low


def retarget(src, name, J, tips, foot_mesh):
    """Devuelve (tiempos, giros locales {hueso: (N,4)}, posición de la cadera (N,3), giros globales)."""
    if name == 'Idle':
        return idle(J, tips, foot_mesh)
    fps, lean = CLIPS[name]
    times, D, hips, low = src.clip(name, fps)
    n = len(times); G = {}
    P = to_gltf(J); at = lambda b: P[INDEX[b]]
    rest = src.rest
    G['Root'] = np.tile(np.eye(3), (n, 1, 1))
    # Tronco: se conserva el giro completo en vertical (torsión) y solo parte de la inclinación hacia delante.
    for b in ('Hips', 'Spine', 'Spine1', 'Spine2', 'Neck', 'Head'):
        R = D[b]
        if lean < 1:
            y = unit(R[:, :, 1]); pitch = np.arctan2(y[:, 2], y[:, 1])      # hacia +Z
            keep = {'Neck': .25 * lean, 'Head': 0}.get(b, lean)
            mean = pitch.mean()
            target = mean * keep + (pitch - mean) * (.6 if b in ('Neck', 'Head') else .9)
            R = axis_angle(np.tile([1., 0, 0], (n, 1)), target - pitch) @ R
        G[b] = R
    if lean < 1:
        # La cabeza queda mirando al frente: se quita el desvío medio de cabeceo de la cara.
        f = G['Head'][:, :, 2]; mean = np.arctan2(f[:, 1], np.hypot(f[:, 0], f[:, 2])).mean()
        G['Head'] = axis_angle(np.tile([1., 0, 0], (n, 1)), np.full(n, mean)) @ G['Head']
    for s in ('Left', 'Right'):
        sg = 1 if s == 'Left' else -1
        # Los brazos cuelgan por gravedad: conservan su giro en el mundo aunque el pecho vaya más derecho.
        G[s + 'Shoulder'] = G['Spine2'] @ slerp_to_identity(np.swapaxes(D['Spine2'], 1, 2) @ D[s + 'Shoulder'], .7)
        for b, c in (('Arm', 'ForeArm'), ('ForeArm', 'Hand')):
            G[s + b] = D[s + b] @ rot_between(at(s + c) - at(s + b), rest[s + c] - rest[s + b])
        thumb = lambda p: p(s + 'HandThumb1') - p(s + 'Hand')
        fr = lambda p: frame(p(s + 'HandIndex1') - p(s + 'Hand'), thumb(p))
        A = fr(rest.__getitem__) @ fr(at).T
        G[s + 'Hand'] = D[s + 'Hand'] @ A
        # Dedos: se toma cuánto se cierra el original y se suma una curva suave de mano relajada.
        palm = unit(np.cross(at(s + 'HandIndex1') - at(s + 'Hand'), at(s + 'HandPinky1') - at(s + 'Hand'))) * -sg
        for f in FINGERS:
            for k in (1, 2, 3):
                b, par = f'{s}Hand{f}{k}', f'{s}Hand{f}{k - 1}' if k > 1 else s + 'Hand'
                sb = f'{s}Hand{"Thumb" if f == "Thumb" else "Index"}{k}'
                sp = sb[:-1] + str(k - 1) if k > 1 else s + 'Hand'
                L = np.swapaxes(D[sp], 1, 2) @ D[sb]
                ang = np.arccos(np.clip((np.trace(L, axis1=1, axis2=2) - 1) / 2, -1, 1))
                soft = dict(Thumb=.06, Index=.10, Middle=.16, Ring=.2, Pinky=.22)[f]
                end = to_gltf(tips[s + 'Hand' + f]) if k == 3 else at(f'{s}Hand{f}{k + 1}')
                axis = np.cross(end - at(b), palm)
                G[b] = G[par] @ axis_angle(np.tile(axis, (n, 1)), soft + (.25 if f == 'Thumb' else .8) * np.minimum(ang, 1.3))
        for b, c in (('UpLeg', 'Leg'), ('Leg', 'Foot')):
            G[s + b] = D[s + b] @ rot_between(at(s + c) - at(s + b), rest[s + c] - rest[s + b])
        flat = lambda v: v * [1, 0, 1]
        A = rot_between(flat(at(s + 'ToeBase') - at(s + 'Foot')), flat(rest[s + 'ToeBase'] - rest[s + 'Foot']))
        G[s + 'Foot'], G[s + 'ToeBase'] = D[s + 'Foot'] @ A, D[s + 'ToeBase'] @ A
    # Cadera: recorrido del original a escala de la pierna; luego la altura se corrige para que el pie más bajo
    # quede donde estaba en el original (0 = suelo).
    leg = lambda p: np.linalg.norm(p('LeftLeg') - p('LeftUpLeg')) + np.linalg.norm(p('LeftFoot') - p('LeftLeg'))
    scale = leg(at) / leg(rest.__getitem__)
    h = at('Hips') + (hips - [0, rest['Hips'][1], 0]) * scale
    h[:, 0] -= h[0, 0]; h[:, 2] += at('Hips')[2] - h[0, 2]
    ground = np.median(low) if name == 'Walk' else low.min()
    want = np.maximum((low - ground) * scale, 0)
    have = lowest_point(G, h, P, foot_mesh)
    h[:, 1] += want - have
    return times, to_local(G), h, G


def idle(J, tips, foot_mesh, seconds=10, fps=8):
    """Quieto de excursionista, hecho aquí: de pie, respira, cambia el peso de pierna y mira alrededor.

    El «Idle» de Quaternius es una guardia de pelea. Los pies quedan fijos: las piernas se resuelven con IK.
    """
    n = seconds * fps + 1; times = np.linspace(0, seconds, n); ph = 2 * np.pi * times / seconds
    P = to_gltf(J); at = lambda b: P[INDEX[b]]
    X, Y, Z = np.eye(3)
    turn = lambda axis, deg: axis_angle(np.tile(axis, (n, 1)), np.radians(np.broadcast_to(deg, (n,))))
    sway, breath = np.sin(ph), np.sin(ph * 3)
    G = {'Root': np.tile(np.eye(3), (n, 1, 1))}
    G['Hips'] = turn(Z, 1.4 * sway) @ turn(Y, 1.5 * np.sin(ph + .6))
    G['Spine'] = turn(Z, .3 * sway) @ turn(X, 1)
    G['Spine1'] = turn(Z, -.7 * sway) @ turn(X, -.5 + .4 * breath)
    G['Spine2'] = turn(Z, -1.0 * sway) @ turn(X, 1 - .9 * breath)
    look = turn(Y, 9 * np.sin(ph) * np.abs(np.sin(ph / 2 + .4)))
    G['Neck'] = turn(Y, 3 * np.sin(ph)) @ turn(X, 3)
    G['Head'] = look @ turn(X, 1 + .8 * np.sin(2 * ph))
    hips = np.tile(at('Hips'), (n, 1)); hips[:, 0] += .013 * sway
    hips[:, 1] -= .012 + .002 * (1 - np.cos(2 * ph))
    # Separar las manos del pantalón también en cuerpos de hombros estrechos.
    reach = sum(np.linalg.norm(at(a) - at(b)) for a, b in
                [('LeftArm', 'LeftForeArm'), ('LeftForeArm', 'LeftHand')])
    spread = max(0., .24 - abs(at('LeftArm')[0])) / reach
    legs = {}
    for s, sg in (('Left', 1), ('Right', -1)):
        G[s + 'Shoulder'] = G['Spine2'] @ turn(Z, sg * (-2 + .8 * breath))
        swing = 1.2 * np.sin(ph * 2 + sg)
        aim = lambda b, c, d: rot_between(at(s + c) - at(s + b), np.array([sg * d[0], d[1], d[2]]))
        A = turn(X, swing) @ aim('Arm', 'ForeArm', (.115 + spread, -1, -.03))
        G[s + 'Arm'] = turn(Z, sg * .6 * breath) @ A
        G[s + 'ForeArm'] = turn(X, 1.5 * swing) @ aim('ForeArm', 'Hand', (.02 + spread, -1, .22))
        hand = frame(at(s + 'HandMiddle1') - at(s + 'Hand'), at(s + 'HandThumb1') - at(s + 'Hand'))
        G[s + 'Hand'] = turn(X, 1.5 * swing) @ frame(np.array([sg * .02, -1, .16]), np.array([-sg * .35, -.1, 1])) @ hand.T
        palm = unit(np.cross(at(s + 'HandIndex1') - at(s + 'Hand'), at(s + 'HandPinky1') - at(s + 'Hand'))) * -sg
        for f, bend in dict(Thumb=4, Index=13, Middle=17, Ring=19, Pinky=21).items():
            for k in (1, 2, 3):
                b = f'{s}Hand{f}{k}'
                end = to_gltf(tips[s + 'Hand' + f]) if k == 3 else at(f'{s}Hand{f}{k + 1}')
                axis = unit(np.cross(end - at(b), palm))
                G[b] = G[f'{s}Hand{f}{k - 1}' if k > 1 else s + 'Hand'] @ turn(axis, bend + breath)
        # Pierna: tobillo fijo, rodilla hacia delante.
        out = np.radians(9) * sg
        heading = np.array([np.sin(out), 0, np.cos(out)])
        ankle = np.array([sg * (abs(at(s + 'UpLeg')[0]) + .012), at(s + 'Foot')[1], .02 * sg + at(s + 'Foot')[2]])
        toe = (at(s + 'ToeBase') - at(s + 'Foot')) * [1, 0, 1]
        G[s + 'Foot'] = np.tile(rot_between(toe, heading), (n, 1, 1)); G[s + 'ToeBase'] = G[s + 'Foot']
        legs[s] = (ankle, heading)
    low = None
    for _ in range(2):   # la segunda vuelta corrige el alto del tobillo para que la suela toque el suelo
        for s in legs:
            ankle, heading = legs[s]
            for b in ('UpLeg', 'Leg'):
                G[s + b] = np.empty((n, 3, 3))
            up, lo = at(s + 'Leg') - at(s + 'UpLeg'), at(s + 'Foot') - at(s + 'Leg')
            l1, l2 = np.linalg.norm(up), np.linalg.norm(lo)
            for f in range(n):
                top = hips[f] + G['Hips'][f] @ (at(s + 'UpLeg') - at('Hips'))
                d = ankle - top; L = min(np.linalg.norm(d), (l1 + l2) * .9995); d = unit(d)
                a = np.arccos(np.clip((l1 * l1 + L * L - l2 * l2) / (2 * l1 * L), -1, 1))
                pole = unit(heading - d * (heading @ d))
                knee = d * np.cos(a) * l1 + pole * np.sin(a) * l1
                G[s + 'UpLeg'][f] = rot_between(up, knee)
                G[s + 'Leg'][f] = rot_between(lo, d * L - knee)
        if low is None:
            low = np.median(lowest_point(G, hips, P, foot_mesh))
            for s in legs:
                legs[s][0][1] -= low
            hips[:, 1] -= low
    return times, to_local(G), hips, G


def to_local(G):
    """Giros globales → cuaterniones locales continuos."""
    n = len(G['Hips']); local = {}
    for i, b in enumerate(NAMES):
        R = G[b] if PARENT[i] < 0 else np.swapaxes(G[NAMES[PARENT[i]]], 1, 2) @ G[b]
        q = quat(R)
        for k in range(1, n):
            if q[k] @ q[k - 1] < 0:
                q[k] *= -1
        local[b] = q
    return local


def globals_at(G, hips, P):
    """Posición global de cada hueso por cuadro."""
    n = len(hips); X = np.zeros((n, len(NAMES), 3))
    for i, b in enumerate(NAMES):
        if b == 'Root':
            continue
        X[:, i] = hips if b == 'Hips' else X[:, PARENT[i]] + np.einsum('nij,j->ni', G[NAMES[PARENT[i]]], P[i] - P[PARENT[i]])
    return X


def pose(G, hips, P, mesh, frames=None):
    """Vértices deformados (espacio glTF) de `mesh` en los cuadros pedidos."""
    X = globals_at(G, hips, P); v = to_gltf(mesh.co)
    for f in range(len(hips)) if frames is None else frames:
        out = np.zeros_like(v)
        for i in np.nonzero(mesh.w.max(0) > 0)[0]:
            out += mesh.w[:, i:i + 1] * ((v - P[i]) @ G[NAMES[i]][f].T + X[f, i])
        yield out


def lowest_point(G, hips, P, mesh):
    return np.array([p[:, 1].min() for p in pose(G, hips, P, mesh)])
