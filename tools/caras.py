"""Escribe src/nucleo/caras.gd: 50 rostros inventados, mezclando los rasgos de tools/blender/ajustar.py.
Elige las recetas más distintas entre sí. Uso: python3 tools/caras.py"""
import pathlib, re
import numpy as np
R = pathlib.Path(__file__).resolve().parents[1]; N = 50; az = np.random.default_rng(50)
RASGOS = re.findall(r'\("(\w+)", (?:dict|None)', (R / "tools/blender/ajustar.py").read_text()); I = {n: i for i, n in enumerate(RASGOS)}
# Cuánto se nota cada rasgo (mm que mueve) y entre qué valores se ve bien.
PESO = dict(africana=9.5, asiatica=12, europea=4.7, ojos_grandes=4, ojos_rasgados=5, ojos_abiertos=5, ojos_separados=3, nariz_fina=4, nariz_corta=4.6, nariz_griega=4, boca_ancha=4, labio_alto=4, labio_bajo=4, pomulos=3, mejillas=5, menton_fino=5, mandibula=7, menton_largo=7, ceja_alta=4, ceja_arqueada=5)
RANGO = dict(ojos_grandes=(-.3, .7), ojos_rasgados=(-.3, 1.1), ojos_abiertos=(0, .8), ojos_separados=(-.5, .6), nariz_fina=(-.4, .7), nariz_corta=(-.2, .8), nariz_griega=(-.3, .3), boca_ancha=(-.4, .7), labio_alto=(-.4, .4), labio_bajo=(-.4, .5), pomulos=(-.3, .7), mejillas=(-.2, .5), menton_fino=(0, 1.), mandibula=(-.6, .1), menton_largo=(-.5, .1), ceja_alta=(0, .9), ceja_arqueada=(-.3, .3))
def receta():
    w = np.zeros(len(RASGOS)); a, b = az.choice(4, 2, replace=False); k = az.uniform(.45, .85); origen = np.zeros(4); origen[a] += k; origen[b] += (1 - k)
    for i, n in enumerate(("africana", "asiatica", "europea")): w[I[n]] = origen[i]      # el cuarto origen es la mezcla de la cara base
    for n in az.permutation(list(RANGO))[:8]: w[I[n]] = az.uniform(*RANGO[n])
    if w[I["mandibula"]] > .3: w[I["menton_fino"]] = min(w[I["menton_fino"]], .3)
    return w
