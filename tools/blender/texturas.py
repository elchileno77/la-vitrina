"""Paso 3b: arma assets/personas/ a partir de los recursos CC0. Uso: python3 tools/blender/texturas.py <insumos> [mujer|hombre]"""
import sys, pathlib, pickle, re
import numpy as np
from PIL import Image, ImageFilter
I = pathlib.Path(sys.argv[1]); X = I / "x"; S = X / "makehuman_system_assets"; AJ = I / "ajuste"; O = pathlib.Path(__file__).resolve().parents[2] / "assets/personas"; O.mkdir(parents=True, exist_ok=True)
abrir = lambda f, modo, t=1024: (lambda i: i.resize((t, t), Image.LANCZOS) if i.size != (t, t) else i)(Image.open(f).convert(modo))
arr = lambda i: np.asarray(i, np.float32) / 255
img = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8))
lum = lambda a: a[..., :3] @ np.array([.30, .59, .11], np.float32)
PIEL = {g: [S / f"skins/young_caucasian_{g2}", X / f"skins0?/skins/toigo_light_skin_{g2}_bronze", S / f"skins/young_asian_{g2}", S / f"skins/young_african_{g2}"] + ([X / "skins01/skins/onlytheghosts_young_eurasian_female", X / "skins01/skins/toigo_light_skin_female_freckles"] if g == "mujer" else []) for g, g2 in (("mujer", "female"), ("hombre", "male"))}
def rellenar(a, alfa):
    """Extiende el color del pelo hacia lo transparente para que no aparezcan bordes negros."""
    c, w = a * alfa, alfa.copy(); out = np.where(alfa > .5, a, 0)
    for r in (2, 6, 20, 60):
        k = arr(img(c).filter(ImageFilter.GaussianBlur(r))); q = arr(img(w).filter(ImageFilter.GaussianBlur(r))); out = np.where((out == 0) & (q > .02), k / np.maximum(q, .02), out)
    return np.where(out == 0, a[alfa > .5].mean(), out)
def caja(a, r):
    """Promedio en un cuadro de lado 2r+1, con sumas acumuladas: tarda lo mismo con cualquier radio."""
    for eje in (0, 1):
        q = np.pad(a.astype(np.float64), [(r + 1, r) if e == eje else (0, 0) for e in (0, 1)], mode="edge").cumsum(eje); n = a.shape[eje]
        a = (np.take(q, np.arange(n) + 2 * r + 1, eje) - np.take(q, np.arange(n), eje)) / (2 * r + 1)
    return a.astype(np.float32)
HECHAS = {}
def cabello(f, sal, t, medio):
    """R: tono, sin el color. G: hebras finas (0,5 = parejo). B: hacia dónde corre la hebra (0,5 = vertical). A: recorte."""
    if not isinstance(sal, str) and f in HECHAS: sal.write_bytes(HECHAS[f].read_bytes()); return      # varios cortes comparten textura
    if not isinstance(sal, str): HECHAS[f] = sal
    i = arr(abrir(f, "RGBA", t)); l = lum(i); al = i[..., 3]; v = al > .5; l = np.clip(l / max(np.quantile(l[v], .93), .02), 0, 1); m = np.median(l[v]); l = l ** (np.log(medio) / np.log(np.clip(m, .05, .95))) if medio else l
    l = rellenar(l, al)
    if isinstance(sal, str): img(np.stack([l] * 3 + [al], -1)).save(O / sal, optimize=True); return      # cejas y pestañas: solo tono
    B = lambda a, r: caja(caja(a, r), r)
    w = (al > .3).astype(np.float32); q = B(l, 1); gy, gx = np.gradient(q); xx, yy, xy = gx * gx * w, gy * gy * w, gx * gy * w
    # Hacia dónde corre la hebra. Donde la foto no lo deja claro, manda lo que dicen los alrededores.
    dx = dy = 0.
    for r, p in ((9, 1.), (28, .35), (80, .06)):
        u, v2, n = B(xx - yy, r), B(2 * xy, r), B(xx + yy, r) + 1e-7; c = np.hypot(u, v2) / n; dx = dx + p * c * u / n; dy = dy + p * c * v2 / n
    dx, dy = B(dx, 4), B(dy, 4); a = .5 * np.arctan2(dy, dx); az = np.random.default_rng(5)      # ángulo de la normal a la hebra; 0 = hebra vertical
    fina = normal(peinar(az.standard_normal((t, t), np.float32), a, 26, 2.)); media = normal(peinar(caja(az.standard_normal((t, t), np.float32), 1), a, 26, 3.)); mechon = normal(peinar(B(az.standard_normal((t, t), np.float32), 5), a, 26, 5.))
    g = .5 + .15 * fina + .10 * media
    # Tono: se quita el brillo pintado en la foto (de eso se encarga la luz del juego) y queda el dibujo de los mechones.
    k = (B(l * w, 45) + .02) / (B(w, 45) + .04); foto = np.clip(B(l, 2) / (k + .10) - .9, -.6, .6); r = .52 + .26 * foto + .075 * mechon + .035 * media - .12 * np.clip(.35 - k, 0, .35) / .35
    paso = lambda v, n: np.round(np.clip(v, 0, 1) * n) / n      # menos escalones: el archivo pesa la mitad y no se nota
    img(np.stack([paso(r, 40), paso(g, 28), a / np.pi + .5, al], -1)).save(sal, compress_level=7)
