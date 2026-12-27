"""Paso 2: mejora las piezas ajustadas, hace los accesorios propios y exporta assets/modelos/<genero>.glb y sus texturas.
Uso: blender -b --factory-startup -P tools/blender/vestir.py -- <mujer|hombre> <carpeta de ajuste> [solo=a,b] [sinsim]"""
import bpy, sys, pickle, pathlib, math, time
import numpy as np
AQUI = pathlib.Path(__file__).resolve().parent; RAIZ = AQUI.parents[1]; sys.path[:0] = [str(AQUI), str(AQUI / "humano")]; sys.dont_write_bytecode = True
from people_common import Mesh, merge, smoothstep, subdivide, unit, rasterize, corner_values, dilate, fbm, value_noise
from people_base import Base, Surface, occlusion
from people_wear import simulate, relax, rim, clip, ARM, dist_to, face_mean
from people_rig import NAMES, INDEX, TABLE, PARENT, spine_weights
A = sys.argv[sys.argv.index("--") + 1:]; G, AJ = A[0], pathlib.Path(A[1]); SOLO = next((a[5:].split(",") for a in A if a.startswith("solo=")), None); SIM = "sinsim" not in A
mujer = G == "mujer"; t0 = time.time(); log = lambda *a: print(f"[{G} {time.time() - t0:5.0f}s]", *a, flush=True)
D = pickle.load(open(AJ / (G + ".pkl"), "rb")); P = D["piezas"]
LIFT = -min(P["zapato0"]["co"][0][:, 2].min(), P["zapato1"]["co"][0][:, 2].min())
B = Base(str(AJ / (G + ".blend")), LIFT); at = lambda n: B.J[INDEX[n]]; CARAS = [c + [0, 0, LIFT] for c in D["caras"]]
NB = len(B.body.co); cuerpo = B.body; SUP = Surface(cuerpo)

def pieza(n, cara=0):
    p = P[n]; co = p["co"][cara] + [0, 0, LIFT]; w = np.stack([p["w"].get(r[1], np.zeros(len(co))) for r in TABLE], 1)
    w = spine_weights(w, co, B.J); s = w.sum(1); w[s < 1e-6, INDEX["Head"]] = 1; w /= w.sum(1, keepdims=True)
    return Mesh(co, p["faces"], [u.copy() for u in p["uv"]], w)
def partes(m):
    par = np.arange(len(m.co))
    def r(a):
        while par[a] != a: par[a] = par[par[a]]; a = par[a]
        return a
    for f in m.faces:
        for v in f[1:]: par[r(v)] = r(f[0])
    return np.array([r(f[0]) for f in m.faces])
def trozos(m):
    l = partes(m); k, c = np.unique(l, return_counts=True); return [m.keep(l == q) for q in k[np.argsort(-c)]]

def uv_tela(m):
    """Agrega una segunda UV en metros, por molde, con la hebra alineada al largo del cuerpo o de la manga."""
    key = {}; par = list(range(len(m.faces)))      # islas de la UV original
    def r(a):
        while par[a] != a: par[a] = par[par[a]]; a = par[a]
        return a
    for i, (f, u) in enumerate(zip(m.faces, m.uv)):
        for v, q in zip(f, u):
            k = (v, round(q[0], 4), round(q[1], 4))
            if k in key: par[r(i)] = r(key[k])
            else: key[k] = i
    isla = np.array([r(i) for i in range(len(m.faces))]); brazo = face_mean(m, m.w[:, ARM].sum(1)[:, None])[:, 0] > .55
    out = [None] * len(m.faces)
    for k in np.unique(isla):
        ids = np.nonzero(isla == k)[0]; sub = m.keep(isla == k); t, uv = sub.triangles(); uv = uv[..., :2]
        a, b, c = (sub.co[t[:, j]] for j in range(3)); A3 = np.linalg.norm(np.cross(b - a, c - a), axis=1).sum(); d1, d2 = uv[:, 1] - uv[:, 0], uv[:, 2] - uv[:, 0]
        A2 = np.abs(d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]).sum(); esc = math.sqrt(A3 / max(A2, 1e-12)); V = uv.reshape(-1, 2) * esc
        s = np.sign(sub.co[:, 0].mean()) or 1; eje = unit(at("LeftHand") - at("LeftArm")) * [s, 1, 1] * -1 if brazo[ids].mean() > .5 else np.array([0, 0, 1.])
        h = sub.co[t.reshape(-1)] @ eje; X = V - V.mean(0); g = np.linalg.lstsq(X, h - h.mean(), rcond=None)[0]; g = g / max(np.linalg.norm(g), 1e-9)
        R = np.array([[g[1], -g[0]], [g[0], g[1]]]); ctr = V.mean(0)
        for i in ids: out[i] = np.concatenate([m.uv[i][:, :2], (m.uv[i][:, :2] * esc - ctr) @ R.T + [0, 0]], 1)
    m.uv = out; return m

def vecinos(co, f, cual, r=.008):
    """Mueve juntas las dos caras de un dobladillo; si no, el revés queda encima del derecho."""
    if not (f > 0).any(): return f
    from mathutils.kdtree import KDTree
    k = KDTree(len(co)); [k.insert(p, i) for i, p in enumerate(co)]; k.balance(); return np.array([cual(f[j] for _, j, _ in k.find_range(p, r)) if (cual is max or f[i] > 0) else 0. for i, p in enumerate(co)])
def sin_forro(m):
    """Quita las caras que miran hacia el brazo en los puños doblados, porque las capas se cruzan y el forro asoma."""
    c = np.array([m.co[list(f)].mean(0) for f in m.faces]); a = np.array([np.cross(m.co[f[1]] - m.co[f[0]], m.co[f[2]] - m.co[f[0]]) for f in m.faces]); fuera = np.zeros(len(c), bool)
    for k in (1, -1):
        h, e = at("LeftHand") * [k, 1, 1], at("LeftForeArm") * [k, 1, 1]; eje = unit(h - e); r = c - h; t = r @ eje; r = r - t[:, None] * eje; fuera |= (np.linalg.norm(c - h, axis=1) < .17) & (t > -.16) & ((a * r).sum(1) < 0)
    o = m.keep(~fuera); o.nor, o.col, o.mats = m.nor[o.origin], m.col[o.origin], [q for q, x in zip(m.mats, fuera) if not x]; return o