P = np.array([PESO[n] for n in RASGOS]); C = np.array([receta() for _ in range(6000)]); X = C * P; eleg = [int(np.argmin(np.abs(X).sum(1)))]; d = np.linalg.norm(X - X[eleg[0]], axis=1)
while len(eleg) < N: i = int(np.argmax(np.where(np.abs(X).sum(1) < 55, d, 0))); eleg.append(i); d = np.minimum(d, np.linalg.norm(X - X[i], axis=1))
E = X[eleg]; D = np.linalg.norm(E[:, None] - E[None], axis=2) + np.eye(N) * 99; print("RECETAS", N, "distancia mínima", round(D.min(), 1))
piel = [3 if w[0] > .42 else 1 if w[0] > .15 else 2 if w[1] > .4 else 0 if w[2] > .4 else 1 for w in C[eleg]]
# Las de piel oscura salían parecidas: estas once se diseñaron a mano, con su propio tono. Las demás no cambian.
# Contorno siempre fino; lo que cambia fuerte son ojos, nariz, labios y cejas.
A_MANO = {  # número en la lámina: (tono sobre la piel 3, rasgos)
    4: ((.60, .55, .55), dict(africana=1, ojos_rasgados=1.2, nariz_fina=1., labio_alto=.5, labio_bajo=.7, pomulos=1.2, mejillas=-.5, menton_fino=.8, menton_largo=.15, ceja_alta=.9)),
    7: ((1.12, 1.06, .98), dict(africana=.7, europea=.2, ojos_grandes=1.4, ojos_abiertos=.8, nariz_fina=.5, nariz_corta=1.1, boca_ancha=-.7, labio_alto=.7, labio_bajo=.6, mejillas=.35, menton_fino=.7, menton_largo=-.6, ceja_alta=.8)),
    11: ((1.28, 1.24, 1.14), dict(africana=.65, europea=.2, ojos_separados=.5, ojos_grandes=.4, boca_ancha=1.2, labio_bajo=.8, pomulos=.6, menton_fino=.5, ceja_alta=.6)),
    14: ((1.02, .98, .92), dict(africana=.5, europea=.5, ojos_grandes=.9, ojos_abiertos=.4, nariz_fina=1.3, nariz_griega=.8, boca_ancha=-.2, mejillas=-.4, menton_fino=1., mandibula=-.4, ceja_alta=.7)),
    18: ((.74, .69, .66), dict(africana=.8, asiatica=.2, ojos_rasgados=2., ojos_grandes=.6, nariz_corta=.4, nariz_fina=.5, labio_alto=.6, labio_bajo=.3, pomulos=1.4, mejillas=-.3, menton_fino=.9, ceja_alta=.8, ceja_arqueada=1.)),
    22: ((1.18, 1.12, .96), dict(africana=.7, ojos_abiertos=.9, ojos_grandes=.5, ojos_separados=.7, nariz_corta=.8, mejillas=.6, menton_fino=.3, menton_largo=-.5, labio_bajo=.4, ceja_alta=.9, ceja_arqueada=-.3)),
    30: ((1.34, 1.32, 1.22), dict(africana=.45, asiatica=.55, ojos_rasgados=1.5, ojos_abiertos=-.2, nariz_fina=.3, nariz_corta=.5, labio_alto=-.2, menton_fino=.7, mandibula=-.4, ceja_alta=.6)),
    33: ((.54, .51, .53), dict(africana=1., ojos_separados=1.2, ojos_grandes=.3, labio_alto=1., labio_bajo=1., nariz_fina=-.3, nariz_corta=.5, pomulos=1., mejillas=-.5, menton_fino=.6, ceja_alta=1.)),
    46: ((.96, .88, .86), dict(africana=.65, europea=.35, ojos_separados=-.7, nariz_fina=1., boca_ancha=.5, labio_bajo=.3, menton_fino=.6, menton_largo=.1, ceja_alta=.6, ceja_arqueada=-.4)),
    48: ((.84, .77, .70), dict(africana=.85, ojos_rasgados=-1., ojos_grandes=1.1, ojos_abiertos=.3, nariz_corta=-.4, nariz_fina=.6, labio_alto=-.4, labio_bajo=1., mejillas=.1, menton_fino=.8, menton_largo=-.3, ceja_alta=1.)),
    49: ((1.18, 1.04, .92), dict(africana=.6, asiatica=.2, ojos_rasgados=.7, boca_ancha=1., labio_alto=-.3, labio_bajo=.4, pomulos=1.4, mejillas=.3, nariz_corta=1., nariz_fina=.7, menton_fino=.6, menton_largo=-.4, ceja_alta=.8, ceja_arqueada=.5)),
}
tono = {}; W = C[eleg].copy()
for n, (t, r) in A_MANO.items(): W[n - 1] = [r.get(k, 0) for k in RASGOS]; tono[n - 1] = t; assert piel[n - 1] == 3
C[eleg] = W; osc = [i for i in range(N) if piel[i] == 3]; Q = W[osc] * P; D = np.linalg.norm(Q[:, None] - Q[None], axis=2) + np.eye(len(Q)) * 99
print("A MANO", len(A_MANO), "distancia mínima entre oscuras", round(D.min(), 1))
f = "extends RefCounted\n## 50 rostros inventados: cada receta mezcla rasgos sobre la cara base. Lo escribe tools/caras.py; no editar a mano.\n\nconst RASGOS: Array[String] = [%s]\n## Tono de piel sugerido para cada una (al azar lo usa casi siempre).\nconst PIEL: Array[int] = %s\n## Tono propio de algunas, solo con la piel más oscura.\nconst TONO := {%s}\nconst RECETAS: Array[Array] = [\n%s\n]\n" % (", ".join(f'"{n}"' for n in RASGOS), piel, ", ".join(f"{i}: Color({r}, {g}, {b})" for i, (r, g, b) in sorted(tono.items())), "\n".join("\t[" + ", ".join(f"{v:.2f}" for v in C[i]) + "]," for i in eleg))
(R / "src/nucleo/caras.gd").write_text(f)
