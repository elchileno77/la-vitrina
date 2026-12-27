"""Joyas y adornos propios: aros largos y de perla, gargantilla, collar de perlas, tiara, pulsera y cartera. Lo usa vestir.py."""
import numpy as np
from people_common import unit
V = None


def esfera(c, r, w, alto=1., lados=10):
    q = np.linspace(.12, np.pi - .12, 7); g = np.linspace(0, 2 * np.pi, lados, endpoint=False)
    return V.tubo([np.stack([np.cos(g) * np.sin(a) * r, np.sin(g) * np.sin(a) * r, 0 * g + np.cos(a) * r * alto], 1) + c for a in q[::-1]], w, lados)
def alambre(cam, r, w, lados=8):
    cam = np.asarray(cam); t = unit(np.gradient(cam, axis=0)); a = unit(np.cross(t, [.31, .2, .93])); b = np.cross(t, a); g = np.linspace(0, 2 * np.pi, lados, endpoint=False)
    return V.tubo(cam[:, None] + r * (np.cos(g)[None, :, None] * a[:, None] + np.sin(g)[None, :, None] * b[:, None]), w, lados)
def anillo(centro, eje, sube, sep, n, lejos=.35):
    """Puntos sobre la piel alrededor de un cuello o una muñeca."""
    eje = unit(np.asarray(eje, float)); a = unit(np.cross(eje, [0, 1, .001])); b = np.cross(eje, a); out = []
    for h in np.linspace(0, 2 * np.pi, n, endpoint=False):
        d = np.cos(h) * a + np.sin(h) * b; o = centro + eje * sube(d); hit = V.SUP.ray(o + d * lejos, -d, lejos); out.append((hit[0] if hit else o + d * .03) + d * sep)
    return np.array(out)


