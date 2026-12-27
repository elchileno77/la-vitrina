"""Arma biblioteca/<id>.zip con cada corte de build/peinados. Uso: python3 tools/empacar.py"""
import json, pathlib, zipfile
R = pathlib.Path(__file__).resolve().parents[1]; O = R / "biblioteca"; O.mkdir(exist_ok=True)
NOMBRES = dict(ondas="Ondas", largo="Liso largo", lob="Lob", bob="Bob recto", asimetrico="Asimétrico", chasquilla="Chasquilla", capas="En capas", pixie="Pixie", mono="Moño alto", cola="Cola", trenza="Trenza", degradado="Degradado", corto1="Peinado", corto2="Corto", corto3="Al ras", corto4="Militar", melena="Melena", afro="Afro")
TOIGO, MH = "MakeHuman Community, toigo", "MakeHuman, recursos del sistema"; ORIGEN = dict(lob=TOIGO, bob=TOIGO, asimetrico=TOIGO, chasquilla=TOIGO, capas="MakeHuman Community, faydaen")
for i, (id, nombre) in enumerate(NOMBRES.items()):
    d = R / "build/peinados" / id; para = [g for g in ("mujer", "hombre") if (d / f"{g}.glb").exists()]
    ficha = dict(formato=1, id=id, tipo="peinado", nombre=nombre, para=para, licencia="CC0", origen=ORIGEN.get(id, MH), orden=i)
    with zipfile.ZipFile(O / f"{id}.zip", "w", zipfile.ZIP_DEFLATED) as z:
        def poner(n, b): q = zipfile.ZipInfo(n, (2026, 1, 1, 0, 0, 0)); q.compress_type = zipfile.ZIP_DEFLATED; z.writestr(q, b)
        poner("ficha.json", json.dumps(ficha, ensure_ascii=False, indent=1)); poner("hebras.png", (d / "hebras.png").read_bytes()); [poner(f"{g}.glb", (d / f"{g}.glb").read_bytes()) for g in para]
    print(id, para, round((O / f"{id}.zip").stat().st_size / 1e6, 2), "MB")
