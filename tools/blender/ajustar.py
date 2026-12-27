"""Paso 1: crea el cuerpo de modelo con MPFB, sus caras, y ajusta los recursos CC0 a ese cuerpo.
Guarda <salida>/<genero>.blend (cuerpo base) y <genero>.pkl (mallas en numpy). MPFB no va en el juego: es solo herramienta.
Uso: BLENDER_USER_RESOURCES=<perfil con MPFB> blender -b -P tools/blender/ajustar.py -- <mujer|hombre> <insumos> <salida>"""
import bpy, sys, pickle, pathlib, importlib, re, math
import numpy as np
G, INS, SAL, *MAS = sys.argv[sys.argv.index("--") + 1:]; SOLO = MAS[0][5:].split(",") if MAS else None; X = pathlib.Path(INS) / "x"; SAL = pathlib.Path(SAL); SAL.mkdir(parents=True, exist_ok=True)
if "bl_ext.user_default.mpfb" not in bpy.context.preferences.addons: bpy.ops.preferences.addon_enable(module="bl_ext.user_default.mpfb")
svc = lambda n, c: getattr(importlib.import_module("bl_ext.user_default.mpfb." + n), c)
Human, Target, Clothes, Mhclo = svc("services.humanservice", "HumanService"), svc("services.targetservice", "TargetService"), svc("services.clothesservice", "ClothesService"), svc("entities.clothes.mhclo", "Mhclo")
mujer = G == "mujer"
S, O, H = "makehuman_system_assets/", "toigo_", "hair01/hair/"
MACRO = dict(gender=0.0 if mujer else 1.0, age=.54 if mujer else .5, muscle=.50 if mujer else .62, weight=.36 if mujer else .42, proportions=1. if mujer else .95, height=.72 if mujer else .62, cupsize=.44, firmness=.8)
CUERPO = dict(asian=.2, caucasian=.6, african=.2)
par = lambda n, v: {"l-" + n: v, "r-" + n: v}
# Figura fina y saludable, de adulta: cuello largo, hombros angostos, muñecas y dedos delgados, mandíbula suave.
FIGURA = {"measure-shoulder-dist-decr": .22, "measure-neck-circ-decr": .55, "measure-neck-height-incr": .35, "measure-waist-circ-decr": .55, "measure-hips-circ-incr": .22, "buttocks-volume-incr": .20, "stomach-tone-incr": .4, "measure-upperarm-circ-decr": .35, "measure-wrist-circ-decr": .4, **par("hand-scale-decr", .25), **par("hand-fingers-diameter-decr", .5), "torso-muscle-dorsi-decr": .4, "head-fat-decr": .25, "chin-bones-decr": 1., "chin-width-decr": .8, "head-oval": .7, "head-scale-horiz-decr": .22, "chin-jaw-drop-decr": .4} if mujer else {"measure-waist-circ-decr": .2, "head-fat-decr": .25}
# Cada cara: mezcla de rasgos y moldeadores. Son inventadas; no representan a nadie.
FINA = {"nose-scale-horiz-decr": .60, "nose-scale-vert-decr": .40, "nose-width1-decr": .3, "nose-width2-decr": .5, "nose-width3-decr": .5, "nose-nostrils-width-decr": .5, "nose-point-width-decr": .5, "nose-point-up": .45, "nose-hump-decr": .4, "nose-scale-depth-decr": .35,
    **par("eye-scale-incr", .60), **par("eye-height2-incr", .35), **par("eye-corner2-up", .30), "eyebrows-trans-up": .60, "eyebrows-trans-backward": .60, "forehead-trans-backward": .15, **par("cheek-bones-incr", .85), **par("cheek-trans-up", .35), **par("cheek-inner-decr", .30), "chin-triangle": .55, "chin-height-decr": .30, "chin-prominent-decr": .10,
    "mouth-cupidsbow-incr": .3, "mouth-angles-up": .55, "mouth-upperlip-volume-incr": .12, "mouth-lowerlip-volume-decr": .40, "mouth-lowerlip-height-decr": .35, "mouth-trans-up": .25, "mouth-trans-backward": .45, "mouth-scale-depth-decr": .3, "mouth-scale-horiz-decr": .10} if mujer else {}