def cerrar_frente(m):
    """Junta los dos delanteros de la camisa y deja uno montado sobre el otro."""
    x, y, z = m.co.T; fr = (y < at("Spine1")[1]) & (z < cue - .045); w = m.w[:, ARM].sum(1) < .3; dx = np.zeros(len(x)); zs = np.linspace(z.min(), cue - .045, 40); L = []
    for a in zs:
        q = fr & w & (np.abs(z - a) < .02) & (np.abs(x) < .12); p, n_ = x[q & (x > 0)], x[q & (x <= 0)]; L.append((p.min() if len(p) else 0, n_.max() if len(n_) else 0))
    L = np.array(L); k = np.ones(5) / 5; L = np.stack([np.convolve(np.pad(L[:, i], 2, "edge"), k, "valid") for i in (0, 1)], 1); d, i = np.interp(z, zs, L[:, 0]), np.interp(z, zs, L[:, 1]); arriba_ = 1 - smoothstep(cue - .09, cue - .045, z)
    m.co[:, 0] = x - np.where(fr & w, np.where(x > 0, (d + .006) * (1 - smoothstep(d + .01, d + .10, x)), (i - .006) * (1 - smoothstep(-i + .01, -i + .10, -x))), 0) * arriba_; m.co[:, 1] -= np.where(fr & w & (x > 0), .003 * (1 - smoothstep(.0, .03, m.co[:, 0])), 0); return m
def separar(m, minimo, zona=None):
    """Garantiza una distancia mínima al cuerpo."""
    q, n, _, _ = SUP.nearest(m.co); d = ((m.co - q) * n).sum(1); f = np.clip(minimo - d, 0, .05) * (1 if zona is None else zona(m.co)); m.co = m.co + n * vecinos(m.co, f, min)[:, None]; return m
def apretar(m, maximo, zona):
    q, n, _, _ = SUP.nearest(m.co); d = ((m.co - q) * n).sum(1); f = np.clip(d - maximo, 0, .05) * zona(m.co); m.co = m.co - n * vecinos(m.co, f, max)[:, None]; return m

cint = at("Spine")[2]; cad = at("LeftUpLeg")[2]; rod = at("LeftLeg")[2]; tob = at("LeftFoot")[2]; cue = at("Neck")[2]; top = B.top
def coser(m, niveles, fin, pin, gap=.005, suelto=.05, doblez=.35, grav=.8, cuadros=26, minimo=.006, grosor=.0035):
    """Refina, simula la caída y devuelve la malla final con dobladillo, normales de la malla fina y sombra propia."""
    ext = np.zeros(len(m.co)); L = [m]
    for _ in range(niveles): L.append(subdivide(L[-1]))
    alto = L[-1]; separar(alto, minimo); borde = np.concatenate([alto.co[l] for l in alto.boundary_loops()]); hem = dist_to(alto.co, borde)
    if SIM: alto.co = simulate(alto, cuerpo, np.clip(pin(alto, hem), 0, 1), 1 - smoothstep(.01, .06, hem), frames=cuadros, loosen=suelto, gap=gap, gravity=grav, bend=doblez)
    relax(alto, 1, .3); nor = alto.normals(); b = L[fin]; out = Mesh(alto.co[:len(b.co)], b.faces, b.uv, b.w); n0 = len(out.co)
    out = rim(out, .016, grosor); n = out.normals(); n[:n0] = unit(nor[:n0] + n[:n0] * .35); out.nor = n; return out
def acabado(m, extra=None, alcance=.07):
    ao = occlusion(m, 14, alcance, [cuerpo] if extra is None else extra); m.col = np.clip(.30 + .78 * ao, 0, 1); return m
def con(m, material): m.mat = material; return m
def unir(ms):
    """Une mallas con materiales distintos y conserva normales y sombra."""
    for m in ms:
        if not hasattr(m, "nor"): m.nor = m.normals()
        if not hasattr(m, "col"): m.col = np.ones(len(m.co))
        m.uv = [u if u.shape[1] == 4 else np.concatenate([u, u], 1) for u in m.uv]
    o = merge(ms); o.nor = np.concatenate([m.nor for m in ms]); o.col = np.concatenate([m.col for m in ms]); o.mats = sum([[m.mat] * len(m.faces) for m in ms], []); return o
def tubo(anillos, w, lados=40, cerrar=False):
    """Anillos (n,lados,3) → malla en cuadros con UV en metros."""
    A = np.asarray(anillos); n = len(A); co = A.reshape(-1, 3); f, uv = [], []; largo = np.r_[0, np.cumsum(np.linalg.norm(np.diff(A.mean(1) if cerrar else A[:, 0], axis=0), axis=1))]; per = np.linalg.norm(np.diff(A[0], axis=0), axis=1).mean()
    for i in range(n - 1):
        for j in range(lados):
            k = (j + 1) % lados; f.append((i * lados + j, i * lados + k, (i + 1) * lados + k, (i + 1) * lados + j)); uv.append(np.array([(j * per, largo[i]), ((j + 1) * per, largo[i]), ((j + 1) * per, largo[i + 1]), (j * per, largo[i + 1])]))
    return Mesh(co, f, uv, w(co))
def peso(n):
    def f(co): w = np.zeros((len(co), len(NAMES))); w[:, INDEX[n]] = 1; return w
    return f

class Piezas(dict):
    """Resultado por malla. Cada grupo terminado queda en <ajuste>/final para no repetir la simulación."""
    nuevas, grupo = [], None
    def __setitem__(self, k, v): self.nuevas.append(k); super().__setitem__(k, v)
SAL = Piezas(); LISTAS = AJ / "final"; LISTAS.mkdir(exist_ok=True); CAIDA = ("polera", "sueter", "camisa", "pantalon", "campana", "short", "falda", "capa", "vestido", "gala", "top")
def cerrar():
    if SAL.grupo and (SIM or SAL.grupo not in CAIDA): pickle.dump({k: SAL[k] for k in SAL.nuevas}, open(LISTAS / f"{G}_{SAL.grupo}.pkl", "wb"))
    SAL.grupo = None; SAL.nuevas.clear()
