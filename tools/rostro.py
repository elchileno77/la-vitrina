"""Pinta el rostro midiendo en milímetros sobre la cara 3D. Uso: python3 tools/rostro.py
Deja assets/personas/rostro.png (RGB: cuánto aclara u oscurece la piel, 0,5 = igual; A: dónde manda) y
assets/personas/afeites.png (R delineado, G sombra de ojos, B rubor, A labios: 0,5 = borde)."""
import json, pathlib
import numpy as np
from PIL import Image, ImageFilter
R = pathlib.Path(__file__).resolve().parents[1]; P = R / "assets/personas"; N = 1024; X0, Y0, T = .745, .385, .24      # recorte del molde; igual en piel.gdshader
MEDIA = json.loads((R / "build/cara_media.json").read_text())      # antes: godot --headless --path . -s tools/cara_media.gd
uv, co, f = np.array(MEDIA["cabeza"]["uv"]), np.array(MEDIA["cabeza"]["pos"]) * 1000, np.array(MEDIA["cabeza"]["tri"]).reshape(-1, 3)
q = np.stack([(1 - (uv[:, 1] - Y0) / T) * N, (uv[:, 0] - X0) / T * N], 1)      # cara derecha: x a lo ancho, y hacia abajo


def bordes():
    """Aberturas de los ojos y de la boca: aristas con un solo triángulo."""
    k, _, ids = np.unique(np.round(uv * 1e5), axis=0, return_index=True, return_inverse=True); ids = ids.ravel(); e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); s = np.sort(ids[e], 1); _, i, c = np.unique(s, axis=0, return_index=True, return_counts=True); return e[i[c == 1]]


CX, CY, CW, CH = .14, .27, .62, .14      # recorte propio de las cejas dentro de la cara derecha; igual en piel.gdshader
def hornear(q=q, N=N):
    """Posición 3D de cada punto de la imagen."""
    m = np.full((N, N, 3), np.nan)
    for t in f:
        a = q[t]; x0, y0 = np.floor(a.min(0)).astype(int); x1, y1 = np.ceil(a.max(0)).astype(int) + 1
        if x1 < 0 or y1 < 0 or x0 >= N or y0 >= N: continue
        x0, y0, x1, y1 = max(x0, 0), max(y0, 0), min(x1, N), min(y1, N); xx, yy = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5); u, v = a[1] - a[0], a[2] - a[0]; D = u[0] * v[1] - u[1] * v[0]
        if abs(D) < 1e-9: continue
        w1 = ((xx - a[0, 0]) * v[1] - (yy - a[0, 1]) * v[0]) / D; w2 = (u[0] * (yy - a[0, 1]) - u[1] * (xx - a[0, 0])) / D; k = (w1 >= -.02) & (w2 >= -.02) & (w1 + w2 <= 1.02); m[y0:y1, x0:x1][k] = (co[t[0]] + w1[..., None] * (co[t[1]] - co[t[0]]) + w2[..., None] * (co[t[2]] - co[t[0]]))[k]
    return m


def lejos(M, a):
    """Distancia en mm a una línea quebrada."""
    r = np.full(M.shape[:2], 1e9)
    for u, v in a: w = v - u; k = np.clip(((M - u) @ w) / max(w @ w, 1e-9), 0, 1); r = np.minimum(r, np.linalg.norm(M - u - k[..., None] * w, axis=2))
    return r
