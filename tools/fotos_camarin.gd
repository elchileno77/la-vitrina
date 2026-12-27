extends SceneTree
## Recorre el camarín y guarda fotos en build/fotos. Uso: godot --path . --resolution 450x800 -s tools/fotos_camarin.gd

func _initialize() -> void:
	_sacar.call_deferred()


func _foto(nombre: String) -> void:
	await create_timer(1.6).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/fotos/cam_%s.png" % nombre)


func _sacar() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/fotos")
	load("res://src/nucleo/progreso.gd").ruta = "user://fotos_camarin.json"
	var j: Node = load("res://principal.tscn").instantiate()
	root.add_child(j)
	await _foto("portada")
	j.ir_camarin()
	await _foto("m1")
	j.ver_modelo(1)
	j.ver_pestana(4)
	await _foto("m2")
	j.ver_modelo(2)
	j.ver_pestana(2)
	await _foto("m3")
	j.ver_pestana(5)
	j.elegir_rasgo("unas", 2)
	j.elegir_rasgo("aros", 1)
	await _foto("manos")
	j.ver_pestana(7)
	await _foto("cuerpo")
	j.ver_modelo(0)
	j.alternar_entero()
	j.escena.persona.rotation.y = PI * 0.8
	await _foto("entero")
	j.ir_guardar()
	await _foto("guardar")
	var P0 := load("res://src/nucleo/progreso.gd")
	P0.guardar_personaje(0, "Antonia", true)
	P0.guardar_personaje(1, "Mateo", false)
	j.ir_personajes()
	await _foto("personajes")
	j.ir_biblioteca()
	await _foto("biblioteca")
	# Peinados con distintos colores y mechas.
	j.ver_modelo(0)
	j.ver_pestana(3)
	var n := 0
	for p: String in ["ondas", "largo", "lob", "bob", "asimetrico", "chasquilla", "capas", "pixie", "mono", "cola", "trenza", "afro"]:
		for r: Array in [["pelo", p], ["cara", n % 4], ["color_pelo", [1, 0, 12, 2, 9, 0, 3, 10, 11, 5, 4, 1][n]], ["mechas", [1, 0, 3, 2, 0, 0, 1, 0, 0, 2, 1, 0][n]], ["color_mechas", [4, 0, 9, 4, 0, 0, 9, 0, 0, 4, 12, 0][n]], ["labios", n + 1], ["volumen", n % 3], ["acabado", n % 3]]:
			j.elegir_rasgo(r[0], r[1])
		await _foto("pelo%d" % n)
		n += 1
	j.elegir_rasgo("unas", 2)
	j.ver_pestana(5)
	await _foto("manos")
	j.elegir_rasgo("genero", 1)
	await _foto("manos_h")
	j.elegir_rasgo("genero", 0)
	j.avisar_version("9.0.0", "")
	j.ir_portada()
	await _foto("aviso")
	j.ir_camarin()
	# Todas las prendas, de cuerpo entero y sin interfaz.
	j._ui.visible = false
	j.escena._iluminar(false)
	var i := 0
	for ropa: Array in [["polera", "short", "sombrero"], ["blusa", "falda", "boina"], ["abrigo", "pantalon", "bufanda"], ["chaqueta", "campana", "capa"], ["vestido", "", "sombrero"], ["gala", "", "capa"], ["top", "minifalda", "boina"], ["blazer", "pantalon", "sombrero"]]:
		for m in 2:
			var P := load("res://src/nucleo/progreso.gd")
			j.escena.poner(P.modelos[m], [[ropa[0], "algodon"], [ropa[1], "mezclilla"], [ropa[2], "lana"]])
			j.escena.persona.pose = [2, 0, 1, 2][i / 2]
			j.escena.persona.rotation.y = 0.45 if i % 4 < 2 else -0.4
			j.escena.encuadrar(Vector3(0, 1.05, 4.3), Vector3(0, 0.95, 0), true)
			await _foto("ropa%d" % i)
			i += 1
	j.queue_free()
	await process_frame
	DirAccess.remove_absolute("user://fotos_camarin.json")
	quit()