CARAS = [(dict(asian=.20, caucasian=.55, african=.25), FINA)]
# Rasgos que se mezclan sobre la cara base. src/nucleo/caras.gd guarda las recetas: tools/caras.py las escribe.
RASGOS = [("africana", dict(asian=.05, caucasian=.15, african=.80), {"nose-scale-horiz-decr": .9, "nose-nostrils-width-decr": .8, "mouth-trans-backward": .7, "mouth-upperlip-volume-incr": 0, "mouth-lowerlip-volume-decr": .75, "mouth-lowerlip-height-decr": .55}), ("asiatica", dict(asian=.90, caucasian=.10, african=.0), {}), ("europea", dict(asian=.0, caucasian=1., african=.0), {}),
    ("ojos_grandes", None, par("eye-scale-incr", .5)), ("ojos_rasgados", None, {**par("eye-corner2-up", .8), **par("eye-corner1-down", .3)}), ("ojos_abiertos", None, {**par("eye-height2-incr", .6), **par("eye-height1-incr", .3)}), ("ojos_separados", None, par("eye-trans-out", .5)),
    ("nariz_fina", None, {"nose-scale-horiz-decr": .45, "nose-width2-decr": .4, "nose-point-width-decr": .3}), ("nariz_corta", None, {"nose-scale-vert-decr": .5, "nose-point-up": .4}), ("nariz_griega", None, {"nose-greek-incr": .6, "nose-hump-incr": .2}),
    ("boca_ancha", None, {"mouth-scale-horiz-incr": .6}), ("labio_alto", None, {"mouth-upperlip-volume-incr": .6, "mouth-upperlip-height-incr": .4}), ("labio_bajo", None, {"mouth-lowerlip-volume-incr": .3, "mouth-lowerlip-height-incr": .1}),
    ("pomulos", None, {**par("cheek-bones-incr", .8), **par("cheek-inner-decr", .4)}), ("mejillas", None, par("cheek-volume-incr", .6)), ("menton_fino", None, {"chin-triangle": .7, "chin-width-decr": .4}), ("mandibula", None, {"head-square": .5, "chin-width-incr": .3, "chin-bones-incr": .3}), ("menton_largo", None, {"chin-height-incr": .5}),
    ("ceja_alta", None, {"eyebrows-trans-up": .6}), ("ceja_arqueada", None, {"eyebrows-angle-up": .7})]
if mujer: CARAS += [(r or CARAS[0][0], {**CARAS[0][1], **{k: v + (CARAS[0][1].get(k, 0) if r is None else 0) for k, v in t.items()}}) for _, r, t in RASGOS]
if not mujer:
    CARAS = [(r, {k: v for k, v in t.items() if k not in ("head-oval", "chin-triangle", "chin-width-decr")} | {"chin-prominent-incr": .3, "chin-bones-incr": .5, "head-rectangular": .25}) for r, t in CARAS]
comun = dict(ojos=S + "eyes/high-poly", sombrero=S + "clothes/fedora01", falda="skirts01/clothes/toigo_long_full_skirt", lentes1="glasses01/clothes/toigo_round_glasses_leopard", lentes2="glasses01/clothes/spamrakuen_tbm_glasses_frames_01", guantes="gloves01/clothes/toigo_gloves_medium", pelo_afro=S + "hair/afro01",
    vestido="dress01/clothes/toigo_camisole_dress_with_full_skirt", gala="dress01/clothes/toigo_halter_dress_with_fluted_skirt", top="shirts01/clothes/toigo_camisole_top", minifalda="skirts01/clothes/toigo_tiered_mini_skirt")
