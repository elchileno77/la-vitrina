"""Paso 3a: máscaras en la UV del cuerpo: maquillaje, uñas, cuero cabelludo y zonas de piel que sí se usan.
Uso: blender -b --factory-startup -P tools/blender/mascaras.py -- <mujer|hombre> <carpeta de ajuste>"""
import sys, pickle, pathlib
import numpy as np
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent / "humano")); sys.dont_write_bytecode = True
from people_common import rasterize, corner_values, smoothstep, dilate
from people_base import Base
from people_wear import dist_to, face_mean, ARM
from people_rig import INDEX
G, AJ = sys.argv[sys.argv.index("--") + 1:]; AJ = pathlib.Path(AJ); T = 1024
P = pickle.load(open(AJ / (G + ".pkl"), "rb"))["piezas"]; B = Base(str(AJ / (G + ".blend")), 0.); b = B.body; n = len(b.co); g = lambda k: B.groups[k][:n] if k in B.groups else np.zeros(n)
print("GRUPOS", [k for k in B.groups if any(s in k.lower() for s in ("nail", "lip", "scalp", "eye", "ear"))])
v = np.concatenate([b.co, np.stack([g("lips"), np.maximum(g("fingernails"), g("toenails")), g("scalp")], 1)], 1); im, ok = rasterize(*corner_values(b, v), T)
co, lab, una, cas = im[..., :3], im[..., 3], im[..., 4], im[..., 5]; e = B.eyes[0] * [1 if B.eyes[0][0] > 0 else -1, 1, 1]; x, y, z = np.abs(co[..., 0]), co[..., 1], co[..., 2]
cara = ok & (y < e[1] + .035) & (np.abs(z - e[2]) < .12); L = P["pestana0"]["co"][0]; L = L[L[:, 0] > 0]
# La raíz de las pestañas marca el borde del párpado: son los puntos más cercanos a la piel.
ds = dist_to(L, b.co[(np.abs(b.co[:, 2] - e[2]) < .03) & (b.co[:, 0] > 0)]); R = L[ds < np.quantile(ds, .45)]; d = np.full((T, T), 9.); q = np.stack([x, y, z], -1)[cara]; d[cara] = dist_to(q, R)
arr = smoothstep(e[2] - .002, e[2] + .003, z); sombra = cara * arr * (1 - smoothstep(.004, .017, d)) * (1 - smoothstep(.024, .034, np.abs(x - e[0] - .004))); linea = cara * (1 - smoothstep(.0010, .0028, d)) * (.35 + .65 * arr)
r = np.sqrt(((x - e[0] - .021) / .024) ** 2 + ((z - e[2] + .034 - (x - e[0] - .021) * .55) / .016) ** 2); rubor = cara * np.exp(-r * r) * (d > .004)
f = face_mean(b, b.co); br = face_mean(b, b.w[:, ARM].sum(1)[:, None])[:, 0]; cue, cad = B.J[INDEX["Neck"]][2], B.J[INDEX["LeftUpLeg"]][2]
usa = (br > .45) | (f[:, 2] > cue - .17) | (f[:, 2] < cad - .08); s = b.keep(usa); _, piel = rasterize(*corner_values(s, np.ones((len(s.co), 1))), T)
M = np.stack([lab, sombra, rubor, una, linea, cas], -1); print("COBERTURA", [round(float((M[..., i] > .5).mean() * 100), 3) for i in range(6)])
np.savez_compressed(AJ / f"{G}_mascaras.npz", m=dilate(M, ok, 4) * (dilate(ok[..., None] * 1., ok, 4) > .5), piel=piel); print("MASCARAS LISTAS")
