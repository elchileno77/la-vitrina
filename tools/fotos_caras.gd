extends SceneTree
## Retrato de cada rostro para el camarín: assets/caras.jpg (10 por fila, 128 px).
## Uso: godot --path . --resolution 300x300 -s tools/fotos_caras.gd   (después, --import)

func _initialize() -> void:
	load("res://src/biblioteca.gd").leer()
	var Aspecto := load("res://src/nucleo/aspecto.gd")
	var C := load("res://src/nucleo/caras.gd")
	var P := load("res://src/vistas/persona.gd")
	root.size = Vector2i(300, 300)
	var cam := Camera3D.new()
	cam.fov = 17.0
	root.add_child(cam)
	var amb := WorldEnvironment.new()
	amb.environment = Environment.new()
	amb.environment.background_mode = Environment.BG_COLOR
	amb.environment.background_color = Color("#e9dff0")
	amb.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	amb.environment.ambient_light_color = Color("#fff4ee")
	amb.environment.ambient_light_energy = 0.62
	root.add_child(amb)
	var sol := DirectionalLight3D.new()
	sol.rotation = Vector3(-0.45, 0.45, 0)
	sol.light_energy = 0.55
	root.add_child(sol)
	var n: int = C.RECETAS.size()
	var hoja := Image.create(1280, ceili(n / 10.0) * 128, false, Image.FORMAT_RGB8)
	var p: Node3D
	for i in n:
		var a: Dictionary = Aspecto.iniciales()[0]
		var oscura: bool = C.PIEL[i] == 3
		var pelos: Array = ["ondas", "lob", "largo", "capas", "chasquilla", "ondas", "mono", "bob", "largo", "asimetrico", "ondas", "trenza", "capas"] if not oscura else ["ondas", "afro", "largo", "lob", "mono", "trenza", "bob"]
		a.merge({cara = i, piel = C.PIEL[i], pelo = pelos[i % pelos.size()], labios = [13, 8, 3, 1][i % 4] if oscura else [8, 1, 9, 2, 13][i % 5], volumen = 0, acabado = 1, sombra = [1, 2, 7][i % 3], rubor = 1, delineado = 1, pestanas = 1, cejas = [0, 2, 3][i % 3], ojos = 0 if oscura or i % 2 else [1, 4, 2, 5][i / 2 % 4], color_pelo = [0, 1][i % 2] if oscura else [1, 2, 0, 3, 1, 4, 0, 10][i % 8], mechas = 1 if i % 3 == 0 else 0, color_mechas = 3, aros = [2, 3, 1][i % 3], collar = 0, pulsera = 0}, true)
		if p:
			p.arreglar(a)
		else:
			p = P.new(a)
			root.add_child(p)
			p.vestir_todo([["corse", "terciopelo"], ["", ""], ["", ""]])
			p.rotation.y = 0.12
		p._t = 0.0
		p._parpado = 9.0  # Con los ojos abiertos.
		var y: float = p.alto_cara()
		cam.look_at_from_position(Vector3(0, y - 0.01, 1.25), Vector3(0, y - 0.035, 0))
		for k in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.save_png("res://build/fotos/cara_%02d.png" % i)
		im.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		hoja.blit_rect(im, Rect2i(0, 0, 128, 128), Vector2i(i % 10 * 128, i / 10 * 128))
	hoja.save_jpg("res://assets/caras.jpg", 0.9)
	print("CARAS ", n)
	quit()
