"""Colección propia de La Vitrina: moldes dibujados aquí, sin partir de prendas de otros.
Corpiños recortados con una curva de escote y faldas de anillos, con pliegues, tajo y cola. Lo usa vestir.py."""
import numpy as np
from people_common import Mesh, merge, smoothstep, subdivide, unit
from people_wear import relax, rim, ARM, face_mean
DENSO = LISO = None
V = None  # vestir.py deja aquí sus funciones y medidas


def cortar(m, valor):
    """Recorta por una curva cualquiera: queda donde `valor` (por vértice) es positivo."""
    t, uv = m.triangles(); co, w, faces, us, nuevo = list(m.co), list(m.w), [], [], {}
    def cruce(a, b):
        k = (min(a, b), max(a, b)); f = valor[a] / (valor[a] - valor[b])
        if k not in nuevo: nuevo[k] = len(co); co.append(m.co[a] + (m.co[b] - m.co[a]) * f); w.append(m.w[a] + (m.w[b] - m.w[a]) * f)
        return nuevo[k], f
    for tri, u in zip(t, uv):
        p, q = [], []
        for i in range(3):
            a, b = tri[i], tri[(i + 1) % 3]; ua, ub = u[i], u[(i + 1) % 3]
            if valor[a] > 0: p.append(a); q.append(ua)
            if (valor[a] > 0) != (valor[b] > 0): v, f = cruce(a, b); p.append(v); q.append(ua + (ub - ua) * f)
        if len(p) > 2: faces.append(tuple(p)); us.append(np.array(q))
    return Mesh(np.array(co), faces, us, np.array(w)).keep([True] * len(faces))


def corpino(escote, zbajo, tirante=None, aire=.009, mete=False, filas=70, lados=176):
    """Corpiño con estructura, como un corsé con ballenas: anillos tensos alrededor del torso, que no copian la piel."""
    z = np.linspace(zbajo, V.cue - .070, filas); g = np.linspace(0, 2 * np.pi, lados, endpoint=False); H = [contorno(a, g, .009) for a in z]; R = np.array([h[0] for h in H]); C = np.array([h[1] for h in H])
    for _ in range(6): C[1:-1] = (C[:-2] + 2 * C[1:-1] + C[2:]) / 4
    F = R + aire
    for _ in range(26): F[1:-1] = (F[:-2] + 2 * F[1:-1] + F[2:]) / 4; F = (np.roll(F, 1, 1) + 2 * F + np.roll(F, -1, 1)) / 4; F = np.maximum(F, R + .004)
    for _ in range(3): F[1:-1] = (F[:-2] + 2 * F[1:-1] + F[2:]) / 4; F = (np.roll(F, 1, 1) + 2 * F + np.roll(F, -1, 1)) / 4
    if mete: k = smoothstep(V.cint - .004, V.cint + .055, z)[:, None]; F = (R - .003) * (1 - k) + F * k      # el ruedo entra bajo la falda o el pantalón
    A = np.stack([C[:, :1] + np.cos(g) * F, C[:, 1:] + np.sin(g) * F, np.repeat(z[:, None], lados, 1)], 2); f, uv = [], []
    for i in range(filas - 1):
        for j in range(lados): k = (j + 1) % lados; f.append((i * lados + j, i * lados + k, (i + 1) * lados + k, (i + 1) * lados + j)); u0, u1 = g[j] * .15, (g[j] + 2 * np.pi / lados) * .15; uv.append(np.array([[u0, z[i]] * 2, [u1, z[i]] * 2, [u1, z[i + 1]] * 2, [u0, z[i + 1]] * 2]))
    m = Mesh(A.reshape(-1, 3), f, uv, V.SUP.weights(A.reshape(-1, 3))); x, y, h = m.co.T; m = cortar(m, escote(x, h, y < V.at("Spine2")[1])); e, k = m.edges(); b = np.unique(e[k == 1]); b = b[m.co[b, 2] > zbajo + .02]; vec = {i: [] for i in b}
    for a, c in e[k == 1]:
        if a in vec and c in vec: vec[a].append(c); vec[c].append(a)
    b = np.array([i for i in b if vec[i]])
    for _ in range(4): m.co[b] = np.array([m.co[i] * .5 + m.co[vec[i]].mean(0) * .5 for i in b])
    if m.normals()[:, :2].ravel() @ (m.co[:, :2] - m.co[:, :2].mean(0)).ravel() < 0: m.faces = [q[::-1] for q in m.faces]; m.uv = [q[::-1] for q in m.uv]
    m.w = m.w.copy(); m.w[:, ARM] *= .12; m.w /= m.w.sum(1, keepdims=True)      # la sisa se queda en el torso: si sigue al brazo, se deshilacha
    p = V.acabado(rim(m, .010, .0025)); return merge([p, tirantes(tirante)]) if tirante else p