def adornos(ctx):
    global V; V = ctx
    if not V.quiero("adornos"): return
    con, unir, SAL, at = V.con, V.unir, V.SAL, V.at; cab, pecho = V.peso("Head"), V.SUP.weights
    ore = V.cuerpo.co[V.B.groups["ears"][:V.NB] > .5]; b = ore[ore[:, 0] > 0]; p = b[np.argsort(b[:, 2])[:10]].mean(0) + [.004, -.002, .001]; L, Q = [], []
    for s in (1, -1):
        o = p * [s, 1, 1]; L += [con(esfera(o, .0036, cab), "brillante"), con(alambre([o - [0, 0, z] for z in np.linspace(.002, .034, 6)], .0007, cab), "oro"), con(esfera(o - [0, 0, .044], .0058, cab, 1.9, 6), "brillante"), con(esfera(o - [0, 0, .020], .0026, cab), "brillante")]; Q += [con(esfera(o - [0, 0, .004], .0062, cab, 1, 14), "perla")]
    SAL["aros2"] = unir(L); SAL["aros3"] = unir(Q)
    cue = at("Neck")[2]; n = np.array([0, at("Neck")[1], cue])
    A = anillo(n + [0, 0, .030], (0, -.25, 1), lambda d: 0, .0022, 52); SAL["collar2"] = unir([con(alambre(np.r_[A, A[:1]], .0013, pecho), "oro")] + [con(esfera(q, .0030 + .0022 * max(0, -np.sign(q[1] - n[1])) * np.exp(-(q[0] / .02) ** 2), pecho, 1.2, 6), "brillante") for q in A])
    A = anillo(n - [0, 0, .012], (0, 0, 1), lambda d: -.020 * max(0, -d[1]) + .026 * max(0, d[1]), .0050, 60); SAL["collar3"] = unir([con(esfera(q, .0052, pecho, 1, 10), "perla") for q in A])
    c = V.cen_cabeza(); arco = np.radians(np.linspace(-62, 62, 33)); D = unit(np.stack([np.sin(arco), -.50 * np.cos(arco), .86 * np.cos(arco)], 1)); base = np.array([(V.SUP.ray(c + d * .4, -d, .4) or (c + d * .11, 0))[0] + d * .016 for d in D]); T = [con(alambre(base, .0022, cab), "oro")]
    for i in range(1, 32):
        k = np.cos(arco[i] * 1.35); h = .008 + (.034 * k ** 2 if i % 4 == 0 else .014 * k); q = base[i] + (D[i] * .35 + np.array([0, 0, .94])) * h; T += [con(esfera(q, .0036 if i % 4 == 0 else .0024, cab, 1.5, 6), "brillante")] + ([con(alambre([base[i], (base[i] + q) / 2, q], .0010, cab, 6), "oro")])
        if i % 4 == 0 and i < 29: r = base[i + 4]; m = (base[i] + r) / 2 + np.array([0, 0, .015]); T.append(con(alambre([q, (q + m) / 2 - [0, 0, .003], m, m * .5 + r * .5, r], .0010, cab, 6), "oro"))
    SAL["tiara"] = unir(T)
    h, e = at("LeftHand"), at("LeftForeArm"); eje = unit(h - e); A = anillo(h - eje * .022, eje, lambda d: 0, .0030, 34, .10); SAL["pulsera"] = unir([con(alambre(np.r_[A, A[:1]], .0012, pecho), "oro")] + [con(esfera(q, .0032, pecho, 1, 6), "brillante") for q in A])
    A = anillo(h - eje * .022, eje, lambda d: 0, .0044, 24, .10); SAL["pulsera2"] = unir([con(esfera(q, .0043, pecho, 1, 10), "perla") for q in A])
    B_ = [anillo(h - eje * z, eje, lambda d: 0, e, 40, .10) for z, e in ((.052, .0015), (.051, .0045), (.042, .0052), (.033, .0045), (.032, .0015))]; SAL["pulsera3"] = unir([con(V.tubo(B_, pecho, 40), "oro")])
    # Cadena larga con dije: cae recta por delante del pecho.
    L4 = []
    for a in np.linspace(-np.pi, np.pi, 90):
        d = np.array([np.sin(a), -np.cos(a), 0]); k = max(0, np.cos(a)); z = cue - .020 - .175 * k ** 2.2 + .030 * max(0, -np.cos(a)); x = np.sin(a) * (.35 if k <= 0 else 1); hit = V.SUP.ray(np.array([.075 * np.sin(a), -1. if k > .15 else n[1] + d[1] * .3, z]) if k > .15 else np.array([0, n[1], z]) + d * .35, np.array([0, 1., 0]) if k > .15 else -d, 2); q = hit[0] + (np.array([0, -.006, 0]) if k > .15 else d * .004) if hit else n; L4.append(q)
    L4 = np.array(L4)
    for _ in range(6): L4[1:-1] = (L4[:-2] + 2 * L4[1:-1] + L4[2:]) / 4
    m4 = L4[len(L4) // 2]; SAL["collar4"] = unir([con(alambre(L4, .0013, pecho), "oro"), con(esfera(m4 - [0, .003, .016], .0085, pecho, 1.5, 6), "brillante")])
    # Cartera de mano: cuelga de la muñeca con una cadena fina.
    med = at("LeftHandMiddle1"); e2 = unit(med - h); an = unit(np.cross(e2, unit(np.cross(e2, [0, 1, 0])))); an = an * np.sign(an[1] or 1); gr = np.cross(e2, an); mano = V.peso("LeftHand"); cen = h + e2 * .215 + gr * .0; an_, F = np.linspace(0, 2 * np.pi, 48, endpoint=False), []
    sup = lambda a, n_: np.sign(a) * np.abs(a) ** (2 / n_)
    for t in (-1, -.97, -.86, -.4, 0, .4, .86, .97, 1):
        k = (1 - abs(t) ** 6 * .35); F.append(cen + e2 * t * .047 + (sup(np.cos(an_), 7) * .088 * k)[:, None] * an + (sup(np.sin(an_), 3) * .018 * (1 - abs(t) ** 4 * .6))[:, None] * gr)
    F = [F[0] * .02 + (cen - e2 * .046) * .98] + F + [F[-1] * .02 + (cen + e2 * .046) * .98]; asa = [cen - e2 * .046 + an * .07 * np.cos(a) * -1 + e2 * -.150 * np.sin(a) for a in np.linspace(0, np.pi, 30)]
    SAL["cartera"] = unir([con(V.acabado(V.tubo(F, mano, 48)), "cartera"), con(esfera(cen - e2 * .044 + gr * .010, .0075, mano, .8), "oro"), con(esfera(cen - e2 * .044 - gr * .010, .0075, mano, .8), "oro"), con(alambre(asa, .0013, mano), "oro")]); V.log("adornos")