def quiero(n):
    cerrar(); f = LISTAS / f"{G}_{n}.pkl"
    if f.exists() and n not in (SOLO or []): SAL.update(pickle.load(open(f, "rb"))); return False
    if SOLO and n not in SOLO: return False
    SAL.grupo = n; return True
def arriba():
    zmax = lambda m, h: np.maximum(1.2 - h / .015, 0) * 0 + smoothstep(cue - .09, cue - .03, m.co[:, 2])
    holg = lambda co: smoothstep(cint + .06, cint - .02, co[:, 2])
    if quiero("polera"):
        m = uv_tela(pieza("polera")); SAL["polera"] = unir([con(acabado(coser(m, 2, 1, zmax, suelto=.06, minimo=.008)), "tela")]); log("polera")
    if quiero("sueter"):
        m = uv_tela(pieza("sueter")); SAL["abrigo"] = unir([con(acabado(coser(m, 1, 1, zmax, suelto=.09, doblez=2.0, minimo=.011, grosor=.007)), "tela")]); log("suéter")
    if quiero("camisa"):
        m = uv_tela(trozos(pieza("camisa"))[0]); SAL["blusa"] = unir([con(acabado(coser(m, 1, 1, zmax, suelto=.07, doblez=.25, minimo=.008)), "tela")]); log("camisa")
    if quiero("chaqueta"):
        T = trozos(pieza("chaqueta")); chica = [q for q in T[4:]]; corb = T[3]; cuello = T[2]; saco = uv_tela(T[0]); s = subdivide(saco); separar(s, .010)
        # Arrugas suaves de sastrería en codos y cintura; las solapas quedan firmes.
        co = s.co; codo = sum(np.exp(-((np.linalg.norm(co - at(l + "ForeArm"), axis=1) / .10) ** 2)) for l in ("Left", "Right")); cin = np.exp(-(((co[:, 2] - cint - .05) / .07) ** 2)) * smoothstep(.06, .12, np.abs(co[:, 0]))
        s.co = co + s.normals() * ((codo * .0035 + cin * .002) * fbm(co * [1, 1, 2.2], 26, 3, 4))[:, None]
        puno = [q for q in chica if len(q.faces) > 65]; bot = [q for q in chica if len(q.faces) <= 65]
        cc = subdivide(cuello)
        SAL["chaqueta"] = unir([con(acabado(s, [s, cuerpo][1:]), "tela")] + [con(acabado(q), "camisa_int") for q in [cc] + puno] + [con(acabado(subdivide(corb)), "corbata")] + [con(q, "boton") for q in bot]); log("chaqueta", len(s.faces))
    if quiero("blazer"):      # cruzado: sin el pantalón ni la corbata del traje
        T = trozos(pieza("blazer")); T = [q for q in T if q.co[:, 2].min() > tob + .3]; T.sort(key=lambda q: -len(q.co)); s = uv_tela(T[0]); s = subdivide(s); separar(s, .010); co = s.co
        codo = sum(np.exp(-((np.linalg.norm(co - at(l + "ForeArm"), axis=1) / .10) ** 2)) for l in ("Left", "Right")); s.co = co + s.normals() * (codo * .0035 * fbm(co * [1, 1, 2.2], 26, 3, 4))[:, None]
        SAL["blazer"] = unir([con(acabado(s), "tela"), con(acabado(subdivide(T[1])), "camisa_int")] + [con(acabado(q), "camisa_int") if len(q.co) > 80 else con(q, "boton") for q in T[3:]]); log("blazer", len(s.faces))
    if quiero("top"):
        m = uv_tela(pieza("top")); SAL["top"] = unir([con(acabado(coser(m, 0, 0, lambda q, h: smoothstep(cint + .10, cint + .20, q.co[:, 2]), suelto=.02, doblez=.5, minimo=.006)), "tela")]); log("top")
    if quiero("vestido"):
        m = uv_tela(pieza("vestido")); m.w = pesos_vestido(m); SAL["vestido"] = unir([con(acabado(coser(m, 0, 0, lambda q, h: smoothstep(cint - .04, cint + .05, q.co[:, 2]), suelto=.02, doblez=.2, cuadros=34, grav=1, minimo=.007), alcance=.10), "tela")]); log("vestido")
    if quiero("gala"):
        m = uv_tela(pieza("gala")); m.w = pesos_vestido(m); k = 1 - smoothstep(tob, rod, m.co[:, 2]); m.co[:, :2] *= (1 - .32 * k)[:, None]; m.co[:, 2] = np.maximum(m.co[:, 2] + .055 * k, .02)      # la cola, más angosta para poder caminar
        SAL["gala"] = unir([con(acabado(coser(m, 1, 1, lambda q, h: smoothstep(cad - .22, cad - .02, q.co[:, 2]), suelto=.0, doblez=4., cuadros=14, grav=.35, minimo=.006), alcance=.10), "tela")]); log("gala")
    for n in ("vestido", "gala"):
        if n in SAL: apretar(SAL[n], .010, lambda co: smoothstep(cue - .075, cue - .05, co[:, 2])); separar(SAL[n], .005)
    if "blusa" in SAL:
        m = cerrar_frente(SAL["blusa"] if mujer else sin_forro(SAL["blusa"])); SAL.update(blusa=m); d = np.min([np.linalg.norm(m.co - at("LeftHand") * [k, 1, 1], axis=1) for k in (1, -1)], axis=0); m.col = np.maximum(m.col, .85 * (1 - smoothstep(.09, .13, d)))      # el puño es doble: sin sombra entre capas
    for n in ("polera", "abrigo", "blusa", "chaqueta", "blazer", "top"):
        if n in SAL: separar(SAL[n], .019, lambda co: holg(co)); separar(SAL[n], .005)

