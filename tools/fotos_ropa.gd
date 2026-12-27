extends SceneTree
## Fotografía conjuntos en los dos cuerpos: posando, caminando y de espaldas. Deja build/fotos/ropa_*.png.
## Uso: godot --path . --resolution 450x800 -s tools/fotos_ropa.gd

const CONJUNTOS := [
	[["sirena", "saten"], ["", ""], ["", ""]], [["alfombra", "terciopelo"], ["", ""], ["", ""]], [["baile", "encaje"], ["", ""], ["", ""]], [["coctel", "seda"], ["", ""], ["", ""]],
	[["corse", "encaje"], ["tubo", "saten"], ["", ""]], [["tapado", "terciopelo"], ["pantalon", "terciopelo"], ["", ""]], [["blazer", "saten"], ["tubo", "saten"], ["", ""]], [["top", "lentejuelas"], ["minifalda", "encaje"], ["", ""]],
	[["alfombra", "saten"], ["", ""], ["", ""]], [["gala", "terciopelo"], ["", ""], ["", ""]],
]
const LOOKS := [
	{aros = 2, collar = 2, tiara = 1, pulsera = 1, cartera = 0, pelo = "ondas"}, {aros = 2, collar = 0, tiara = 0, pulsera = 1, cartera = 1, pelo = "mono"}, {aros = 3, collar = 3, tiara = 1, pulsera = 0, cartera = 0, pelo = "largo"},
	{aros = 1, collar = 1, tiara = 0, pulsera = 1, cartera = 1, pelo = "lob", lentes = 3},
]

func _initialize() -> void:
	load("res://src/nucleo/progreso.gd").ruta = "user://fotos_ropa.json"
	var j: Node = load("res://principal.tscn").instantiate()
	root.add_child(j)
	await process_frame
	var P := load("res://src/vistas/persona.gd")
	for g in 1:
		j.ver_modelo(g)
		j.elegir_rasgo("zapatos", 2)
		j._capa.visible = false
		var p: Node3D = j.escena.persona
		p.position = Vector3.ZERO
		for c in CONJUNTOS.size():
			var a: Dictionary = p.aspecto.duplicate()
			a.lentes = 0
			a.merge(LOOKS[c % LOOKS.size()], true)
			a.merge({cara = c * 5, piel = [0, 3, 1, 2][c % 4], color_pelo = [1, 0, 3, 2][c % 4], labios = [2, 3, 8, 1][c % 4]}, true)
			p.arreglar(a)
			p.vestir_todo(CONJUNTOS[c])
			for v in 3:
				p.pose = P.Pose.POSAR if v == 0 else P.Pose.CAMINAR
				p.avance = P.ZANCADA * p._faldon().get("paso", 1.0) * 0.72
				p.rotation.y = [0.0, 0.5, PI * 0.85][v]
				j.escena.encuadrar(Vector3(0, 1.15, 5.2), Vector3(0, 0.98, 0), true)
				await create_timer(0.8 if v == 0 else 0.1).timeout
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://build/fotos/ropa_%d%d%d.png" % [g, c, v])
	DirAccess.remove_absolute("user://fotos_ropa.json")
	quit()
