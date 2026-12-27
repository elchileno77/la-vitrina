"""Texturas de tela que se repiten sin costura: color (<tela>.png) y relieve (<tela>_n.png).
Uso: blender -b --factory-startup -P tools/blender/telas.py"""
import bpy, pathlib, numpy as np
SAL = pathlib.Path(__file__).resolve().parents[2] / "assets/telas"; N = 512
Y, X = np.mgrid[0:N, 0:N] / N; T = 2 * np.pi; rng = np.random.default_rng(5)
def ruido(k):  # ruido periódico: suma de ondas enteras
    s = 0
    for _ in range(30): a, b = rng.integers(-k, k + 1, 2); s = s + np.sin(T * (a * X + b * Y) + rng.uniform(0, T))
    return s / 8
def mezcla(a, b, t): t = np.clip(t, 0, 1)[..., None]; return np.array(a) * (1 - t) + np.array(b) * t
def guardar(nombre, rgb, alto, fuerza):
    dx = (np.roll(alto, -1, 1) - np.roll(alto, 1, 1)) * fuerza; dy = (np.roll(alto, -1, 0) - np.roll(alto, 1, 0)) * fuerza
    n = np.stack([-dx, -dy, np.ones_like(dx)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    for suf, im in (("", rgb), ("_n", n * .5 + .5)):
        q = np.ones((N, N, 4), np.float32); q[..., :3] = np.clip(im, 0, 1); i = bpy.data.images.new(nombre + suf, N, N, alpha=False)
        i.colorspace_settings.name = "Non-Color"; i.pixels.foreach_set(q.ravel()); i.filepath_raw = str(SAL / (nombre + suf + ".png")); i.file_format = "PNG"; i.save()
trama = np.sin(T * 64 * X) * .5 + np.sin(T * 64 * Y) * .5
guardar("algodon", mezcla((.98, .95, .88), (.93, .38, .36), (np.sin(T * 8 * Y) > .35) * .95) + trama[..., None] * .02, trama, .5)
flor = np.zeros((N, N))
for cx, cy, r, g in [(.25, .25, .15, 0), (.75, .75, .15, .5), (.75, .22, .08, .9), (.25, .74, .08, .2)]:
    dx, dy = (X - cx + .5) % 1 - .5, (Y - cy + .5) % 1 - .5; d = np.hypot(dx, dy); a = np.arctan2(dy, dx); flor = np.maximum(flor, np.clip((r * (.62 + .38 * np.cos(5 * a + g * T)) - d) * 60, 0, 1) * (1 - .7 * (d < r * .2)))
guardar("seda", mezcla((.42, .16, .50), (.86, .62, .86), flor * .85) + ruido(3)[..., None] * .02, flor * .5 + ruido(4) * .3, 1.0)
diag = np.sin(T * (56 * X + 56 * Y)); guardar("mezclilla", mezcla((.13, .23, .43), (.36, .52, .74), .5 + .35 * diag + ruido(40) * .10), diag, .7)
fila = np.abs(((X * 12) % 1) - .5) * 2; v = np.abs(np.sin(T / 2 * (Y * 16 + fila * .55))); punto = v * (1 - fila ** 6)
greca = (np.floor(Y * 16) % 8 < 2) | ((np.floor(Y * 16) % 8 == 4) & (np.floor(X * 12) % 2 == 0))
guardar("lana", mezcla((.10, .36, .34), (.97, .86, .62), greca * 1.0) * (.62 + .42 * punto)[..., None], punto, 2.6)
u = np.zeros((N, N))
for a, b in [(0, 0), (.5, .5)]:
    d = np.hypot((X * 4 + a) % 1 - .5, (Y * 4 + b) % 1 - .5); u = np.maximum(u, np.clip((.19 - d) * 50, 0, 1))
guardar("lunares", mezcla((.96, .72, .20), (.99, .97, .92), u) + trama[..., None] * .015, trama, .4)
fy = np.floor(Y * 20); fx = X * 20 + .5 * (fy % 2); d = np.hypot(fx % 1 - .5, (Y * 20) % 1 - .5); br = rng.uniform(.55, 1.15, (20, 20))[fy.astype(int) % 20, np.floor(fx).astype(int) % 20]
cx = rng.uniform(-1, 1, (20, 20))[fy.astype(int) % 20, np.floor(fx).astype(int) % 20]
guardar("lentejuelas", mezcla((.42, .03, .20), (1, .22, .50), np.clip((.49 - d) * 14, 0, 1)) * br[..., None], np.clip(.5 - d, 0, .3) * 3 + cx * (fx % 1) * .6, 3.0)
pq = (np.floor(X * 4) + 2 * np.floor(Y * 4) + (np.floor(Y * 4) % 2)).astype(int) % 5; col = np.array([(.72, .66, .60), (.60, .62, .66), (.78, .73, .64), (.66, .58, .58), (.62, .67, .60)])[pq]
bx, by = np.abs((X * 4) % 1 - .5), np.abs((Y * 4) % 1 - .5); cost = ((np.maximum(bx, by) > .43) & (np.maximum(bx, by) < .455) & (np.sin(T * 40 * (X + Y)) > 0))
guardar("retazo", col * (1 - .5 * cost[..., None]) + trama[..., None] * .02, (np.maximum(bx, by) > .48) * -1.0, 1.2)
# Telas de gala.
onda = ruido(2); guardar("saten", mezcla((.46, .015, .06), (.56, .03, .09), .5 + onda * .3), onda * .10, .5)
pelillo = ruido(60); guardar("terciopelo", mezcla((.02, .20, .16), (.05, .34, .27), .42 + ruido(5) * .07 + pelillo * .16), pelillo, .25)
red = np.minimum(np.abs(np.sin(T * 20 * (X + Y) / 1)), np.abs(np.sin(T * 20 * (X - Y) / 1))); hilo = np.clip((.30 - red) * 6, 0, 1); motivo = np.zeros((N, N))
for cx, cy, r_, g_, p_ in [(.25, .25, .19, 0, 6), (.75, .75, .19, .5, 6), (.75, .25, .11, .3, 5), (.25, .75, .11, .8, 5), (.5, .5, .07, 0, 4), (0, 0, .07, .2, 4)]:
    dx, dy = (X - cx + .5) % 1 - .5, (Y - cy + .5) % 1 - .5; d = np.hypot(dx, dy); a = np.arctan2(dy, dx); k = r_ * (.66 + .34 * np.cos(p_ * a + g_ * T)); motivo = np.maximum(motivo, np.clip((k - d) * 70, 0, 1) * (1 - .55 * (np.abs(d - k * .55) < .008)) * (1 - .6 * (d < r_ * .14)))
en = np.maximum(hilo * .55, motivo); guardar("encaje", mezcla((.20, .16, .19), (.97, .93, .86), en), en, 2.2)
print("TELAS LISTAS")