for i, k in enumerate((1, 2, 3, 4)): comun[f"pestana{i}"] = S + f"eyelashes/eyelashes0{k}"
for i, k in enumerate((1, 6, 12, 10) if mujer else (2, 5, 8, 12)): comun[f"ceja{i}"] = S + f"eyebrows/eyebrow{k:03d}"
propio = dict(polera="shirts01/clothes/joepal_crude_t-shirt_female", camisa=S + "clothes/female_elegantsuit01", chaqueta="suits01/clothes/toigo_female_suit_2", sueter="shirts01/clothes/toigo_fisherman_sweater", pantalon="pants01/clothes/toigo_wool_pants", short=S + "clothes/female_casualsuit02",
    zapato0="shoes01/clothes/toigo_ankle_boots_female", zapato1="shoes01/clothes/toigo_ballet_flats", zapato2="shoes01/clothes/toigo_stiletto_booties", blazer="suits01/clothes/toigo_female_double-breasted_suit", pelo_largo=S + "hair/long01", pelo_cola=S + "hair/ponytail01", pelo_trenza=S + "hair/braid01", pelo_ondas=S + "hair/long01", pelo_mono=S + "hair/ponytail01", pelo_pixie=S + "hair/short02",
    pelo_lob=H + "toigo_blunt_bob", pelo_bob=H + "toigo_blunt_bob", pelo_chasquilla=H + "toigo_blunt_bob_with_bangs", pelo_asimetrico=H + "toigo_inverted_bob", pelo_capas=H + "faydaen_hair_1") if mujer else \
    dict(polera="shirts01/clothes/elvs_crude_t-shirt_male", camisa=S + "clothes/male_casualsuit03", chaqueta="suits01/clothes/toigo_male_suit_3", sueter="shirts01/clothes/toigo_fisherman_sweater", pantalon="pants01/clothes/toigo_wool_pants",
    zapato0="shoes01/clothes/toigo_ankle_boots_male", zapato1=S + "clothes/shoes04", zapato2=S + "clothes/shoes05", blazer="suits01/clothes/toigo_male_double-breasted_suit", pelo_corto1=S + "hair/short01", pelo_corto2=S + "hair/short02", pelo_corto3=S + "hair/short03", pelo_corto4=S + "hair/short04", pelo_melena=S + "hair/bob02", pelo_degradado=S + "hair/short01", pelo_capas=H + "faydaen_hair_1")

def coords(ob):
    a = np.empty(len(ob.data.vertices) * 3); ob.data.vertices.foreach_get("co", a); return a.reshape(-1, 3)
def poner(ob, co): ob.data.vertices.foreach_set("co", co.ravel()); ob.data.update()
def humano(raza, extra={}, grupos=False):
    m = Target.get_default_macro_info_dict(); m.update(MACRO); m["race"] = raza
    b = Human.create_human(mask_helpers=False, detailed_helpers=False, extra_vertex_groups=grupos, feet_on_ground=False, scale=.1, macro_detail_dict=m)
    Target.bulk_load_targets(b, [dict(target=k, value=v) for k, v in {**FIGURA, **extra}.items()])
    Target.bake_targets(b); return b
def grupos(ob):
    n = [g.name for g in ob.vertex_groups]; w = {k: np.zeros(len(ob.data.vertices)) for k in n}
    for v in ob.data.vertices:
        for g in v.groups: w[n[g.group]][v.index] = g.weight
    return w

for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
base = humano(CUERPO, grupos=True); rig = Human.add_builtin_rig(base, "game_engine"); bpy.context.view_layer.update()
co0 = coords(base); suelo = co0[:13380, 2].min(); W = grupos(base)
cab = W["head"] if "head" in W else np.zeros(len(co0)); craneo = W.get("scalp", np.zeros(len(co0)))
# La cara cambia; el cráneo, las orejas y el cuello quedan iguales para que cualquier peinado y gorro calcen.
y0, y1 = co0[:13380][cab[:13380] > .9][:, 1].min(), co0[:13380][cab[:13380] > .9][:, 1].max()
frente = np.clip(1 - ((co0[:, 1] - y0) / (y1 - y0) - .30) / .28, 0, 1); zc = co0[:13380][craneo[:13380] > .5][:, 2].max() if craneo.any() else co0[:13380, 2].max()
quijada = co0[:13380][cab[:13380] > .95][:, 2].min()
borde = frente * np.clip((zc - .035 - co0[:, 2]) / .05, 0, 1) * np.clip((co0[:, 2] - (quijada - .012)) / .03, 0, 1); borde = borde * borde * (3 - 2 * borde)
caras = []
for r, t in CARAS:
    h = humano(r, t); c = coords(h); bpy.data.objects.remove(h, do_unlink=True)
    ancla = borde > .98; c = c + (co0[(borde < .02) & (cab > .9)].mean(0) - c[(borde < .02) & (cab > .9)].mean(0))
    caras.append(co0 + (c - co0) * borde[:, None])
