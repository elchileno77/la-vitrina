"""Paso 3b: arma assets/personas/ a partir de los recursos CC0. Uso: python3 tools/blender/texturas.py <insumos> [mujer|hombre]"""
import sys, pathlib, pickle, re
import numpy as np
from PIL import Image, ImageFilter
I = pathlib.Path(sys.argv[1]); X = I / "x"; S = X / "makehuman_system_assets"; AJ = I / "ajuste"; O = pathlib.Path(__file__).resolve().parents[2] / "assets/personas"; O.mkdir(parents=True, exist_ok=True)
abrir = lambda f, modo, t=1024: (lambda i: i.resize((t, t), Image.LANCZOS) if i.size != (t, t) else i)(Image.open(f).convert(modo))
arr = lambda i: np.asarray(i, np.float32) / 255
img = lambda a: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8))
lum = lambda a: a[..., :3] @ np.array([.30, .59, .11], np.float32)
PIEL = {g: [S / f"skins/young_caucasian_{g2}", X / f"skins0?/skins/toigo_light_skin_{g2}_bronze", S / f"skins/young_asian_{g2}", S / f"skins/young_african_{g2}"] for g, g2 in (("mujer", "female"), ("hombre", "male"))}
def rellenar(a, alfa):
    """Extiende el color del pelo hacia lo transparente para que no aparezcan bordes negros."""
    c, w = a * alfa, alfa.copy(); out = np.where(alfa > .5, a, 0)
    for r in (2, 6, 20, 60):
        k = arr(img(c).filter(ImageFilter.GaussianBlur(r))); q = arr(img(w).filter(ImageFilter.GaussianBlur(r))); out = np.where((out == 0) & (q > .02), k / np.maximum(q, .02), out)
    return np.where(out == 0, a[alfa > .5].mean(), out)
def cabello(f, sal, t, medio):
    i = arr(abrir(f, "RGBA", t)); l = lum(i); al = i[..., 3]; v = al > .5; l = np.clip(l / max(np.quantile(l[v], .93), .02), 0, 1); m = np.median(l[v]); l = l ** (np.log(medio) / np.log(np.clip(m, .05, .95))) if medio else l
    img(np.stack([rellenar(l, al)] * 3 + [al], -1)).save(O / sal, optimize=True)
def costura(tex, sal, estampada):
    """Normal y sombra (costuras y pliegues pintados) sin el color ni el estampado original."""
    if "diffuseTexture" in tex and (not estampada or "aomapTexture" in tex):
        l = lum(arr(abrir(tex["diffuseTexture"], "RGB"))) * (not estampada); b = arr(img(l).filter(ImageFilter.GaussianBlur(26))); s = np.clip(.5 * (l + .04) / (b + .04), .12, .75)
        if "aomapTexture" in tex: s = np.clip(s * (.35 + .65 * lum(arr(abrir(tex["aomapTexture"], "RGB")))), 0, 1)
        img(s).save(O / f"{sal}_s.png", optimize=True)
    n = tex.get("normalmapTexture") or (tex.get("bumpTexture") if "NORM" in str(tex.get("bumpTexture")) else None)
    if n: abrir(n, "RGB").save(O / f"{sal}_n.png", optimize=True)
for g in sys.argv[2:] or ("mujer", "hombre"):
    z = np.load(AJ / f"{g}_mascaras.npz"); m = z["m"]; img(m[..., :3]).save(O / f"maquillaje_{g}.png"); img(m[..., 3:]).save(O / f"detalle_{g}.png")
    piel = Image.fromarray((z["piel"] * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9)).resize((2048, 2048)); k = (arr(piel) > .5)[..., None]
    for i, d in enumerate(PIEL[g]):
        d = next(iter(X.glob(str(d.relative_to(X))))); t = re.search(r"diffuseTexture\s+(.+)", next(d.glob("*.mhmat")).read_text(errors="ignore")).group(1).strip(); a = arr(abrir(d / t, "RGB", 2048))
        img(np.where(k, a, np.median(a[k[..., 0]], 0))).save(O / f"piel_{g}_{i}.jpg", quality=90)
    P = pickle.load(open(AJ / (g + ".pkl"), "rb"))["piezas"]
    for n, p in P.items():
        t = p["tex"]
        if n.startswith("pelo"): d = O.parents[1] / "build/peinados" / n[5:]; d.mkdir(parents=True, exist_ok=True); cabello(t["diffuseTexture"], d / "hebras.png", 1024, .5)
        elif n.startswith(("ceja", "pestana")): cabello(t["diffuseTexture"], f"{n}_{g}.png" if n[0] == "c" else f"{n}.png", 512, .55)
        elif n in ("camisa", "chaqueta", "sueter", "pantalon", "short", "falda", "sombrero", "polera"): costura(t, f"{n}_{g}", n in ("camisa", "falda", "polera"))
        elif n.startswith(("zapato", "lentes", "guantes")):
            q = n if n[:3] in ("len", "gua") else f"{n}_{g}"; a = abrir(t["diffuseTexture"], "RGBA", 512); (a if a.getextrema()[3][0] < 250 else a.convert("RGB")).save(O / f"{q}.png", optimize=True)
            if n[0] == "z" and "normalmapTexture" in t: abrir(t["normalmapTexture"], "RGB", 512).save(O / f"{q}_n.png", optimize=True)
for i, n in enumerate(("brown", "green", "blue", "grey", "brownlight", "bluegreen", "deepblue", "ice")): abrir(S / f"eyes/materials/{n}_eye.png", "RGB", 512).save(O / f"ojos_{i}.png", optimize=True)
print("TEXTURAS", len(list(O.glob("*.*g"))), round(sum(f.stat().st_size for f in O.glob("*.*g")) / 1e6, 1), "MB")
