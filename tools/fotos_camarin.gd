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
	j.ver_pestana(1)
	await _foto("m2")
	j.ver_modelo(2)
	j.ver_pestana(2)
	await _foto("m3")
	j.ver_pestana(3)
	j.elegir_rasgo("unas", 2)
	j.elegir_rasgo("aros", 1)
	await _foto("manos")
	j.ver_pestana(5)
	await _foto("cuerpo")
	# Todas las prendas, de cuerpo entero y sin interfaz.
	j._ui.visible = false
	j.escena._iluminar(false)
	var i := 0
	for ropa: Array in [["polera", "short", "sombrero"], ["blusa", "falda", "boina"], ["abrigo", "pantalon", "bufanda"], ["chaqueta", "campana", "capa"]]:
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