def abajo():
    alto = lambda m, h: smoothstep(cad - .01, cad + .05, m.co[:, 2])
    cin = lambda co: smoothstep(cint - .10, cint - .03, co[:, 2])
    if quiero("pantalon"):
        m = uv_tela(pieza("pantalon")); SAL["pantalon"] = unir([con(acabado(coser(m, 2, 1, alto, suelto=.06, doblez=.6, minimo=.006)), "tela")]); log("pantalón")
    if quiero("campana"):
        m = uv_tela(pieza("pantalon")); z = m.co[:, 2]; k = smoothstep(rod + .03, tob - .02, z)
        for s in (1, -1):
            v = np.sign(m.co[:, 0]) == s; r, a = B.J[INDEX["LeftLeg"]] * [s, 1, 1], B.J[INDEX["LeftFoot"]] * [s, 1, 1]; t = np.clip((r[2] - z) / (r[2] - a[2]), 0, 1.2); eje = r + (a - r) * t[:, None]
            d = (m.co - eje) * [1, 1, 0]; f = 1 + .95 * k; m.co = np.where(v[:, None], eje * [1, 1, 0] + d * f[:, None] + [0, 0, 1] * z[:, None], m.co)
        m.co[:, 2] -= .055 * smoothstep(rod, tob, z); m.co[:, 0] = np.where(z < rod, np.sign(m.co[:, 0]) * np.maximum(np.abs(m.co[:, 0]), .008), m.co[:, 0])
        SAL["campana"] = unir([con(acabado(coser(m, 2, 1, alto, suelto=.08, doblez=.3, minimo=.006)), "tela")]); log("campana")
    if quiero("short"):
        if mujer: T = trozos(pieza("short"))[:2]; m = uv_tela(min(T, key=lambda q: q.co[:, 2].mean())); lvl = (1, 1)
        else:
            m = trozos(pieza("camisa"))[1]; m = uv_tela(clip(m, (0, 0, rod + .07), (0, 0, 1))); m.co = m.co + m.normals() * (.012 * smoothstep(cad, rod + .07, m.co[:, 2]))[:, None]; lvl = (2, 2) if len(m.faces) < 700 else (1, 1)
        SAL["short"] = unir([con(acabado(coser(m, *lvl, alto, suelto=.04, doblez=1.2, minimo=.006, grosor=.005)), "tela")]); log("short")
    if quiero("falda"):
        m = uv_tela(pieza("falda")); d = m.co[:, 2]; m.w = pesos_falda(m)
        SAL["falda"] = unir([con(acabado(coser(m, 1, 1, lambda q, h: smoothstep(cint - .07, cint - .03, q.co[:, 2]), suelto=.02, doblez=.15, cuadros=34, grav=1, minimo=.006), alcance=.12), "tela")]); log("falda")
    if quiero("minifalda"):
        m = uv_tela(pieza("minifalda")); m.w = pesos_falda(m); separar(m, .008); SAL["minifalda"] = unir([con(acabado(m, alcance=.05), "tela")]); log("minifalda")
    for n in ("pantalon", "campana", "short", "falda", "minifalda"):
        if n in SAL: separar(SAL[n], .004); apretar(SAL[n], .009, cin)
        if n in SAL and "falda" not in n: uv_pierna(SAL[n])

def uv_pierna(m):
    """Segunda UV cilíndrica por pierna, con la hebra vertical y la costura por dentro."""
    r, a, c = at("LeftLeg"), at("LeftFoot"), at("LeftUpLeg")
    for i, f in enumerate(m.faces):
        p = m.co[list(f)]; s = np.sign(p[:, 0].mean()) or 1; z = p[:, 2]; ex = np.interp(z, [a[2], r[2], c[2]], [a[0], r[0], c[0]]) * s; ey = np.interp(z, [a[2], r[2], c[2]], [a[1], r[1], c[1]])
        t = np.arctan2(p[:, 1] - ey, (p[:, 0] - ex) * s); m_ = np.arctan2(p[:, 1].mean() - ey.mean(), (p[:, 0].mean() - ex.mean()) * s); t = m_ + (t - m_ + np.pi) % (2 * np.pi) - np.pi
        m.uv[i] = np.concatenate([m.uv[i][:, :2], np.stack([t * .085 * s, z], 1)], 1)

def pesos_falda(m):
    z = m.co[:, 2]; w = np.zeros((len(z), len(NAMES))); a = smoothstep(cad + .03, rod + .05, z) * .75; der = .5 + .5 * np.clip(m.co[:, 0] / .13, -1, 1); r = smoothstep(rod + .10, tob + .1, z) * .4
    w[:, INDEX["Hips"]] = 1 - a
    for l, q in (("Left", der), ("Right", 1 - der)): w[:, INDEX[l + "UpLeg"]] = a * q * (1 - r); w[:, INDEX[l + "Leg"]] = a * q * r
    return w

def pesos_vestido(m):
    """Arriba sigue al torso; de la cadera hacia abajo, como falda."""
    k = (1 - smoothstep(cad - .02, cad + .10, m.co[:, 2]))[:, None]; return m.w * (1 - k) + pesos_falda(m) * k
def aligerar(m, caras):
    """Reduce una malla muy densa conservando su textura."""
    from mathutils.kdtree import KDTree
    me = bpy.data.meshes.new("a"); me.from_pydata(m.co.tolist(), [], m.faces); me.uv_layers.new(name="u").uv.foreach_set("vector", np.concatenate([u[:, :2] for u in m.uv]).astype(np.float32).ravel()); o = bpy.data.objects.new("a", me); bpy.context.scene.collection.objects.link(o)
    d = o.modifiers.new("d", "DECIMATE"); d.ratio = caras / sum(len(f) - 2 for f in m.faces); e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); co = np.array([v.co[:] for v in e.vertices]); uv = np.array([u.vector[:] for u in e.uv_layers[0].uv])
    k = KDTree(len(m.co)); [k.insert(p, i) for i, p in enumerate(m.co)]; k.balance(); w = m.w[[k.find(p)[1] for p in co]]; f = [tuple(p.vertices) for p in e.polygons]; u = [uv[p.loop_start:p.loop_start + p.loop_total] for p in e.polygons]; bpy.data.objects.remove(o, do_unlink=True); return Mesh(co, f, u, w)