normal = lambda a: np.clip((a - a.mean()) / a.std(), -2.6, 2.6)
def peinar(ruido, a, pasos, largo):
    """Arrastra el ruido a lo largo de la hebra, hacia los dos lados: de puntos sueltos salen pelos continuos."""
    t = ruido.shape[0]; vx, vy = -np.sin(a).astype(np.float32) * largo, np.cos(a).astype(np.float32) * largo; plano = ruido.ravel(); suma = ruido.copy(); y0, x0 = np.mgrid[0:t, 0:t].astype(np.float32)
    for lado in (1, -1):
        x, y = x0.copy(), y0.copy(); ax, ay = vx * lado, vy * lado
        for i in range(pasos):
            x += ax; y += ay; k = (np.clip(y + .5, 0, t - 1).astype(np.int32) * t + np.clip(x + .5, 0, t - 1).astype(np.int32)); suma += plano[k] * (1 - i / pasos)
            if i % 2: nx, ny = vx.ravel()[k], vy.ravel()[k]; z = np.where(nx * ax + ny * ay < 0, -1, 1); ax, ay = nx * z, ny * z      # el sentido de la hebra es ambiguo: se sigue derecho
    # Entre salto y salto quedaban puntos: se promedia con el vecino de la misma hebra.
    ux, uy = vx / largo, vy / largo; v = lambda q: suma.ravel()[np.clip(y0 + uy * q + .5, 0, t - 1).astype(np.int32) * t + np.clip(x0 + ux * q + .5, 0, t - 1).astype(np.int32)]
    return suma + .5 * (v(1) + v(-1))
def costura(tex, sal, estampada):
    """Normal y sombra (costuras y pliegues pintados) sin el color ni el estampado original."""
    if "diffuseTexture" in tex and (not estampada or "aomapTexture" in tex):
        l = lum(arr(abrir(tex["diffuseTexture"], "RGB"))) * (not estampada); b = arr(img(l).filter(ImageFilter.GaussianBlur(26))); s = np.clip(.5 * (l + .04) / (b + .04), .12, .75)
        if "aomapTexture" in tex: s = np.clip(s * (.35 + .65 * lum(arr(abrir(tex["aomapTexture"], "RGB")))), 0, 1)
        img(s).save(O / f"{sal}_s.png", optimize=True)
    n = tex.get("normalmapTexture") or (tex.get("bumpTexture") if "NORM" in str(tex.get("bumpTexture")) else None)
    if n: abrir(n, "RGB").save(O / f"{sal}_n.png", optimize=True)
def contorno_labios(m, foto):
    """El vertex group de los labios es más grande que el labio de la foto. Aquí sale el borde real, parejo y simétrico,
    guardado como distancia (0,5 = borde): así se ve nítido a cualquier tamaño."""
    y, x = np.nonzero(m > .5); isla = y < y.min() + 90; x0, x1, y0, y1 = x[isla].min() - 14, x[isla].max() + 15, y[isla].min() - 14, y[isla].max() + 15; G = m[y0:y1, x0:x1]; n = 4
    chico = lambda a, t: arr(img(a).resize(t, Image.BICUBIC)); suave = lambda a, r: arr(img(a).filter(ImageFilter.GaussianBlur(r))); t = (G.shape[1] * n, G.shape[0] * n)
    c = np.asarray(Image.fromarray((foto * 255).astype(np.uint8)).crop((x0 * 2, y0 * 2, x1 * 2, y1 * 2)).resize(t, Image.BICUBIC), np.float32) / 255; rojo = (c[..., 0] - c[..., 1]) / np.maximum(c[..., 0], .1); G4 = suave(chico(G, t), 5)
    cx = np.nonzero(G4 > .5)[0]; eje = (cx.min() + cx.max()) / 2; fl = np.clip(np.round(2 * eje - np.arange(t[1])).astype(int), 0, t[1] - 1); rojo = (rojo + rojo[fl]) / 2; G4 = (G4 + G4[fl]) / 2
    rojo = suave((rojo - rojo.min()) / np.ptp(rojo), 5); dentro = np.median(rojo[G4 > .985]); fuera = np.median(rojo[(G4 < .02)]); R_ = suave(((rojo > fuera + .42 * (dentro - fuera)) & (G4 > .55)) * 1., 7) > .5
    b = R_ ^ (np.roll(R_, 1, 0) & np.roll(R_, -1, 0) & np.roll(R_, 1, 1) & np.roll(R_, -1, 1) & R_); P = np.stack(np.nonzero(b), 1).astype(np.float32); yy, xx = np.mgrid[0:t[1], 0:t[0]]; q = np.stack([yy.ravel(), xx.ravel()], 1).astype(np.float32)
    d = np.concatenate([np.sqrt(((k[:, None] - P[None]) ** 2).sum(-1).min(1)) for k in np.array_split(q, 60)]).reshape(R_.shape) * np.where(R_, 1, -1) / n; s = np.clip(.5 + d / 24, 0, 1); out = np.where(m > .5, 1., 0.).astype(np.float32); out[y0:y1, x0:x1] = chico(s, (G.shape[1], G.shape[0]))
    print("LABIOS", round(float(R_.sum() / (G4 > .5).sum()), 2), "del grupo original"); return out