def tirantes(forma, aire=.006):
    """Los tirantes sí van apoyados en el hombro: salen del cuerpo alisado."""
    s = V.B.suit; c = face_mean(s, s.co); br = face_mean(s, s.w[:, ARM].sum(1)[:, None])[:, 0]; m = subdivide(subdivide(V.uv_tela(s.keep((br < .85) & (c[:, 2] > V.cue - .20) & (c[:, 2] < V.cue + .06)))))
    global LISO
    if LISO is None: b = V.cuerpo.copy(); relax(b, 14, .5); LISO = type(V.SUP)(b)
    q, n, _, _ = LISO.nearest(m.co); m.co = q + n * (aire + .003); x, _, z = m.co.T; m = cortar(m, np.minimum(forma(x, z), z - V.cue + .122)); V.separar(m, .0012); return V.acabado(rim(m, .010, .0025))


def sisa(x): return .026 * smoothstep(.095, .150, np.abs(x))      # el borde baja al pasar bajo el brazo
def recto(x, z, delante): return V.cue - .098 - sisa(x) - z
def corazon(x, z, delante): return V.cue - .092 - .022 * np.exp(-(x / .030) ** 2) * delante - sisa(x) - z
def al_hombro(x, z): return np.minimum(x - .020 - np.clip(z - V.cue + .100, 0, 1) * .30, .112 - x)
def en_v(x, z): return np.minimum(np.abs(x) - (z - V.cue + .108) * .62 - .004, .112 - np.abs(x))
def finos(x, z): return .012 - np.abs(np.abs(x) - .092)


def contorno(z, ang, alto=.007):
    """Radio del cuerpo a esa altura en cada dirección (envolvente de las dos piernas) y su centro."""
    global DENSO
    if DENSO is None: DENSO = subdivide(subdivide(V.cuerpo.keep(face_mean(V.cuerpo, V.cuerpo.w[:, ARM].sum(1)[:, None])[:, 0] < .3)))
    c = DENSO; p = c.co[(np.abs(c.co[:, 2] - z) < alto) & (c.w[:, ARM].sum(1) < .3)][:, :2]; cen = np.array([0, (p[:, 1].min() + p[:, 1].max()) / 2]); d = np.stack([np.cos(ang), np.sin(ang)], 1)
    h = ((p - cen) @ d.T).max(0); r = np.min(np.where(d @ d.T > .02, h[None] / np.maximum(d @ d.T, .02), 9), 1); return r, cen


def falda(z0, z1, vuelo, aire=.010, pliegue=lambda t: 0 * t, n=9, tajo=None, cola=0., filas=64, lados=132, hebra=.17):
    """Falda de anillos entre z0 (cintura) y z1 (ruedo). vuelo(t) y pliegue(t) en metros, con t de 0 a 1.
    tajo = (dirección, dónde empieza, abertura abajo en radianes)."""
    t = np.linspace(0, 1, filas); z = z0 + (z1 - z0) * t; fr = -np.pi / 2; dirs = np.linspace(0, 2 * np.pi, 180, endpoint=False)
    H = [contorno(a, dirs) for a in z]; R = np.array([h[0] for h in H]); C = np.array([h[1] for h in H]); anc = int(np.argmin(np.abs(z - V.cad))); base = R[anc]
    F = np.where((z < V.cad)[:, None], np.maximum(base[None], R), R) + aire + np.array([vuelo(a) for a in t])[:, None]
    for _ in range(8): F[1:-1] = (F[:-2] + 2 * F[1:-1] + F[2:]) / 4; F = np.maximum(F, R + aire * .8); C[1:-1] = (C[:-2] + 2 * C[1:-1] + C[2:]) / 4
    A, UV = [], []; largo = 0.
    for i in range(filas):
        a0, w = (tajo[0], tajo[2] * smoothstep(tajo[1], 1, t[i]) ** .8 + 1e-4) if tajo else (np.pi / 2, 0.)
        g = np.linspace(a0 + w / 2, a0 + 2 * np.pi - w / 2, lados + 1); r = np.interp(g % (2 * np.pi), np.r_[dirs, 2 * np.pi], np.r_[F[i], F[i][0]])
        r = r + pliegue(t[i]) * (np.cos(n * g + .8 * np.sin(2 * g + 1) + .5 * t[i]) + .35 * np.cos((2 * n + 1) * g)); atras = np.clip(np.sin(g), 0, 1) ** 2; k = cola * t[i] ** 5 * atras
        p = np.stack([C[i][0] + np.cos(g) * r, C[i][1] + np.sin(g) * r + k, np.full(lados + 1, z[i]) - .6 * k * (z1 > .02) * 0], 1); A.append(p); largo += 0 if i == 0 else abs(z[i] - z[i - 1]); UV.append(np.stack([(g - a0) * hebra, np.full(lados + 1, -largo)], 1))
    A, UV = np.array(A), np.array(UV); l = lados + 1; f, uv = [], []
    if not tajo: A[:, -1] = A[:, 0]
    for i in range(filas - 1):
        for j in range(lados):
            q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]; f.append(tuple(a * l + (b if tajo or b < lados else 0) for a, b in q)); uv.append(np.array([UV[a, b] for a, b in q]))
    m = Mesh(A.reshape(-1, 3), f, [np.concatenate([u, u], 1) for u in uv], np.zeros((filas * l, 1))); m = m.keep([True] * len(f))
    if tajo:      # sobre el tajo la costura está cerrada
        for i in range(filas):
            if t[i] <= tajo[1]: a, b = i * l, i * l + lados; m.co[a] = m.co[b] = (m.co[a] + m.co[b]) / 2
    if m.normals()[:, :2].ravel() @ (m.co[:, :2] - m.co[:, :2].mean(0)).ravel() < 0: m.faces = [g[::-1] for g in m.faces]; m.uv = [u[::-1] for u in m.uv]
    m.w = V.pesos_falda(m); k = smoothstep(V.cint - .06, V.cint, m.co[:, 2])[:, None]; m.w = m.w * (1 - k) + V.SUP.weights(m.co) * k
    return V.acabado(rim(m, .014, .003), alcance=.10)