def accesorios():
    ojo = B.eyes[0]; cab = cuerpo.co[cuerpo.w[:, INDEX["Head"]] > .95]; cy = (cab[:, 1].min() + cab[:, 1].max()) / 2 + .012; cen = np.array([0, cy, top - .108]); g = np.linspace(0, 2 * np.pi, 48, endpoint=False)
    if quiero("sombrero"):
        m = uv_tela(pieza("sombrero")); s = subdivide(m); SAL["sombrero"] = unir([con(acabado(s), "tela")])
    if quiero("boina"):
        rx, ry = .083 * (1 if mujer else 1.05), .101 * (1 if mujer else 1.05); an = []
        for r, z, c in [(1.02, -.012, 0), (1.05, .002, 0), (1.12, .012, .1), (1.42, .022, .45), (1.62, .045, .8), (1.55, .072, 1), (1.22, .092, 1), (.72, .102, 1), (.25, .104, 1), (.02, .104, 1)]:
            an.append(np.stack([np.cos(g) * rx * r + .022 * c, np.sin(g) * ry * r + .012 * c, z + .030 - .040 * c * np.clip(np.cos(g), 0, 1) - .10 * (np.sin(g) * ry) * -.45 + 0 * g], 1) + cen)
        m = tubo(an, peso("Head"), 48); s = subdivide(m); pl = s.co - cen; s.co = s.co + s.normals() * (.0035 * fbm(s.co, 30, 3, 8) * smoothstep(.095, .13, np.hypot(pl[:, 0], pl[:, 1])))[:, None]
        rabo = tubo([np.stack([np.cos(g[::6]) * .004 + .022, np.sin(g[::6]) * .004 + .012, 0 * g[::6] + z], 1) + cen for z in (.128, .142, .150)], peso("Head"), 8)
        s = rim(s, .014, .004); SAL["boina"] = unir([con(acabado(s), "tela"), con(rabo, "tela")]); log("boina")
    if quiero("bufanda"):
        cu = cuerpo.co[np.abs(cuerpo.co[:, 2] - cue - .03) < .012]; cu = cu[np.abs(cu[:, 0]) < .09]; c = np.array([0, (cu[:, 1].min() + cu[:, 1].max()) / 2, cue - .016]); R = np.array([np.ptp(cu[:, 0]) / 2, np.ptp(cu[:, 1]) / 2]) + .026; pz = []
        def rollo(cam, an_, al, giro, w, cerrado=True):
            cam = np.asarray(cam); T_ = unit(np.gradient(cam, axis=0)); fuera = unit((cam - c) * [1, 1, 0]); q = np.linspace(0, 2 * np.pi, 28, endpoint=False); L = []
            for i, (p, t, o) in enumerate(zip(cam, T_, fuera)):
                b = unit(np.cross(t, o)); r = 1 + .16 * np.sin(q * 3 + i * .35 + giro) + .09 * np.sin(q * 7 - i * .22); L.append(p + o * (np.cos(q) * an_ * r)[:, None] + b * (np.sin(q) * al * r)[:, None])
            return tubo(L, w, 28, True)
        wt = lambda co: SUP.weights(co - [0, 0, .02]) * 0 + peso("Spine2")(co) * .75 + peso("Neck")(co) * .25
        for k, (dz, e) in enumerate(((0, 1.05), (.032, .92))):
            a = np.linspace(0, 2 * np.pi, 49); pz.append(rollo(np.stack([np.cos(a) * R[0] * e * 1.06, np.sin(a) * R[1] * e * 1.08, .010 * np.sin(a * 2 + k) - .020 * np.clip(-np.sin(a), 0, 1) + dz], 1) + c, .021, .030, k * 2, wt))
        sf = SUP
        for x, largo, dy in ((.045, .40, .030), (-.012, .30, .038)):
            z = np.linspace(cue - .005, cue - largo, 22); cam = []
            for zz in z: h = sf.ray((x, -1, zz), (0, 1, 0), 2.); cam.append([x * (1 + .5 * (z[0] - zz)), (h[0][1] if h else c[1]) - dy, zz])
            cam = np.array(cam); cam[:, 1] = np.minimum.accumulate(cam[:, 1]); q = np.linspace(-1, 1, 15); F = []
            for i, p in enumerate(cam): F.append(np.concatenate([np.stack([p[0] + q * .050, p[1] + .006 * np.sin(q * 5 + i * .12) - .004, 0 * q + p[2]], 1), np.stack([p[0] + q[::-1] * .050, p[1] + .006 * np.sin(q[::-1] * 5 + i * .12) + .003, 0 * q + p[2]], 1)]))
            pz.append(tubo(F[::-1], peso("Spine2"), 30)); b = cam[-1]
            for j in range(13): xx = b[0] - .047 + j * .0078; pz.append(tubo([np.stack([xx + np.cos(g[::8]) * r, b[1] + np.sin(g[::8]) * r, 0 * g[::8] + b[2] - d], 1) for r, d in ((.0022, .045), (.0028, .02), (.003, -.004))], peso("Spine2"), 6))
        SAL["bufanda"] = unir([con(acabado(q, [cuerpo]), "tela") for q in pz]); log("bufanda")
    if quiero("capa"):
        hom = abs(at("LeftArm")[0]); a = np.linspace(-1.0, np.pi + 1.0, 71); F = []; cy2 = at("Neck")[1] + .012
        for t in np.linspace(0, 1, 34):
            z = cue + .012 - (cue - rod - .02) * t; s = smoothstep(0, .13, t); rx = (.066 + (hom + .035 - .066) * s) + .10 * t; ry = .066 + .085 * s + .12 * t
            F.append(np.stack([np.cos(a) * rx, cy2 + np.sin(a) * ry + .02 * s, 0 * a + z - 0.03 * s * np.abs(np.cos(a)) ** 2], 1))
        F = np.array(F); n, l = F.shape[:2]; f, uv = [], []
        for i in range(n - 1):
            for j in range(l - 1): f.append((i * l + j, (i + 1) * l + j, (i + 1) * l + j + 1, i * l + j + 1)); uv.append(np.array([(j * .017, i * .035), (j * .017, (i + 1) * .035), ((j + 1) * .017, (i + 1) * .035), ((j + 1) * .017, i * .035)]) * [1, -1])
        m = Mesh(F.reshape(-1, 3), f, [np.concatenate([u, u], 1) for u in uv]); t = np.repeat(np.linspace(0, 1, n), l); w = peso("Spine2")(m.co); k = smoothstep(.25, 1, t) * .5; w *= (1 - k)[:, None]; w[:, INDEX["Hips"]] = k; m.w = w
        q = coser(m, 1, 1, lambda q, h: smoothstep(cue - .075, cue - .035, q.co[:, 2]), suelto=.10, doblez=.12, cuadros=40, grav=1, minimo=.045, gap=.012); separar(q, .040)
        bro = tubo([np.stack([np.cos(g[::3]) * r, 0 * g[::3] - y, np.sin(g[::3]) * r], 1) + [0, cuerpo.co[(np.abs(cuerpo.co[:, 0]) < .01) & (np.abs(cuerpo.co[:, 2] - cue + .035) < .01)][:, 1].min(), cue - .03] for r, y in ((.014, .02), (.015, .026), (.011, .030), (.001, .031))], peso("Spine2"), 16)
        SAL["capa"] = unir([con(acabado(q, alcance=.12), "tela"), con(bro, "oro")]); log("capa")
    # Joyas, lentes y guantes: van en el camarín.
    if quiero("aros"):
        ore = cuerpo.co[B.groups["ears"][:NB] > .5]; bajo = ore[ore[:, 0] > 0]; p = bajo[np.argsort(bajo[:, 2])[:10]].mean(0) + [.003, -.002, -.002]; pz = []
        for s in (1, -1):
            R_ = .015; L = [np.stack([0 * g[::6] + p[0] * s + np.sin(g[::6]) * .0014, p[1] + np.cos(h) * (R_ + np.cos(g[::6]) * .0014), p[2] - R_ + np.sin(h) * (R_ + np.cos(g[::6]) * .0014)], 1) for h in np.linspace(0, 2 * np.pi, 37)]; pz.append(con(tubo(L, peso("Head"), 8), "oro"))
        SAL["aros"] = unir(pz)
        a = np.linspace(0, 2 * np.pi, 73); L = []
        for h in a:
            d = np.array([math.sin(h), -math.cos(h), 0]); z = cue - .022 - .040 * max(0, math.cos(h)) + .030 * max(0, -math.cos(h)); o = np.array([0, at("Neck")[1], z]) + d * .35; hit = SUP.ray(o, -d, 1); q = (hit[0] if hit else o - d * .28) + d * .0035; L.append(np.stack([q[0] + d[0] * np.cos(g[::8]) * .0013, q[1] + d[1] * np.cos(g[::8]) * .0013, q[2] + np.sin(g[::8]) * .0013], 1))
        q = np.mean(L[0], 0) + [0, -.003, -.010]; dije = tubo([np.stack([np.cos(g[::4]) * r, 0 * g[::4] + y, np.sin(g[::4]) * r * 1.35], 1) + q for r, y in ((.001, .003), (.0065, .002), (.0065, -.001), (.001, -.004))], peso("Spine2"), 12)
        SAL["collar"] = unir([con(tubo(L, lambda co: SUP.weights(co), 6), "oro"), con(dije, "oro")]); log("joyas")
    if quiero("guantes"): SAL["guantes"] = unir([con(acabado(afinar_dedos(pieza("guantes"))), "cuero")])

