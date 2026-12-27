"""Fila de caras para afinar CARAS de ajustar.py. Uso: como ajustar.py, -- <genero> <salida.png>"""
import bpy, sys, pathlib, math
import numpy as np
G, FOTO = sys.argv[sys.argv.index("--") + 1:]; X = pathlib.Path.home() / ".cache/la-vitrina-insumos/x/makehuman_system_assets"
f = pathlib.Path(__file__).resolve().parent / "ajustar.py"; src = f.read_text().split("for o in list(bpy.data.objects)")[0]; sys.argv = ["x", "--", G, str(X.parent.parent), "/tmp"]; exec(src)
for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
m = bpy.data.materials.new("p"); m.use_nodes = True; n = m.node_tree; b = n.nodes["Principled BSDF"]; b.inputs["Roughness"].default_value = .6; t = n.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(str(next((X / "makehuman_system_assets" / f"skins/young_caucasian_{'fe' if G == 'mujer' else ''}male").glob("*diffuse*.png")))); n.links.new(t.outputs[0], b.inputs[0])
S_ = bpy.context.scene
for i, (r, e) in enumerate([(dict(asian=0., caucasian=1., african=0.), {})] + CARAS):
    h = humano(r, e, True); c = coords(h); q = (c[:13380, 2] > c[:13380, 2].max() - .23) & (np.abs(c[:13380, 0]) < .1); mz = (c[:13380][q].max(0) + c[:13380][q].min(0)) / 2
    fa = [p.vertices[:] for p in h.data.polygons if p.vertices[0] < 13380 and min(c[v][2] for v in p.vertices) > mz[2] - .22]; h.location = (i * .23 - mz[0], -mz[1], -mz[2]); h.data.materials.clear(); h.data.materials.append(m); h.rotation_euler = (0, 0, 0)
    bm = __import__("bmesh").new(); bm.from_mesh(h.data); __import__("bmesh").ops.delete(bm, geom=[v for v in bm.verts if v.index >= 13380 and not 14598 <= v.index <= 14741 or v.co.z < mz[2] - .2], context="VERTS"); bm.to_mesh(h.data); h.modifiers.clear(); h.modifiers.new("s", "SUBSURF").render_levels = 1
    for p in h.data.polygons: p.use_smooth = True
w = bpy.data.worlds.new("w"); S_.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.4, .42, .48, 1)
for e, p in ((9, (-.6, -1.2, .8)), (3, (1.8, -1., .2))): l = bpy.data.lights.new("l", "AREA"); l.energy = e; l.size = .5; o = bpy.data.objects.new("l", l); S_.collection.objects.link(o); o.location = p; o.rotation_euler = (__import__("mathutils").Vector((.45, 0, 0)) - __import__("mathutils").Vector(p)).to_track_quat("-Z", "Y").to_euler()
cm = bpy.data.cameras.new("c"); cm.type = "ORTHO"; cm.ortho_scale = 1.16; o = bpy.data.objects.new("c", cm); S_.collection.objects.link(o); o.location = (.46, -3, 0); o.rotation_euler = (math.pi / 2, 0, 0); S_.camera = o
S_.render.engine = "CYCLES"; S_.cycles.samples = 12; S_.cycles.use_denoising = True; S_.render.resolution_x, S_.render.resolution_y = 1300, 330; S_.view_settings.view_transform = "Standard"; S_.render.filepath = FOTO; bpy.ops.render.render(write_still=True)