def cinturon(z, alto, aire):
    """Banda lisa que tapa la unión del corpiño con la falda."""
    g = np.linspace(0, 2 * np.pi, 97)[:-1]; an = []
    for d, e in ((-1, -.004), (-.9, 0), (0, .001), (.9, 0), (1, -.004)): r, c = contorno(z + d * alto / 2, g); r = r + aire + e; an.append(np.stack([c[0] + np.cos(g) * r, c[1] + np.sin(g) * r, 0 * g + z + d * alto / 2], 1))
    return V.acabado(V.tubo(an, V.SUP.weights, 96))


def coleccion(ctx):
    global V; V = ctx; con, unir, SAL, quiero = V.con, V.unir, V.SAL, V.quiero; ci, rod, tob, piso = V.cint + .070, V.rod, V.tob, .016; frente_izq = -np.pi / 2 + .62
    tela = lambda *ms: unir([con(m, "tela") for m in ms])
    if quiero("sirena"): SAL["sirena"] = tela(corpino(corazon, ci - .012), falda(ci, piso, lambda t: -.004 + .15 * smoothstep(.60, 1, t) ** 1.4, aire=.009, pliegue=lambda t: .020 * smoothstep(.60, 1, t), n=11, cola=.30, filas=76)); V.log("sirena")
    if quiero("gala"): SAL["gala"] = tela(corpino(corazon, ci - .012, finos), falda(ci, piso, lambda t: .006 + .012 * smoothstep(.08, .3, t) + .125 * smoothstep(.12, 1, t), pliegue=lambda t: .018 * smoothstep(.08, .9, t), n=15, cola=.10, filas=76)); V.log("gala")
    if quiero("alfombra"): SAL["alfombra"] = tela(corpino(recto, ci - .012, al_hombro), falda(ci, piso, lambda t: .010 + .014 * smoothstep(.15, .4, t) + .075 * smoothstep(.25, 1, t), pliegue=lambda t: .012 * smoothstep(.10, .9, t), n=8, tajo=(frente_izq, .36, .95), cola=.20, filas=76), cinturon(ci, .030, .011)); V.log("alfombra")
    if quiero("baile"): SAL["baile"] = tela(corpino(recto, ci - .012, en_v), falda(ci, piso, lambda t: .012 + .34 * smoothstep(-.12, 1.05, t), pliegue=lambda t: .034 * smoothstep(0, .7, t), n=15, cola=.10, filas=70, lados=180, hebra=.34), cinturon(ci, .038, .012)); V.log("baile")
    if quiero("coctel"): SAL["coctel"] = tela(corpino(recto, ci - .012, finos), falda(ci, rod + .02, lambda t: .001, aire=.009, tajo=(np.pi / 2, .70, .34), filas=44), falda(ci + .002, V.cad + .02, lambda t: .012 + .055 * t, aire=.012, pliegue=lambda t: .010 * t, n=10, filas=18)); V.log("cóctel")
    if quiero("corse"): SAL["corse"] = tela(corpino(corazon, V.cint - .030, mete=True)); V.log("corsé")
    if quiero("tubo"): SAL["tubo"] = tela(falda(V.cint + .040, rod - .06, lambda t: .001, aire=.008, tajo=(np.pi / 2, .66, .42), filas=52)); V.log("falda tubo")
    if quiero("tapado"):
        T = V.trozos(V.pieza("blazer")); T = [q for q in T if q.co[:, 2].min() > tob + .3]; T.sort(key=lambda q: -len(q.co)); s = subdivide(V.uv_tela(T[0])); V.separar(s, .012)
        s = cortar(s, np.where(s.w[:, ARM].sum(1) > .45, 1., s.co[:, 2] - (V.cint - .012))); bot = [q for q in T[3:] if len(q.co) <= 80 and q.co[:, 2].min() > V.cint + .035]
        SAL["tapado"] = unir([con(V.acabado(s), "tela"), con(falda(V.cint + .004, rod - .16, lambda t: .012 + .085 * t, aire=.020, pliegue=lambda t: .008 * t, n=6, tajo=(-np.pi / 2 + .12, .02, .50), filas=52), "tela"), con(cinturon(V.cint, .042, .026), "tela"), con(V.acabado(subdivide(T[1])), "camisa_int")] + [con(V.acabado(q), "camisa_int") for q in T[3:] if len(q.co) > 80] + [con(q, "boton") for q in bot]); V.log("abrigo largo")