def cejas(M, az):
    """Cejas dibujadas pelo por pelo, un modelo por canal: natural, fina, tupida y arqueada."""
    from PIL import ImageDraw
    v = np.array(MEDIA["ceja0"]["pos"]) * 1000; v = v[v[:, 0] > 0]; xs = np.linspace(v[:, 0].min() + 1.5, v[:, 0].max() - 1.5, 9); ys = np.array([v[np.abs(v[:, 0] - x) < 3.5, 1].mean() for x in xs]); eje = np.poly1d(np.polyfit(xs, ys, 3)); x0, x1 = xs[0], xs[-1]
    E = 16; ox, oy = 0., ys.min() - 18; W, H = int((x1 + 14) * E), int((np.ptp(ys) + 38) * E); px = lambda q: np.stack([(q[:, 0] - ox) * E, H - (q[:, 1] - oy) * E], 1); r = []
    for ancho, arco, pelos, grosor in ((4.6, .8, 300, 3), (3.1, 1.2, 210, 3), (6.2, .5, 430, 3), (4.0, 2.4, 270, 3)):
        forma = lambda t: ancho * np.interp(t, [0, .10, .55, 1], [.66, 1, .82, .14]); t = np.sort(az.random(pelos)); u = az.random(pelos) - .5; bx = x0 + (x1 - x0) * t; base = np.stack([bx, eje(bx) + arco * np.sin(np.pi * t ** 1.5) + u * forma(t) * .9], 1)
        a = np.radians(np.interp(t, [0, .18, .55, 1], [78, 48, 16, -26]) - u * 34 + az.normal(0, 6, pelos)); l = np.interp(t, [0, .3, 1], [3.2, 4.8, 3.2]) * (.75 + .5 * az.random(pelos)) * (ancho / 5.2) ** .4; d = np.stack([np.cos(a), np.sin(a)], 1) * l[:, None]; doblez = np.stack([d[:, 0] * .10 + .3, -np.abs(d[:, 0]) * .12], 1)
        P0, P1, P2 = px(base), px(base + d * .55 + doblez * .3), px(base + d + doblez); capa = np.zeros((H, W), np.float32)
        tt = np.linspace(.02, .97, 40); bb = x0 + (x1 - x0) * tt; pp = forma(tt) * .46; cc = eje(bb) + arco * np.sin(np.pi * tt ** 1.5); fondo = Image.new("L", (W, H)); ImageDraw.Draw(fondo).polygon([tuple(q) for q in np.concatenate([px(np.stack([bb, cc + pp], 1)), px(np.stack([bb, cc - pp], 1))[::-1]])], fill=255)
        for i in range(pelos):
            im = Image.new("L", (200, 200)); o = (P0[i] - 100).astype(int); c = [tuple(q - o) for q in (P0[i], P1[i], P2[i])]; g = ImageDraw.Draw(im); g.line(c[:2], fill=225, width=grosor); g.line(c[1:], fill=150, width=grosor - 1); v0, h0 = max(o[1], 0), max(o[0], 0); v1, h1 = min(o[1] + 200, H), min(o[0] + 200, W); capa[v0:v1, h0:h1] = 1 - (1 - capa[v0:v1, h0:h1]) * (1 - np.asarray(im, np.float32)[v0 - o[1]:v1 - o[1], h0 - o[0]:h1 - o[0]] / 255 * .8)
        r.append(np.maximum(borroso(capa, 1), borroso(np.asarray(fondo, np.float32) / 255, 11) * .46))
    r = np.dstack(r); X = np.nan_to_num(np.abs(M[..., 0]), nan=9e3); Y = np.nan_to_num(M[..., 1], nan=9e3); u, v = (X - ox) * E, H - (Y - oy) * E; ok = (u > 1) & (u < W - 2) & (v > 1) & (v < H - 2) & (M[..., 2] > 60); u, v = np.where(ok, u, 1), np.where(ok, v, 1); i, k = u.astype(int), v.astype(int); du, dv = (u - i)[..., None], (v - k)[..., None]
    sal = (r[k, i] * (1 - du) + r[k, i + 1] * du) * (1 - dv) + (r[k + 1, i] * (1 - du) + r[k + 1, i + 1] * du) * dv; imagen(sal * ok[..., None]).save(P / "cejas.png")
paso = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
bulto = lambda M, c, r: np.exp(-(((M - np.array(c)) / np.array(r)) ** 2).sum(-1))
imagen = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8))
borroso = lambda a, r: np.asarray(imagen(a).filter(ImageFilter.GaussianBlur(r)), np.float32) / 255
def ruido(n, az):
    return np.asarray(Image.fromarray((az.random((n, n)) * 255).astype(np.uint8)).resize((N, N), Image.BICUBIC), np.float32) / 255 - .5