def afinar_dedos(m):
    """Adelgaza los dedos de la mujer hacia el eje de cada hueso, sin cambiar su largo."""
    if not mujer: return m
    for l in ("Left", "Right"):
        for d in ("Thumb", "Index", "Middle", "Ring", "Pinky"):
            for k in (1, 2, 3):
                n = f"{l}Hand{d}{k}"; a = at(n); b = at(f"{l}Hand{d}{k + 1}") if k < 3 else B.tips[f"{l}Hand{d}"]; e = unit(b - a); w = m.w[:, INDEX[n]]; r = m.co - a; r = r - (r @ e)[:, None] * e; m.co = m.co - r * (.17 * w)[:, None]
    return m
def persona():
    """Cabeza con cuatro caras, brazos, manos, piernas, pies y una malla base opaca. No hay torso desnudo en el modelo."""
    b = cuerpo; f = b.faces; c = face_mean(b, b.co); br = face_mean(b, b.w[:, ARM].sum(1)[:, None])[:, 0]; pecho = cue - .135
    mano = np.zeros(len(f), bool)
    for s in ("Left", "Right"): d = unit(at(s + "Hand") - at(s + "ForeArm")); mano |= ((c - at(s + "Hand")) @ d > -.012) & (br > .9) & (np.sign(c[:, 0]) == np.sign(d[0]))
    muslo = cad - .08; zona = dict(cabeza=(c[:, 2] > pecho) & (br < .5), manos=mano, brazos=(br >= .5) & ~mano, pies=c[:, 2] < tob + .02, piernas=(c[:, 2] < muslo) & (c[:, 2] >= tob + .02) & (br < .5))
    for n, z in zona.items():
        m = b.keep(z); m = afinar_dedos(m) if n == "manos" else m; m.nor = SUP.n[m.origin]; m.col = np.ones(len(m.co))
        if n == "cabeza": ao = occlusion(m, 18, .03, [cuerpo]); m.col = np.clip(.72 + .33 * ao, 0, 1); m.claves = [k[:NB][m.origin] for k in CARAS]
        m.uv = [np.concatenate([u, u], 1) for u in m.uv]; m.mats = ["piel"] * len(m.faces); SAL[n] = m
    # Base opaca: torso siempre puesto; las piernas cortas solo se ven cuando todavía no hay prenda de abajo.
    s = B.suit; cs = face_mean(s, s.co); bs = face_mean(s, s.w[:, ARM].sum(1)[:, None])[:, 0]; hondo = .0075
    for nombre, z0, z1 in (("malla", cad - .10, cue - .122), ("malla_pierna", cad - .21, cad - .03)):
        m = subdivide(s.keep((bs < .85) & (cs[:, 2] > z0 - .05) & (cs[:, 2] < z1 + .05))); m = clip(clip(m, (0, 0, z0), (0, 0, 1)), (0, 0, z1), (0, 0, -1)); hx = at("LeftArm")[0] + .004; m = clip(clip(m, (hx, 0, 0), (-1, 0, 0)), (-hx, 0, 0), (1, 0, 0)) if nombre == "malla" else m; q, nn, _, _ = SUP.nearest(m.co); d = dist_to(m.co, np.concatenate([m.co[l] for l in m.boundary_loops()]))
        m.co = q + nn * (.0016 - hondo * smoothstep(.015, .05, d))[:, None]; hondo = 0
        if nombre == "malla_pierna": m.co = m.co + nn * .0014
        m = rim(m, .008, .001); m.mat = "malla"; SAL[nombre] = unir([m])
    for n in P:
        if n.startswith(("ojos", "pestana", "ceja", "lentes")):
            m = pieza(n); m.claves = [q + [0, 0, LIFT] for q in P[n]["co"][:1 if n[0] == "l" else None]]
            if n == "ojos":      # sin la córnea transparente: el brillo lo da el material
                k = np.array([not (u[:, 0].mean() > .84 and u[:, 1].mean() < .16) for u in m.uv]); q = m.keep(k); q.claves = [c[q.origin] for c in m.claves]; m = q
            m.w = peso("Head")(m.co); m.mat = "ojos" if n == "ojos" else ("lente" if n.startswith("lentes") else "pestana" if n[0] == "p" else "ceja"); k = m.claves; m = unir([m]); m.claves = k; m.gestos = P[n].get("gestos", {}); SAL[n] = m
        elif n.startswith("pelo"):
            m = peinar(n[5:], pieza(n))
            if len(m.faces) < 2700: m = subdivide(m)
            n2 = unit(unit(m.co - cen_cabeza()) * .8 + m.normals()); m.nor = n2; m.col = np.clip(.35 + .72 * occlusion(m, 10, .03, [cuerpo]), 0, 1); m.mat = "pelo"; r = m.co - [0, cen_cabeza()[1], top]; m.uv = [np.concatenate([u[:, :2], r[list(f)][:, [2, 1]] * [1, 1]], 1) for f, u in zip(m.faces, m.uv)]; SAL[n] = unir([m])      # UV2: alto y fondo, para esconder el pelo bajo un gorro
        elif n.startswith("zapato"): m = pieza(n); m = aligerar(m, 7000) if len(m.faces) > 9000 else m; SAL[n] = unir([con(acabado(m), "cuero")])
    # Expresión amable: comisuras apenas arriba y cejas sin fruncir.
    lab = B.groups["lips"][:NB][SAL["cabeza"].origin] > .5; nuevas = []
    k = SAL["cabeza"].claves[0]; c = k[lab][np.argmax(k[lab][:, 0])]; d = np.min([np.linalg.norm(k - c * [q, 1, 1], axis=1) for q in (1, -1)], axis=0); e = np.exp(-(d / .013) ** 2); gesto = np.stack([np.sign(k[:, 0]) * e * .0010, 0 * e, e * .0026], 1); nuevas = [k + gesto for k in SAL["cabeza"].claves]
    SAL["cabeza"].claves = nuevas; SAL["cabeza"].co = nuevas[0]; SAL["cabeza"].labios = nuevas[0] + D["labios"][:NB][SAL["cabeza"].origin]; SAL["cabeza"].gestos = {k: v[:NB][SAL["cabeza"].origin] for k, v in D["gestos"].items()}
    for i in range(4):
        m = SAL[f"ceja{i}"]; alza = .0030 * (1 - smoothstep(.012, .042, np.abs(m.claves[0][:, 0]))); m.claves = [k + alza[:, None] * [0, 0, 1] for k in m.claves]; m.co = m.claves[0]
    log("persona")
