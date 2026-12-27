"""Escribe los ajustes de importación de texturas 3D (compresión de video, mipmaps y normales). Correr antes de godot --import."""
import pathlib, re
R = pathlib.Path(__file__).resolve().parents[1] / "assets"
for f in [*R.glob("personas/*.*g"), *R.glob("telas/*.png")]:
    i = f.with_name(f.name + ".import"); n = f.stem.endswith("_n")
    t = i.read_text() if i.exists() else f'[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\nsource_file="res://{f.relative_to(R.parent)}"\n\n[params]\n\n'
    for k, v in {"compress/mode": 2, "compress/high_quality": "false", "compress/normal_map": 1 if n else 2, "mipmaps/generate": "true", "detect_3d/compress_to": 0, "process/fix_alpha_border": "true"}.items():
        t = re.sub(rf"^{k}=.*$", f"{k}={v}", t, flags=re.M) if re.search(rf"^{k}=", t, re.M) else t.rstrip("\n") + f"\n{k}={v}\n"
    if f.stem.startswith(("maquillaje", "detalle", "poros", "rostro", "afeites", "cejas")): t = re.sub(r"^compress/mode=.*$", "compress/mode=0", t, flags=re.M)      # sin bloques: el borde del labio queda limpio
    i.write_text(t)