for g in sys.argv[2:] or ("mujer",):
    z = np.load(AJ / f"{g}_mascaras.npz"); m = z["m"].copy(); d0 = next(iter(X.glob(str(PIEL[g][0].relative_to(X))))); t0 = re.search(r"diffuseTexture\s+(.+)", next(d0.glob("*.mhmat")).read_text(errors="ignore")).group(1).strip(); m[..., 5] = np.minimum(arr(img(m[..., 5]).filter(ImageFilter.GaussianBlur(9))) ** 1.6, 1); m[..., 2] = arr(img(m[..., 2]).filter(ImageFilter.GaussianBlur(8))); m[..., 0] = contorno_labios(m[..., 0], arr(abrir(d0 / t0, "RGB", 2048))); img(m[..., :3]).save(O / f"maquillaje_{g}.png"); img(m[..., 3:]).save(O / f"detalle_{g}.png")
    piel = Image.fromarray((z["piel"] * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9)).resize((2048, 2048)); k = (arr(piel) > .5)[..., None]
    for i, d in enumerate(PIEL[g]):
        d = next(iter(X.glob(str(d.relative_to(X))))); t = re.search(r"diffuseTexture\s+(.+)", next(d.glob("*.mhmat")).read_text(errors="ignore")).group(1).strip(); a = arr(abrir(d / t, "RGB", 2048))
        l = lum(a)[..., None]; a = np.clip(l + (a - l) * (1, .72, .92, .80, .95, .80)[i], 0, 1)      # menos naranja: con las luces del juego se cargaba
        if i == 5: a = .45 * a + .55 * np.clip(primera * (.98, .95, .92), 0, 1)      # pecas suaves sobre la piel clara
        if i == 0: primera = a
        if i == 4: a = np.clip(a, 0, 1) ** 1.25 * (.86, .74, .64)      # canela
        img(np.where(k, a, np.median(a[k[..., 0]], 0))).save(O / f"piel_{g}_{i}.jpg", quality=90)
    P = pickle.load(open(AJ / (g + ".pkl"), "rb"))["piezas"]
    for n, p in P.items():
        t = p["tex"]
        if n.startswith("pelo"): d = O.parents[1] / "build/peinados" / n[5:]; d.mkdir(parents=True, exist_ok=True); cabello(t["diffuseTexture"], d / "hebras.png", 1536, .5)
        elif n.startswith(("ceja", "pestana")): cabello(t["diffuseTexture"], f"{n}_{g}.png" if n[0] == "c" else f"{n}.png", 512, .55)
        elif n in ("camisa", "chaqueta", "sueter", "pantalon", "short", "falda", "sombrero", "polera", "blazer", "minifalda"): costura(t, f"{n}_{g}", n in ("camisa", "falda", "polera"))      # vestido, gala y top traen estampado: van sin costura pintada
        elif n.startswith(("zapato", "lentes", "guantes")):
            q = n if n[:3] in ("len", "gua") else f"{n}_{g}"; a = abrir(t["diffuseTexture"], "RGBA", 512); a = Image.merge("RGBA", [a.convert("L").point(lambda v: int(14 + v * .22))] * 3 + [a.getchannel(3)]) if n == "zapato2" else a; (a if a.getextrema()[3][0] < 250 else a.convert("RGB")).save(O / f"{q}.png", optimize=True)
            if n[0] == "z" and "normalmapTexture" in t: abrir(t["normalmapTexture"], "RGB", 512).save(O / f"{q}_n.png", optimize=True)
for i, n in enumerate(("brown", "green", "blue", "grey", "brownlight", "bluegreen", "deepblue", "ice")): abrir(S / f"eyes/materials/{n}_eye.png", "RGB", 512).save(O / f"ojos_{i}.png", optimize=True)
print("TEXTURAS", len(list(O.glob("*.*g"))), round(sum(f.stat().st_size for f in O.glob("*.*g")) / 1e6, 1), "MB")