if __name__ == "__main__":
    M = hornear(); cejas(hornear((q / N - np.array([CX, CY])) / np.array([CW, CH]) * N), np.random.default_rng(9)); fuera = np.isnan(M[..., 0]); M = np.where(fuera[..., None], 9e3, M); x, y, z = M[..., 0], M[..., 1], M[..., 2]; X = np.abs(x); A = np.stack([X, y, z], 2)      # todo se pinta en espejo
    e = bordes(); c = (q[e[:, 0]] + q[e[:, 1]]) / 2; dentro = (c > 60).all(1) & (c[:, 0] < N - 60) & (c[:, 1] < N * .78); e = e[dentro]; c = c[dentro]
    ojo = co[e[(c[:, 1] < N * .5) & (co[e[:, 0], 0] > 0)]]; boca = co[e[c[:, 1] > N * .5]]; oc = ojo.reshape(-1, 3); bc = boca.reshape(-1, 3); eje = np.abs(co[:, 0]) < .5; cara = eje & (co[:, 1] > bc[:, 1].min()) & (co[:, 1] < oc[:, 1].max()); punta = co[cara][co[cara][:, 2].argmax()]
    O, B = oc.mean(0), bc.mean(0); dentro_x, fuera_x = oc[:, 0].min(), oc[:, 0].max(); print("ojo", O.round(1), dentro_x.round(1), fuera_x.round(1), "boca", B.round(1), "ancho", np.ptp(bc[:, 0]).round(1), "nariz", punta.round(1), "ojo alto", np.ptp(oc[:, 1]).round(1))
    az = np.random.default_rng(3); al = (y - O[1]); s = np.ones((N, N, 3))
    def tinta(m, col): s[:] = s * (1 + m[..., None] * (np.array(col) - 1))
    # --- Piel limpia con luz de maquillaje: puente, pómulo y frente claros; contorno bajo el pómulo, sienes y mandíbula.
    nz, by = punta[2], B[1]
    tinta(bulto(A, (0, O[1] - 2, nz - 10), (4.5, 26, 40)), (1.10, 1.09, 1.08)); tinta(bulto(A, (0, punta[1] + 2, nz), (5, 5, 14)), (1.05, 1.03, 1.03))
    tinta(bulto(A, (9.5, O[1] - 14, nz - 14), (4, 20, 14)), (.88, .84, .82)); tinta(bulto(A, (10, punta[1] - 2, nz - 14), (3.0, 7, 8)), (.91, .86, .84))
    tinta(bulto(A, (44, O[1] - 17, nz - 38), (17, 8, 40)), (1.09, 1.08, 1.06)); tinta(bulto(A, (0, O[1] + 42, nz - 16), (32, 20, 60)), (1.05, 1.045, 1.04))
    sube = y - (by + 12 + (X - 25) * .62); tinta(np.exp(-(sube / 9) ** 2) * paso(26, 48, X) * paso(90, 66, X), (.965, .945, .935))
    tinta(paso(50, 74, X) * paso(O[1] + 5, O[1] + 40, y), (.97, .955, .95)); tinta(bulto(A, (0, by - 17, nz - 14), (15, 4.5, 40)), (.88, .83, .81)); tinta(bulto(A, (0, by - 31, nz - 14), (11, 8, 40)), (1.05, 1.03, 1.02))
    tinta(bulto(A, (O[0], O[1] - 12, O[2]), (17, 6, 40)), (1.06, 1.055, 1.05)); tinta(bulto(A, (3.2, by + 14, nz - 8), (1.4, 6, 30)), (1.05, 1.04, 1.03)); tinta(bulto(A, (0, by + 14, nz - 8), (1.6, 6, 30)), (.95, .92, .91))
    tinta(paso(O[1] + 18, O[1] + 40, y), (1.01, 1.005, .965)); tinta(paso(by - 6, by - 34, y) * paso(6, 30, X), (.965, .985, 1.01)); tinta(bulto(A, (12, punta[1] - 3, nz - 16), (7, 8, 16)), (1.0, .96, .955))
    # Sangre: mejillas, punta de la nariz y mentón apenas más rosados.
    for q1, r1, k1 in (((38, O[1] - 27, nz - 32), (20, 16, 50), .9), ((0, punta[1], nz), (9, 8, 20), .6), ((0, by - 32, nz - 14), (13, 9, 40), .5)): tinta(bulto(A, q1, r1) * k1, (1.01, .945, .95))
    # --- De la foto solo se rescata el detalle fino, promediando los dos lados; lo borroso y las manchas se van.
    g = np.asarray(Image.open(P / "piel_mujer_0.jpg").convert("L"), np.float32) / 255; w = g.shape[0]; g = np.asarray(imagen(g).crop((int(X0 * w), int(Y0 * w), int((X0 + T) * w), int((Y0 + T) * w))).transpose(Image.ROTATE_270).resize((N, N), Image.LANCZOS), np.float32) / 255
    fino = np.clip(g / np.maximum(borroso(g, 20), .05), .6, 1.25); dojo = lejos(A, ojo); dboca = lejos(A, boca); quieto = paso(3, 9, dojo) * paso(12, 17, dboca); s *= (1 + (fino - 1) * (.85 * quieto))[..., None]
    for t, k in ((9, .012), (34, .014), (120, .022)): r = ruido(t, az); s *= 1 + r[..., None] * k * np.array([1.2, 2.0, 2.0])
    # --- Párpado: pliegue, borde húmedo y sombra suave de las pestañas.
    arriba = paso(-1, 3, y - np.interp(X, [dentro_x, O[0], fuera_x], [oc[oc[:, 0].argmin(), 1], O[1], oc[oc[:, 0].argmax(), 1]])); largo = paso(dentro_x - 5, dentro_x + 5, X) * paso(fuera_x + 13, fuera_x + 3, X)
    tinta(np.exp(-((dojo - 11.5) / 1.5) ** 2) * arriba * largo, (.80, .72, .69)); tinta(np.exp(-(dojo / 2.6) ** 2), (.80, .62, .60)); tinta(np.exp(-((dojo - 9) / 2.2) ** 2) * (1 - arriba) * largo, (.95, .92, .91))
    # --- Labios: borde parejo, pliegues finos, arco de cupido y volumen.
    sd = np.asarray(Image.open(P / "maquillaje_mujer.png").getchannel(0), np.float32) / 255; w = sd.shape[0]; sd = np.asarray(imagen(sd).crop((int(X0 * w), int(Y0 * w), int((X0 + T) * w), int((Y0 + T) * w))).transpose(Image.ROTATE_270).resize((N, N), Image.BICUBIC), np.float32) / 255; sd = borroso(sd, 2); labio = paso(.47, .56, sd)
    ang = np.arctan2(x, np.abs(y - by) + 16); az2 = np.interp(ang * 60 + 60, np.arange(160), az.random(160)) - .5; az3 = np.interp(ang * 150 + 200, np.arange(420), az.random(420)) - .5; surco = (az2 * .16 + az3 * .13) * paso(.5, .62, sd)
    s *= 1 + labio[..., None] * (np.array([.98, .66, .66]) - 1); s *= (1 + surco * labio)[..., None]; bajo = paso(by + 1, by - 1, y); tinta(labio * bajo * bulto(A, (0, by - 7, B[2]), (12, 3.2, 60)), (1.12, 1.11, 1.11)); tinta(labio * (1 - bajo), (.97, .94, .94)); tinta(labio * np.exp(-(dboca / 1.7) ** 2), (.50, .38, .38)); tinta(np.exp(-((sd - .505) / .022) ** 2), (.90, .80, .80))
    # --- Agujeros de la nariz.
    luz = np.clip((.93 - g / np.maximum(borroso(g, 40), .05)) / .25, 0, 1) * bulto(A, (7, punta[1] - 7, nz - 10), (7, 6, 14)); tinta(paso(.15, .6, luz), (.70, .55, .52))
    peso = paso(84, 66, X) * paso(O[1] + 92, O[1] + 66, y) * paso(-60, -36, y - by) * (~fuera) * paso(nz - 118, nz - 88, z); peso = np.where(fuera & (dboca < 1e3), 1, peso)
    imagen(np.dstack([s * .5, peso])).transpose(Image.ROTATE_90).save(P / "rostro.png")
    # --- Maquillaje.
    ala = np.exp(-(((y - O[1]) - (X - fuera_x) * .50 - 1.6) / (1.0 * paso(fuera_x + 8, fuera_x - 1, X) + .12)) ** 2) * paso(fuera_x - 4, fuera_x, X) * paso(fuera_x + 6, fuera_x + 3, X); linea = paso(4.6 + .8 * paso(dentro_x, fuera_x, X), 3.4 + .7 * paso(dentro_x, fuera_x, X), dojo) * arriba
    sombra = paso(17, 6, dojo) * arriba * largo * (.75 + .25 * paso(dentro_x, fuera_x, X)); rubor = np.exp(-(((y - (O[1] - 24)) - (X - 40) * .55) / 9) ** 2) * paso(22, 40, X) * paso(78, 58, X)
    imagen(np.dstack([np.maximum(linea, ala), sombra, rubor, sd])).transpose(Image.ROTATE_90).save(P / "afeites.png")
    Image.fromarray(np.hstack([np.asarray(Image.open(P / n).transpose(Image.ROTATE_270))[..., :3] for n in ("rostro.png", "cejas.png")])).save(R / "build/rostro_ver.png")
