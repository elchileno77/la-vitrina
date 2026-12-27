"""Microrrelieve de piel, propio y repetible: assets/personas/poros.png. Uso: python3 tools/poros.py
R y G: inclinación (0,5 = plano). B: hondura (1 = arriba). A: cuánto brilla. Una vuelta mide unos 4 cm."""
import pathlib
import numpy as np
from PIL import Image
N = 512; az = np.random.default_rng(11)
def celdas(n, sx=1.):
    """Distancia a la primera y segunda semilla más cercana, en una grilla con azar que se repite en los bordes."""
    p = az.random((n, n, 2)); v = az.random((n, n)); y, x = np.mgrid[0:N, 0:N] / N * n; iy, ix = y.astype(int), x.astype(int); d = []; q = []
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            s = p[(iy + a) % n, (ix + b) % n]; d.append(np.hypot(y - (iy + a + s[..., 0]), (x - (ix + b + s[..., 1])) * sx)); q.append(v[(iy + a) % n, (ix + b) % n])
    d = np.array(d); o = d.argsort(0); return np.take_along_axis(d, o[:1], 0)[0], np.take_along_axis(d, o[1:2], 0)[0], np.take_along_axis(np.array(q), o[:1], 0)[0]
def nube(n):
    g = az.random((n, n)); y, x = np.mgrid[0:N, 0:N] / N * n; iy, ix = y.astype(int), x.astype(int); f = lambda t: t * t * (3 - 2 * t); u, w = f(y - iy), f(x - ix)
    return (g[iy, ix] * (1 - w) + g[iy, (ix + 1) % n] * w) * (1 - u) + (g[(iy + 1) % n, ix] * (1 - w) + g[(iy + 1) % n, (ix + 1) % n] * w) * u
a1, a2, _ = celdas(46, 1.25); surco = np.clip((a2 - a1) / .22, 0, 1)            # placas de piel separadas por surcos finos
b1, b2, _ = celdas(84); fino = np.clip((b2 - b1) / .30, 0, 1)
c1, _, cv = celdas(30); poro = 1 - np.exp(-(c1 / (.10 + .10 * cv)) ** 2) * (.35 + .65 * cv)      # poros sueltos, unos más abiertos
h = .10 * surco + .04 * fino + .80 * poro + .30 * nube(12) + .20 * nube(40) + .10 * nube(90)      # con surcos marcados parecía vello
gx = np.roll(h, -1, 1) - np.roll(h, 1, 1); gy = np.roll(h, -1, 0) - np.roll(h, 1, 0)
hondo = np.clip(.10 * surco + .90 * poro, 0, 1); brillo = np.clip(.30 + .45 * nube(16) + .25 * nube(48), 0, 1) * (.35 + .65 * hondo)
f = lambda v: (np.clip(v, 0, 1) * 255 + .5).astype(np.uint8)
Image.fromarray(np.stack([f(.5 - gx * .9), f(.5 - gy * .9), f(hondo), f(brillo)], -1)).save(pathlib.Path(__file__).resolve().parents[1] / "assets/personas/poros.png")
