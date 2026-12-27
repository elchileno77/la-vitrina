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
f = "extends RefCounted\n## 50 rostros inventados: cada receta mezcla rasgos sobre la cara base. Lo escribe tools/caras.py; no editar a mano.\n\nconst RASGOS: Array[String] = [%s]\n## Tono de piel sugerido para cada una (al azar lo usa casi siempre).\nconst PIEL: Array[int] = %s\nconst RECETAS: Array[Array] = [\n%s\n]\n" % (", ".join(f'"{n}"' for n in RASGOS), piel, "\n".join("\t[" + ", ".join(f"{v:.2f}" for v in C[i]) + "]," for i in eleg))
(R / "src/nucleo/caras.gd").write_text(f)
