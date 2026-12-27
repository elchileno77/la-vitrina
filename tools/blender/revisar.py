"""Foto de control con Cycles. Uso: blender -b --factory-startup -P revisar.py -- <genero> <salida.png> <vista> <mallas,...>"""
import bpy, sys, math, pathlib
from mathutils import Vector
g, sal, vista, mallas = sys.argv[sys.argv.index("--") + 1:]; R = pathlib.Path(__file__).resolve().parents[2]; I = pathlib.Path.home() / ".cache/la-vitrina-insumos/x"; S = I / "makehuman_system_assets"
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=str((R / "build/prev" if (R / f"build/prev/{g}.glb").exists() else R / "assets/modelos") / f"{g}.glb")); ver = mallas.split(",")
def img(m, f, alfa=False, tinte=None):
    n = m.node_tree; b = next(q for q in n.nodes if q.type == "BSDF_PRINCIPLED"); t = n.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(str(f)); n.links.new(t.outputs[0], b.inputs["Base Color"]); 
    if alfa: n.links.new(t.outputs[1], b.inputs["Alpha"])
    return b
pelo = next((v for v in ver if v.startswith("pelo")), "pelo_x")[5:]; arch = {"largo": "hair/long01/long01", "cola": "hair/ponytail01/ponytail01", "trenza": "hair/braid01/braid01", "ondas": "hair/long01/long01", "mono": "hair/ponytail01/ponytail01", "pixie": "hair/short02/short02", "degradado": "hair/short01/short01", "afro": "hair/afro01/afro", "corto1": "hair/short01/short01", "corto2": "hair/short02/short02", "corto3": "hair/short03/short03", "corto4": "hair/short04/short04", "melena": "hair/bob02/bob02"}
for m in bpy.data.materials:
    b = next(q for q in m.node_tree.nodes if q.type == "BSDF_PRINCIPLED"); b.inputs["Roughness"].default_value = .75
    for l in list(b.inputs["Base Color"].links): m.node_tree.links.remove(l)
    c = {"malla": (.03, .03, .04), "tela": (.35, .06, .10), "camisa_int": (.8, .8, .8), "corbata": (.05, .1, .3), "boton": (.02, .02, .02), "cuero": (.03, .02, .02), "oro": (.8, .55, .2), "lente": (.03, .03, .03)}.get(m.name.split(".")[0])
    if c: b.inputs["Base Color"].default_value = (*c, 1)
    if m.name == "tela":
        n = m.node_tree; u = n.nodes.new("ShaderNodeUVMap"); u.uv_map = "UV2" if False else [l.name for l in next(o for o in bpy.data.objects if o.type == "MESH" and "tela" in [q.name for q in o.data.materials]).data.uv_layers][1]; k = n.nodes.new("ShaderNodeMapping"); k.inputs["Scale"].default_value = (4, 4, 4); t = n.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(str(R / "assets/telas/algodon.png")); n.links.new(u.outputs[0], k.inputs[0]); n.links.new(k.outputs[0], t.inputs[0]); n.links.new(t.outputs[0], b.inputs["Base Color"])
    if m.name == "piel": img(m, next((S / f"skins/young_caucasian_{'fe' if g == 'mujer' else ''}male").glob("*diffuse*.png"))); b.inputs["Roughness"].default_value = .5; b.inputs["Subsurface Weight"].default_value = .08; b.inputs["Subsurface Radius"].default_value = (.01, .004, .002)
    if m.name == "ojos": img(m, S / "eyes/materials/brown_eye.png", True); b.inputs["Roughness"].default_value = .1
    if m.name == "pestana": img(m, S / "eyelashes/eyelashes01/eyelashes01.png", True)
    if m.name == "ceja": img(m, S / f"eyebrows/eyebrow00{'1/eyebrow001' if g == 'mujer' else '2/eyebrow002'}.png", True)
    H = I / "hair01/hair"; otro = {"lob": "toigo_blunt_bob/StrawberryBlondHair.png", "bob": "toigo_blunt_bob/StrawberryBlondHair.png", "chasquilla": "toigo_blunt_bob_with_bangs/AuburnHair.png", "asimetrico": "toigo_inverted_bob/GoldenBlondHair.png", "capas": "faydaen_hair_1/hair.png"}
    if m.name == "pelo" and (pelo in arch or pelo in otro): img(m, H / otro[pelo] if pelo in otro else S / (arch[pelo] + "_diffuse.png"), True); b.inputs["Roughness"].default_value = .45
top = 0
for o in bpy.data.objects:
    if o.type == "MESH": o.hide_render = o.name not in ver; top = max(top, max(v.co.z if False else (o.matrix_world @ v.co).z for v in o.data.vertices)) if o.name == "cabeza" else top
s = bpy.context.scene; s.render.engine = "CYCLES"; s.cycles.samples = 6; s.cycles.use_denoising = True; s.view_settings.view_transform = "AgX"; s.view_settings.look = "AgX - Medium High Contrast"; s.view_settings.exposure = -.35
w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.55, .58, .66, 1); w.node_tree.nodes["Background"].inputs[1].default_value = .6
for e, z, p in ((190, 1.4, (-2, -2.6, 3)), (70, 2.4, (2.6, -2, 1.6)), (130, 1.2, (1.4, 2.6, 2.8))): l = bpy.data.lights.new("l", "AREA"); l.energy = e; l.size = z; o = bpy.data.objects.new("l", l); s.collection.objects.link(o); o.location = p; o.rotation_euler = (Vector((0, 0, 1.2)) - Vector(p)).to_track_quat("-Z", "Y").to_euler()
ang = {"f": 0, "c": 25, "e": 180, "l": 80}[vista[0]]; cara = vista.endswith("cara"); foco = Vector((0, 0, top - .17 if cara else top / 2)); alto = .50 if cara else top * 1.12
cm = bpy.data.cameras.new("c"); cm.type = "PERSP"; cm.lens = 85; cm.sensor_fit = "VERTICAL"; cm.sensor_height = 36; co = bpy.data.objects.new("c", cm); s.collection.objects.link(co); s.camera = co; a = math.radians(ang); d = Vector((math.sin(a), -math.cos(a), .03)); co.location = foco + d * alto * 85 / 36; co.rotation_euler = (foco - co.location).to_track_quat("-Z", "Y").to_euler()
s.render.resolution_x, s.render.resolution_y = (300, 380) if cara else (360, 760); s.render.filepath = sal; bpy.ops.render.render(write_still=True)