def peinar(n, m):
    """Cortes modernos hechos a partir de las mallas CC0: largo, ondas, asimetría, moño y degradado."""
    men = at("Head")[2] - .012; x, y, z = m.co.T; piso = z.min()      # altura del mentón, aprox.
    def estirar(baja, zona=1.):
        t = np.clip((men + .03 - m.co[:, 2]) / max(men + .03 - piso, 1e-3), 0, 1); m.co[:, 2] -= baja * t * t * zona
    if n == "lob": estirar(.115); m.co[:, 1] -= .010 * smoothstep(men, cue - .05, m.co[:, 2]) * (m.co[:, 1] < at("Head")[1])
    if n == "bob": estirar(-.040)
    if n == "asimetrico": estirar(.125, smoothstep(-.02, .06, x)); estirar(-.055, 1 - smoothstep(-.06, -.02, x))
    if n == "ondas":
        c = cen_cabeza(); a = np.arctan2(y - c[1], x); k = 1 - smoothstep(top - .26, top - .10, z); r = unit(np.stack([x, y - c[1], 0 * x], 1)); t = np.stack([-r[:, 1], r[:, 0], 0 * x], 1)
        f = z * 2 * np.pi / .105 + 2.2 * np.sin(a * 3); m.co = m.co + r * (.014 * k * np.sin(f) + .014 * k)[:, None] + t * (.012 * k * np.cos(f))[:, None]
    if n == "mono":
        T = trozos(m); alta = [q for q in T if q.co[:, 2].min() > men - .09]      # sin los mechones de la cola
        base = merge(alta); c = cen_cabeza() + [0, .072, .098]; s = np.linspace(0, 1, 150); pz = [base]; g = np.linspace(0, 2 * np.pi, 14, endpoint=False)
        eje = unit(np.array([0, .62, .78])); u = np.array([1., 0, 0]); v = np.cross(eje, u); an = []; q = s * 2 * np.pi * 3.2; R = .040 * (1 - s * .62); h = -.012 + .046 * s; cam = c + (np.cos(q) * R)[:, None] * u + (np.sin(q) * R)[:, None] * v + h[:, None] * eje; ta = unit(np.gradient(cam, axis=0))
        for p, d, e in zip(cam, ta, s): o = unit(p - c - eje * ((p - c) @ eje)); b = np.cross(d, o); w = .019 * (1 - .35 * e) * min(1, (1 - e) * 12 + .15); an.append(p + (np.cos(g) * w)[:, None] * o + (np.sin(g) * w)[:, None] * b)
        r = tubo(np.array(an), peso("Head"), 14, True); L_ = max(q[:, 1].max() for q in r.uv); r.uv = [np.stack([.015 + .13 * np.abs((q[:, 0] / (14 * np.linalg.norm(np.diff(an[0], axis=0), axis=1).mean())) * 2 - 1), .06 + .12 * np.abs((q[:, 1] / L_ * 8) % 2 - 1)], 1) for q in r.uv]; pz.append(r); m = merge(pz)
    if n == "degradado": f = face_mean(m, m.co); m = m.keep(f[:, 2] > top - .062 - .10 * np.clip(f[:, 1] - cen_cabeza()[1], -.05, .10) * -1)
    if n in ("largo", "ondas", "trenza", "cola", "mono"):      # el casco sigue la cabeza: sin punta arriba
        q, nn, _, _ = SUP.nearest(m.co); d = ((m.co - q) * nn).sum(1); m.co = m.co - nn * (np.clip(d - .014, 0, .06) * smoothstep(top - .09, top - .03, q[:, 2]) * (d < .045))[:, None]
    if n in ("largo", "ondas", "lob", "capas"): b = m.co[:, 2] < cue + .03; q, nn, _, _ = SUP.nearest(m.co); d = ((m.co - q) * nn).sum(1); m.co = m.co + nn * (np.clip(.022 - d, 0, .05) * b)[:, None]
    return m
