extends SceneTree
## Un ciclo de caminata de lado y de frente, para revisarlo cuadro a cuadro. Deja build/fotos/paso_*.png.
## Uso: godot --path . --resolution 450x800 -s tools/fotos_caminata.gd


func _initialize() -> void:
	load("res://src/nucleo/progreso.gd").ruta = "user://fotos_caminata.json"
	var j: Node = load("res://principal.tscn").instantiate()
	root.add_child(j)
	await process_frame
	j._capa.visible = false
	var P := load("res://src/vistas/persona.gd")
	var ropa := [["polera", "retazo"], ["pantalon", "mezclilla"], ["", ""]]
	for r in 3:
		j.ver_modelo([0, 0, 1][r])
		j._capa.visible = false
		var p: Node3D = j.escena.persona
		p.vestir_todo([ropa[0], ["falda", "mezclilla"] if r == 1 else ropa[1], ropa[2]])
		p.pose = P.Pose.CAMINAR
		p.position = Vector3.ZERO
		p.rotation = Vector3.ZERO
		for lado in 2:
			j.escena.encuadrar(Vector3(-4.6, 1.0, 0) if lado == 0 else Vector3(0.6, 1.1, 4.6), Vector3(0, 0.95, 0), true)
			for i in 8:
				p.avance = P.ZANCADA * (0.62 if r == 1 else 1.0) * (i / 8.0 + 0.70)
				for k in 3:
					await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://build/fotos/paso_%d%d%d.png" % [r, lado, i])
	DirAccess.remove_absolute("user://fotos_caminata.json")
	quit()
