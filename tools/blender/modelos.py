"""Escenario propio de La Vitrina e íconos de las prendas (que hace vestir.py).
Uso: blender -b --factory-startup -P tools/blender/modelos.py -- [escenario] [iconos]"""
import bpy, math, sys, pathlib
from mathutils import Vector
RAIZ = pathlib.Path(__file__).resolve().parents[2]
MODOS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["escenario"]
S = 28  # lados por anillo

def limpiar():
    bpy.ops.wm.read_factory_settings(use_empty=True)

MATS = {}
def mat(nombre, color=(.8, .8, .8), rug=.6, metal=0.0, emite=0.0):
    m = bpy.data.materials.get(nombre)
    if m: return m
    color = tuple(c ** 2.2 for c in color)  # los colores se escriben en sRGB
    m = bpy.data.materials.new(nombre); m.use_nodes = True; m.use_backface_culling = False
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1); b.inputs["Roughness"].default_value = rug; b.inputs["Metallic"].default_value = metal
    if emite:
        b.inputs["Emission Color"].default_value = (*color, 1); b.inputs["Emission Strength"].default_value = emite
    return m

class Pieza:
    """Junta tubos y elipsoides con UV en metros y pesos por vértice."""
    def __init__(s, nombre): s.n = nombre; s.v = []; s.f = []; s.uv = []; s.w = []; s.m = []; s.mats = []
    def _mat(s, m):
        if m not in s.mats: s.mats.append(m)
        return s.mats.index(m)
    def tubo(s, anillos, peso, m, pliegue=None, tapas=(False, False), sub=3, arco=None):
        """anillos: (x, y, z, rx, ry). Se suavizan con Catmull-Rom. pliegue(t, ang) devuelve un factor de radio."""
        A = [Vector(a) for a in (tuple(map(float, q)) for q in anillos)]
        R = []
        for i in range(len(A) - 1):
            p0, p1, p2, p3 = A[max(i - 1, 0)], A[i], A[i + 1], A[min(i + 2, len(A) - 1)]
            for k in range(sub):
                t = k / sub
                R.append(.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
        R.append(A[-1])
        im = s._mat(m); base = len(s.v); largo = 0; n = len(R)
        lados = S if not pliegue else S * 3
        for i, r in enumerate(R):
            c = Vector(r[:3]); a = Vector(R[max(i - 1, 0)][:3]); b = Vector(R[min(i + 1, n - 1)][:3])
            eje = (b - a).normalized() if (b - a).length > 1e-6 else Vector((0, 0, 1))
            if abs(eje.z) > .97: eje = Vector((0, 0, 1 if eje.z > 0 else -1))
            u = Vector((0, 1, 0)).cross(eje).normalized() if abs(eje.y) < .9 else Vector((1, 0, 0))
            w = eje.cross(u)
            if i: largo += (c - Vector(R[i - 1][:3])).length + abs(r[3] - R[i - 1][3]) * .7
            for j in range(lados + 1):
                ang = (2 * math.pi * j / lados) if arco is None else arco[0] + (arco[1] - arco[0]) * j / lados
                k = pliegue(i / (n - 1), ang) if pliegue else 1
                p = c + u * math.cos(ang) * r[3] * k + w * math.sin(ang) * r[4] * k
                s.v.append(p); s.uv.append((ang * .16, largo)); s.w.append(peso(p, i / (n - 1)))
        L = lados + 1
        for i in range(n - 1):
            for j in range(lados):
                q = base + i * L + j; s.f.append((q, q + 1, q + L + 1, q + L)); s.m.append(im)
        for lado, i in ((0, 0), (1, n - 1)):
            if tapas[lado]:
                s.v.append(Vector(R[i][:3])); s.uv.append((0, 0)); s.w.append(peso(s.v[-1], i / (n - 1))); k = len(s.v) - 1
                for j in range(lados):
                    q = base + i * L + j; s.f.append((k, q, q + 1) if lado else (k, q + 1, q)); s.m.append(im)
        return s
    def bola(s, c, r, peso, m, lados=20, anillos=12, corte=None):
        im = s._mat(m); base = len(s.v); c = Vector(c); r = r if hasattr(r, "__len__") else (r, r, r)
        for i in range(anillos + 1):
            f = -math.pi / 2 + math.pi * i / anillos
            for j in range(lados + 1):
                a = 2 * math.pi * j / lados
                p = c + Vector((math.cos(f) * math.cos(a) * r[0], math.cos(f) * math.sin(a) * r[1], math.sin(f) * r[2]))
                if corte: p = corte(p)
                s.v.append(p); s.uv.append((a * .16, f * .16)); s.w.append(peso(p, 0))
        for i in range(anillos):
            for j in range(lados):
                q = base + i * (lados + 1) + j; s.f.append((q, q + 1, q + lados + 2, q + lados + 1)); s.m.append(im)
        return s
    def caja(s, c, m3, peso, m):
        im = s._mat(m); c = Vector(c)
        for eje in range(3):
            for sg in (-1, 1):
                b = len(s.v); u, w = (eje + 1) % 3, (eje + 2) % 3
                for a, d in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    p = Vector((0, 0, 0)); p[eje] = sg * m3[eje]; p[u] = a * m3[u]; p[w] = d * m3[w]
                    s.v.append(c + p); s.uv.append((p[u], p[w])); s.w.append(peso(c + p, 0))
                s.f.append((b, b + 1, b + 2, b + 3) if sg > 0 else (b, b + 3, b + 2, b + 1)); s.m.append(im)
        return s
    def crear(s, arm=None):
        me = bpy.data.meshes.new(s.n); me.from_pydata(s.v, [], s.f); o = bpy.data.objects.new(s.n, me); bpy.context.scene.collection.objects.link(o)
        for m in s.mats: me.materials.append(m)
        capa = me.uv_layers.new(name="UV")
        for p, im in zip(me.polygons, s.m):
            p.material_index = im; p.use_smooth = True
            for l in p.loop_indices: capa.data[l].uv = s.uv[me.loops[l].vertex_index]
        if arm:
            for i, w in enumerate(s.w):
                for h, q in w.items():
                    if q > .001: (o.vertex_groups.get(h) or o.vertex_groups.new(name=h)).add([i], q, "REPLACE")
            o.parent = arm; o.modifiers.new("Armature", "ARMATURE").object = arm
        me.validate(); return o

def paso(a, b, x): t = max(0, min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t)
def fijo(h): return lambda p, t: {h: 1.0}
def tronco(p, t=0):
    a, b = paso(.98, 1.12, p.z), paso(1.14, 1.27, p.z)
    return {"cadera": 1 - a, "torso": a * (1 - b), "pecho": a * b}
def pierna(l):
    def f(p, t=0):
        a = paso(.96, .82, p.z); r = paso(.55, .45, p.z)
        return {"cadera": 1 - a, "muslo_" + l: a * (1 - r), "pierna_" + l: a * r}
    return f
def brazo(l):
    def f(p, t=0):
        a = paso(.135, .20, abs(p.x) + max(0, 1.42 - p.z) * .15); r = paso(1.215, 1.125, p.z)
        return {"pecho": 1 - a, "brazo_" + l: a * (1 - r), "antebrazo_" + l: a * r}
    return f
def falda(p, t=0):
    """La tela sigue a las dos piernas, más a la del lado propio."""
    a = paso(.96, .60, p.z) * .72; d = .5 + .5 * max(-1, min(1, p.x / .12)); r = paso(.62, .30, p.z) * .45
    w = {"cadera": 1 - a}
    for l, q in (("L", d), ("R", 1 - d)): w["muslo_" + l] = a * q * (1 - r); w["pierna_" + l] = a * q * r
    return w

HUESOS = {"cadera": ((0, 0, .95), (0, 0, 1.05), None), "torso": ((0, 0, 1.05), (0, 0, 1.2), "cadera"), "pecho": ((0, 0, 1.2), (0, 0, 1.47), "torso"), "cabeza": ((0, 0, 1.52), (0, 0, 1.8), "pecho")}
for l, s in (("L", 1), ("R", -1)):
    HUESOS.update({"brazo_" + l: ((s * .175, 0, 1.40), (s * .245, 0, 1.17), "pecho"), "antebrazo_" + l: ((s * .245, 0, 1.17), (s * .30, 0, .95), "brazo_" + l),
        "mano_" + l: ((s * .30, 0, .95), (s * .32, 0, .85), "antebrazo_" + l), "muslo_" + l: ((s * .088, 0, .90), (s * .088, 0, .50), "cadera"),
        "pierna_" + l: ((s * .088, 0, .50), (s * .088, 0, .10), "muslo_" + l), "pie_" + l: ((s * .088, 0, .10), (s * .088, -.14, .03), "pierna_" + l)})

TRONCO = [(.845, .05, .05), (.875, .135, .10), (.95, .165, .118), (1.03, .143, .102), (1.12, .113, .086), (1.22, .132, .10), (1.32, .152, .112), (1.40, .150, .095), (1.445, .095, .072), (1.475, .052, .052), (1.55, .046, .048)]
def perfil(z, extra=0):
    for (a, ax, ay), (b, bx, by) in zip(TRONCO, TRONCO[1:]):
        if a <= z <= b: t = (z - a) / (b - a); return (0, 0, z, ax + (bx - ax) * t + extra, ay + (by - ay) * t + extra)
def talle(zs, extra): return [perfil(z, e) for z, e in zip(zs, extra if hasattr(extra, "__len__") else [extra] * len(zs))]
def manga(s, hasta, radios):
    """Anillos del hombro a la muñeca; hasta va de 0 a 1."""
    P = [Vector((.10, 0, 1.415)), Vector((.175, 0, 1.40)), Vector((.245, 0, 1.17)), Vector((.30, 0, .95))]; L = [0, .08, .31, .54]
    out = []
    for i, r in enumerate(radios):
        d = hasta * .54 * i / (len(radios) - 1); k = max(j for j in range(3) if L[j] <= d + 1e-9); q = P[k].lerp(P[k + 1], (d - L[k]) / (L[k + 1] - L[k]))
        out.append((s * q.x, 0, q.z, r, r))
    return out

def prendas(arm):
    T = mat("tela", (.88, .87, .90), .8); D = mat("detalle", (.95, .78, .38), .35, .6); lados = (("L", 1), ("R", -1))
    def botones(p, zs, e, x=0):
        for z in zs: r = perfil(max(z, .90), e); p.bola((x, -r[4] - .004, z), (.011, .006, .011), tronco if z > .9 else falda, D, 12, 8)
    p = Pieza("polera"); p.tubo(talle([.93, 1.0, 1.10, 1.22, 1.32, 1.40, 1.437], [.036, .034, .038, .024, .018, .014, .010]), tronco, T)
    for l, s in lados: p.tubo(manga(s, .40, [.052, .064, .064, .062, .066]), brazo(l), T)
    p.tubo([(0, 0, 1.432, .118, .088), (0, 0, 1.447, .108, .083)], tronco, D); p.crear(arm)
    p = Pieza("blusa"); p.tubo(talle([1.09, 1.15, 1.22, 1.32, 1.40, 1.448], [.016, .016, .02, .02, .016, .012]), tronco, T)
    p.tubo([(0, 0, 1.12, .130, .103), (0, 0, 1.04, .185, .145), (0, 0, .96, .222, .176)], tronco, T, lambda t, a: 1 + .055 * t * math.sin(a * 11)); p.tubo([(0, 0, 1.105, .134, .107), (0, 0, 1.135, .131, .104)], tronco, D)
    for l, s in lados: p.tubo(manga(s, .60, [.05, .088, .108, .104, .078, .044]), brazo(l), T, lambda t, a: 1 + .035 * math.sin(a * 9)); p.tubo(manga(s, .64, [.0] * 9 + [.047, .047])[-2:], brazo(l), D)
    p.tubo([(0, 0, 1.44, .082, .068), (0, 0, 1.468, .074, .070), (0, 0, 1.490, .088, .084)], tronco, T, lambda t, a: 1 + .07 * t * math.sin(a * 14)); p.crear(arm)
    p = Pieza("chaqueta"); p.tubo(talle([.95, 1.03, 1.12, 1.22, 1.32, 1.40, 1.44], [.028, .034, .036, .034, .032, .030, .020]), tronco, T)
    for l, s in lados:
        p.tubo(manga(s, .97, [.060, .076, .064, .056, .054, .052, .050]), brazo(l), T); p.tubo(manga(s, 1.0, [0] * 11 + [.054, .054])[-2:], brazo(l), D); p.bola((s * .185, 0, 1.425), (.052, .062, .024), brazo(l), T)
        p.tubo([(s * .012, -.142, 1.17, .010, .006), (s * .046, -.150, 1.29, .034, .007), (s * .070, -.120, 1.40, .030, .010), (s * .060, -.050, 1.455, .018, .016)], tronco, D, tapas=(True, True)); p.caja((s * .088, -.140, 1.03), (.034, .006, .007), tronco, D)
    p.tubo(talle([.95, .975], .034), tronco, D); botones(p, (1.13, 1.07, 1.01), .038); p.crear(arm)
    p = Pieza("abrigo"); p.tubo(talle([1.08, 1.14, 1.22, 1.32, 1.40, 1.445], [.036, .036, .038, .038, .034, .026]), tronco, T)
    p.tubo([(0, 0, 1.13, .152, .124), (0, 0, 1.02, .200, .160), (0, 0, .84, .245, .205), (0, 0, .64, .285, .245), (0, 0, .50, .305, .270)], falda, T, lambda t, a: 1 + .03 * t * math.sin(a * 8)); p.tubo([(0, 0, 1.10, .163, .134), (0, 0, 1.145, .158, .130)], tronco, D)
    for l, s in lados: p.tubo(manga(s, 1.0, [.064, .084, .074, .066, .064, .066, .070]), brazo(l), T); p.tubo(manga(s, 1.02 if False else 1.0, [0] * 7 + [.073, .074])[-2:], brazo(l), D)
    p.tubo([(0, 0, 1.435, .112, .092), (0, 0, 1.475, .098, .088), (0, .004, 1.52, .112, .104)], tronco, T); botones(p, (1.34, 1.25, 1.19), .042); p.crear(arm)
    cint = lambda p, m: p.tubo(talle([1.045, 1.085], [.012, .012]), tronco, m)
    def calzon(p): p.tubo(talle([.852, .88, .95, 1.03, 1.075], [.012, .013, .011, .010, .009]), tronco, T)
    p = Pieza("short"); calzon(p); cint(p, D)
    for l, s in lados: p.tubo([(s * .086, 0, .93, .080, .098), (s * .092, 0, .84, .094, .106), (s * .097, 0, .72, .102, .110)], pierna(l), T); p.tubo([(s * .097, 0, .735, .105, .113), (s * .097, 0, .712, .105, .113)], pierna(l), D)
    p.crear(arm)
    p = Pieza("pantalon"); calzon(p); cint(p, D)
    for l, s in lados: p.tubo([(s * .086, 0, .93, .080, .098), (s * .088, 0, .84, .090, .101), (s * .088, 0, .65, .076, .083), (s * .088, 0, .50, .066, .071), (s * .088, .004, .30, .061, .068), (s * .088, 0, .11, .054, .062)], pierna(l), T, sub=4)
    p.crear(arm)
    p = Pieza("campana"); calzon(p); cint(p, D)
    for l, s in lados: p.tubo([(s * .086, 0, .93, .080, .098), (s * .088, 0, .84, .090, .101), (s * .088, 0, .65, .074, .081), (s * .088, 0, .50, .063, .070), (s * .092, 0, .30, .086, .100), (s * .098, -.006, .055, .124, .150)], pierna(l), T, lambda t, a: 1 + .05 * paso(.55, 1, t) * math.sin(a * 6), sub=4)
    p.crear(arm)
    p = Pieza("falda"); cint(p, D); p.tubo([(0, 0, 1.065, .137, .106), (0, 0, .96, .186, .142), (0, 0, .75, .222, .190), (0, 0, .50, .262, .236), (0, 0, .24, .300, .280)], falda, T, lambda t, a: 1 + (.012 + .05 * t) * math.sin(a * 13), sub=4); p.crear(arm)
    h = fijo("cabeza")
    p = Pieza("sombrero"); I = lambda z, r, k=1.07: (0, .010, z, r, r * k)
    p.tubo([I(1.772, .235), I(1.768, .20), I(1.778, .143), I(1.80, .134), I(1.86, .128), I(1.905, .116), I(1.918, .07), I(1.908, .002)], h, T, lambda t, a: 1 + .05 * max(0, 1 - t * 4) * math.sin(a * 2), sub=4); p.tubo([I(1.79, .140), I(1.825, .136)], h, D); p.crear(arm)
    p = Pieza("boina"); p.bola((.020, .014, 1.825), (.168, .172, .062), h, T, 30, 16, lambda q: Vector((q.x, q.y, q.z - .25 * max(0, q.x)))); p.tubo([(0, .006, 1.768, .132, .140), (0, .006, 1.795, .135, .143)], h, D); p.bola((.02, .014, 1.89), (.012, .012, .016), h, D, 10, 8); p.crear(arm)
    p = Pieza("bufanda"); pc = fijo("pecho"); vuelta = [(.105 * math.cos(a), .100 * math.sin(a) - .004, 1.485 + .012 * math.sin(a * 2)) for a in [2 * math.pi * i / 16 for i in range(17)]]
    im = p._mat(T); b0 = len(p.v)
    for i, q in enumerate(vuelta):
        a = 2 * math.pi * i / 16; ra = Vector((math.cos(a), math.sin(a), 0))
        for j in range(15):
            g = 2 * math.pi * j / 14; p.v.append(Vector(q) + ra * .036 * math.cos(g) + Vector((0, 0, .044 * math.sin(g)))); p.uv.append((g * .05, a * .11)); p.w.append({"pecho": 1.0})
    for i in range(16):
        for j in range(14): q = b0 + i * 15 + j; p.f.append((q, q + 15, q + 16, q + 1)); p.m.append(im)
    p.tubo([(.050, -.120, 1.475, .042, .024), (.062, -.158, 1.38, .048, .015), (.066, -.166, 1.25, .052, .013), (.068, -.160, 1.09, .054, .012)], pc, T, tapas=(True, True))
    for k in range(6): p.tubo([(.025 + k * .017, -.160, 1.095, .006, .006), (.024 + k * .0175, -.160, 1.045, .005, .005)], pc, D, tapas=(True, True))
    p.crear(arm)
    p = Pieza("capa"); p.tubo([(0, .005, 1.462, .098, .086), (0, .010, 1.42, .205, .125), (0, .035, 1.25, .285, .175), (0, .07, .95, .335, .215), (0, .10, .62, .375, .245)], lambda q, t: {"pecho": 1 - .5 * t, "cadera": .5 * t}, T, lambda t, a: 1 + .055 * t * math.sin(a * 11), sub=4, arco=(-.42, math.pi + .42))
    p.tubo([(0, .005, 1.45, .115, .098), (0, .005, 1.478, .086, .080)], pc, D); p.bola((0, -.100, 1.455), (.019, .010, .019), pc, D); p.crear(arm)

def exportar(f): bpy.ops.export_scene.gltf(filepath=str(RAIZ / "assets/modelos" / f), export_format="GLB", export_apply=False, export_animations=False, export_yup=True)

def escenario():
    n = lambda p, t: {}; piso = mat("piso", (.20, .15, .26), .35); pas = mat("pasarela", (.62, .54, .68), .35); luz = mat("neon", (1, .55, .66), .4, 0, 4.0); cort = mat("cortina", (.52, .07, .19), .75); oro = mat("oro", (.92, .68, .28), .3, .8); pared = mat("pared", (.24, .13, .30), .8); bombi = mat("bombilla", (1, .85, .55), .3, 0, 6.0); madera = mat("madera", (.45, .27, .16), .5); busto = mat("busto", (.88, .80, .72), .7)
    p = Pieza("sala"); p.caja((0, -3, -.31), (6, 7, .05), n, piso); p.caja((0, 2.6, 2.2), (6, .1, 2.6), n, pared)
    p.caja((0, -2.6, -.138), (.95, 4.2, .13), n, pas); p.bola((0, .4, -.128), (1.75, 1.75, .128), n, pas, 48, 2, lambda q: Vector((q.x, q.y, 0 if q.z > -.13 else -.256)))
    for s in (1, -1): p.caja((s * .965, -2.95, -.05), (.018, 3.85, .02), n, luz)
    p.caja((0, -6.82, -.05), (.98, .018, .02), n, luz); p.crear()
    c = Pieza("cortinas")
    for s in (1, -1): c.tubo([(s * 1.95, 2.1, -.25, .95, .16), (s * 2.0, 2.1, .8, .80, .14), (s * 1.85, 2.1, 2.0, .95, .15), (s * 1.5, 2.1, 3.3, 1.35, .18)], n, cort, lambda t, a: 1 + .10 * math.sin(a * 17)); c.tubo([(s * 2.0, 2.1, .77, .82, .17), (s * 2.0, 2.1, .84, .82, .17)], n, oro)
    c.tubo([(0, 2.0, 2.72, 2.9, .22), (0, 2.0, 3.35, 2.95, .20)], n, cort, lambda t, a: 1 + .035 * math.sin(a * 24)); c.crear()
    m = Pieza("marco")  # arco de bombillas
    for i in range(25):
        a = math.pi * i / 24; m.bola((1.28 * math.cos(a), 1.93, 1.25 + 1.28 * math.sin(a)), .045, n, bombi, 10, 8)
    m.tubo([(1.28 * math.cos(math.pi * i / 24), 1.99, 1.25 + 1.28 * math.sin(math.pi * i / 24), .05, .05) for i in range(25)], n, oro, sub=1)
    for s in (1, -1):
        m.caja((s * 1.28, 1.99, .5), (.05, .05, .75), n, oro)
        for z in range(5): m.bola((s * 1.28, 1.92, .05 + z * .26), .045, n, bombi, 10, 8)
    m.crear()
    b = Pieza("publico")  # bustos de costura
    for s in (1, -1):
        for i in range(6):
            x, y = s * (1.65 + .28 * (i % 2)), .1 - i * 1.05; z = -.26
            b.tubo([(x, y, z, .15, .15), (x, y, z + .03, .15, .15), (x, y, z + .05, .02, .02), (x, y, z + .55, .02, .02)], n, madera, tapas=(True, False), sub=1)
            b.tubo([(x, y, z + .53, .13, .10), (x, y, z + .66, .10, .08), (x, y, z + .84, .145, .11), (x, y, z + .95, .11, .08), (x, y, z + 1.0, .045, .045), (x, y, z + 1.05, .045, .045)], n, busto if i % 3 else cort, tapas=(True, True)); b.bola((x, y, z + 1.07), .036, n, oro, 12, 8)
    b.crear()
    r = Pieza("rollos")
    for i, col in enumerate([(.85, .3, .35), (.25, .45, .75), (.95, .75, .35), (.35, .65, .5), (.75, .5, .8)]):
        r.tubo([(-3.0 + i * .24, 2.2, -.26, .10, .10), (-3.0 + i * .24, 2.25, 1.0 + .1 * (i % 2), .10, .10)], n, mat("rollo%d" % i, col, .8), tapas=(True, True)); r.tubo([(3.0 - i * .24, 2.2, -.26, .10, .10), (3.0 - i * .24, 2.25, 1.1 - .1 * (i % 2), .10, .10)], n, mat("rollo%d" % ((i + 2) % 5), col, .8), tapas=(True, True))
    r.crear(); exportar("escenario.glb")

def iconos():
    """Retrato de cada prenda con Cycles, en tela blanca y fondo transparente. Godot le pone el color."""
    e = bpy.context.scene; e.render.engine = "CYCLES"; e.cycles.samples = 24; e.cycles.use_denoising = False; e.render.film_transparent = True; e.render.resolution_x = e.render.resolution_y = 256
    e.view_settings.view_transform = "Standard"; w = bpy.data.worlds.new("w"); w.use_nodes = True; e.world = w; next(q for q in w.node_tree.nodes if q.type == "BACKGROUND").inputs[0].default_value = (.55, .5, .65, 1)
    l = bpy.data.lights.new("l", "AREA"); l.energy = 48; l.size = 1.5; lo = bpy.data.objects.new("l", l); e.collection.objects.link(lo); lo.location = (-1.4, -2, 3); lo.rotation_euler = (math.radians(45), 0, math.radians(-35))
    c = bpy.data.cameras.new("c"); c.type = "ORTHO"; co = bpy.data.objects.new("c", c); e.collection.objects.link(co); e.camera = co
    ropa = "polera blusa chaqueta abrigo short pantalon campana falda sombrero boina bufanda capa top blazer minifalda vestido gala sirena alfombra baile coctel corse tubo tapado".split()
    if "faltan" in MODOS: ropa = [r for r in ropa if not (RAIZ / f"assets/iconos/{r}.png").exists()]
    mallas = [o for o in bpy.data.objects if o.type == "MESH"]
    for r in ropa:
        for o in mallas: o.hide_render = o.name != r
        P = [v.co for v in bpy.data.objects[r].data.vertices]; lo3 = [min(q[i] for q in P) for i in range(3)]; hi = [max(q[i] for q in P) for i in range(3)]
        m = Vector([(a + b) / 2 for a, b in zip(lo3, hi)]); d = Vector((-.45, -1, .30)).normalized(); co.location = m + d * 4; co.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler(); c.ortho_scale = max(hi[0] - lo3[0], hi[2] - lo3[2]) * 1.16 + .03
        e.render.filepath = str(RAIZ / "assets/iconos" / (r + ".png")); bpy.ops.render.render(write_still=True)

limpiar()
if "escenario" in MODOS: escenario()
if "iconos" in MODOS: limpiar(); bpy.ops.import_scene.gltf(filepath=str(RAIZ / "assets/modelos/mujer.glb")); iconos()
print("MODELOS LISTOS")