def cen_cabeza(): return np.array([0, at("Head")[1] - .01, top - .10])

def exportar(SAL, f):
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    ar = bpy.data.armatures.new("Esqueleto"); ob = bpy.data.objects.new("Esqueleto", ar); bpy.context.scene.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob; bpy.ops.object.mode_set(mode="EDIT")
    for i, n in enumerate(NAMES): e = ar.edit_bones.new(n); e.head = B.J[i]; e.tail = B.J[i] + [0, .04, 0]; e.parent = ar.edit_bones[NAMES[PARENT[i]]] if PARENT[i] >= 0 else None
    bpy.ops.object.mode_set(mode="OBJECT"); tot = 0
    for n, m in SAL.items():
        me = bpy.data.meshes.new(n); me.from_pydata(m.co.tolist(), [], m.faces); U = np.concatenate(m.uv).astype(np.float32); o = bpy.data.objects.new(n, me); bpy.context.scene.collection.objects.link(o)
        for k, nom in enumerate(("UV", "UV2")): me.uv_layers.new(name=nom).uv.foreach_set("vector", U[:, k * 2:k * 2 + 2].ravel())
        ca = me.color_attributes.new("Color", "BYTE_COLOR", "POINT"); C = np.ones((len(m.co), 4), np.float32); C[:, :3] = m.col[:, None]; ca.data.foreach_set("color", C.ravel()); me.color_attributes.active_color = ca
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons)); nom = list(dict.fromkeys(m.mats))
        for q in nom: me.materials.append(bpy.data.materials.get(q) or bpy.data.materials.new(q))
        me.polygons.foreach_set("material_index", [nom.index(q) for q in m.mats])
        if len(me.polygons) != len(m.faces): raise SystemExit("malla inválida " + n)
        me.normals_split_custom_set_from_vertices(np.where(np.isfinite(m.nor), m.nor, 0).tolist())
        for i in range(len(NAMES)):
            v = np.nonzero(m.w[:, i] > .004)[0]
            if len(v):
                vg = o.vertex_groups.new(name=NAMES[i]); q = np.round(m.w[v, i], 3)
                for x in np.unique(q): vg.add(v[q == x].tolist(), float(x), "REPLACE")
        if hasattr(m, "claves"):
            o.shape_key_add(name="Basis")
            for k in range(1, len(m.claves)): s = o.shape_key_add(name=f"cara{k}"); s.data.foreach_set("co", m.claves[k].astype(np.float32).ravel()); s.value = 0
            if hasattr(m, "labios"): s = o.shape_key_add(name="labios"); s.data.foreach_set("co", m.labios.astype(np.float32).ravel()); s.value = 0
            for k, v in getattr(m, "gestos", {}).items(): s = o.shape_key_add(name=k); s.data.foreach_set("co", (m.claves[0] + v).astype(np.float32).ravel()); s.value = 0
        o.parent = ob; o.modifiers.new("a", "ARMATURE").object = ob; tr = sum(len(f) - 2 for f in m.faces); tot += tr; print("  ", n, tr, nom)
    bpy.ops.export_scene.gltf(filepath=str(f), export_format="GLB", export_animations=False, export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_morph_normal=True, export_materials="EXPORT", export_image_format="NONE")
    log("exportado", f.name, round(f.stat().st_size / 1e6, 1), "MB", tot, "triángulos")

# Con solo=a,b se rehacen esos grupos; el resto sale de lo ya guardado.
if quiero("persona"): persona()
arriba(); abajo(); accesorios()
if mujer:
    import types, diseno, adornos
    diseno.coleccion(types.SimpleNamespace(**globals())); adornos.adornos(types.SimpleNamespace(**globals()))
cerrar()
# El cuerpo va sin pelo; cada corte sale aparte, para la biblioteca (tools/empacar.py).
DEST = next((pathlib.Path(a[4:]) for a in A if a.startswith("sal=")), RAIZ / "assets/modelos")
exportar({k: v for k, v in SAL.items() if not k.startswith("pelo_")}, DEST / f"{G}.glb")
for k, v in SAL.items():
    if k.startswith("pelo_"): d = RAIZ / "build/peinados" / k[5:]; d.mkdir(parents=True, exist_ok=True); exportar({k: v}, d / f"{G}.glb")
print("VESTIR LISTO")