# Volumen de labios: una clave aparte que se suma a cualquier cara.
h0, h1 = humano(CARAS[0][0], CARAS[0][1]), humano(CARAS[0][0], {**CARAS[0][1], "mouth-upperlip-volume-incr": .9, "mouth-lowerlip-volume-incr": .45, "mouth-cupidsbow-incr": .8, "mouth-upperlip-height-incr": .35})
labios = (coords(h1) - coords(h0)) * borde[:, None]
for h in (h0, h1): bpy.data.objects.remove(h, do_unlink=True)
# Gestos: cuánto se mueve cada punto. El párpado lo cierra el juego; la sonrisa va puesta en la cara.
def mueve(t):
    a, b = humano(*CARAS[0]), humano(CARAS[0][0], {**CARAS[0][1], **t}); d = coords(b) - coords(a)
    for h in (a, b): bpy.data.objects.remove(h, do_unlink=True)
    return d
gestos = dict(parpado=mueve({"eye-left-closure": 1., "eye-right-closure": 1.}), sonrisa=mueve({"mouth-corner-puller": 1.}) - .8 * mueve({"eyebrows-left-inner-up": 1., "eyebrows-right-inner-up": 1.})) if mujer else {}
print("GESTOS mm", {k: round(float(np.linalg.norm(v[:13380], axis=1).max() * 1000), 1) for k, v in gestos.items()}, flush=True)
print("CUERPO alto", co0[:13380, 2].max() - suelo, "mov. cara mm", [round(float(np.abs(c - co0).max() * 1000), 1) for c in caras], flush=True)
poner(base, caras[0]); out = {}
for nombre, ruta in {**comun, **propio}.items():
    if SOLO and nombre not in SOLO: continue
    d = X / ruta; f = next(iter(sorted(d.glob("*.mhclo"))), None) or next(d.glob("*.proxy"))
    try:
        ob = Human.add_mhclo_asset(str(f), base, asset_type="Clothes", subdiv_levels=0, material_type="NONE", import_subrig=False, import_weights=False)
        mh = Mhclo(); mh.load(str(f)); mh.clothes = ob; cs = []
        cabeza = nombre.startswith(("ojos", "pestana", "ceja", "lentes"))
        for c in caras if cabeza else caras[:1]:
            poner(base, c); Clothes.fit_clothes_to_human(ob, base, mh, set_parent=False); cs.append(coords(ob))
        ges = {}
        if nombre.startswith(("pestana", "ceja")):
            for k, v in gestos.items(): poner(base, caras[0] + v); Clothes.fit_clothes_to_human(ob, base, mh, set_parent=False); ges[k] = coords(ob) - cs[0]
        poner(base, caras[0]); me = ob.data; uv = me.uv_layers[0].uv
        L = np.empty(len(me.loops) * 2); uv.foreach_get("vector", L); L = L.reshape(-1, 2)
        mats = {k: (d / v.strip()).as_posix() for m in d.glob("*.mhmat") for k, v in re.findall(r"^(\w+Texture)\s+(.+)$", m.read_text(errors="ignore"), re.M)}
        out[nombre] = dict(gestos=ges, co=cs, faces=[tuple(p.vertices) for p in me.polygons], uv=[L[p.loop_start:p.loop_start + p.loop_total].copy() for p in me.polygons], w=grupos(ob), tex=mats)
        print("PIEZA", nombre, len(me.vertices), "caras", len(me.polygons), {k: pathlib.Path(v).name for k, v in mats.items()}, flush=True)
        bpy.data.objects.remove(ob, do_unlink=True)
    except Exception as e: print("ERROR", nombre, repr(e)[:300], flush=True)
poner(base, caras[0])
pickle.dump(dict(rasgos=[r[0] for r in RASGOS] if mujer else [], caras=caras, gestos=gestos, labios=labios, piezas=out, borde=borde), open(SAL / (G + ".pkl"), "wb"))
for o in list(bpy.data.objects):
    if o is not base: bpy.data.objects.remove(o, do_unlink=True)
base.modifiers.clear(); bpy.ops.wm.save_as_mainfile(filepath=str(SAL / (G + ".blend")))
print("AJUSTE LISTO", len(out)); assert SOLO or len(out) == len(comun) + len(propio)
