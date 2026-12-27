extends SceneTree
## Juega un encargo de punta a punta con toques reales y, si hay ventana, guarda fotos en build/fotos.
## Uso: godot --path . -s tools/recorrido.gd -- [nivel]   (con --headless sirve de prueba de humo)

const Reglas = preload("res://src/nucleo/reglas.gd")
var fallas := 0
var juego: Node
var _foto := 0
var _ver := DisplayServer.get_name() != "headless"


func _initialize() -> void:
	_jugar.call_deferred()


func ok(c: bool, que: String) -> void:
	if not c:
		fallas += 1
		printerr("FALLA: ", que)


func espera(s: float) -> void:
	await create_timer(s).timeout


func foto(nombre: String) -> void:
	if _ver:
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/fotos/%02d_%s.png" % [_foto, nombre])
		_foto += 1


## Toca el centro del botón que contiene ese texto.
func tocar(texto: String) -> void:
	await process_frame
	await process_frame
	for b: Button in juego.find_children("*", "Button", true, false):
		var t := b.text
		for l: Label in b.find_children("*", "Label", true, false):
			t += "|" + l.text
		if b.is_visible_in_tree() and not b.disabled and texto in t.split("|"):
			var r := b.get_global_rect()
			ok(Rect2(Vector2.ZERO, juego._ui.size).encloses(r), "«%s» queda dentro de la pantalla: %s" % [texto, r])
			await boton(r.get_center(), true)
			await boton(r.get_center(), false)
			await process_frame
			return
	ok(false, "no está el botón «%s»" % texto)


func boton(p: Vector2, baja: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = baja
	e.position = p
	root.push_input(e, true)
	await process_frame


func _jugar() -> void:
	DirAccess.make_dir_recursive_absolute("res://build/fotos")
	var Progreso := load("res://src/nucleo/progreso.gd")
	Progreso.ruta = "user://recorrido_%d.json" % OS.get_process_id()
	if FileAccess.file_exists(Progreso.ruta):
		DirAccess.remove_absolute(Progreso.ruta)
	juego = load("res://principal.tscn").instantiate()
	root.add_child(juego)
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) - 1 if not args.is_empty() else 0
	await espera(0.6)
	await foto("portada")
	await tocar("Encargos")
	await foto("encargos")
	await tocar("Volver")
	if n == 0:
		await tocar("Jugar · Encargo 1")
	else:
		juego.abrir(n)
	await espera(0.4)
	await foto("encargo")
	await tocar("Al taller")
	await foto("taller")
	for s: Array in juego.niveles[n].solucion:
		if s[0] == "":
			continue  # El vestido ya cubre lo de abajo.
		await tocar(Reglas.PRENDAS[s[0]].nombre)
		await tocar(Reglas.TELAS[s[1]].nombre)
		await espera(0.35)
		await foto("prueba_" + s[0])
		await tocar("Cortar")
		await _cortar(s[0])
	ok(juego.partida.completa() and juego.partida.estrellas() == 3, "el atuendo queda completo con tres estrellas")
	await espera(0.4)
	await foto("listo")
	await tocar("¡A la pasarela!")
	for i in 14:
		await espera(1.1)
		if juego.estado != juego.Estado.DESFILE:
			break
		await foto("desfile%d" % i)
	await espera(4.0)
	ok(juego.estado == juego.Estado.RESULTADO, "llega al resultado")
	ok(Progreso.estrellas.size() == (1 if n == 0 else 0), "guarda el avance")
	await foto("resultado")
	await tocar("Siguiente" if n < juego.niveles.size() - 1 else "Portada")
	ok(juego.estado == (juego.Estado.ENCARGO if n < juego.niveles.size() - 1 else juego.Estado.PORTADA), "sigue al próximo encargo")
	juego.ir_portada()
	await espera(0.3)
	if FileAccess.file_exists(Progreso.ruta):
		DirAccess.remove_absolute(Progreso.ruta)
	juego.queue_free()
	await process_frame
	print("Recorrido: ", "OK" if fallas == 0 else "%d fallas" % fallas)
	quit(mini(fallas, 1))


func _cortar(nombre: String) -> void:
	await process_frame
	var c: RefCounted = juego.mesa.corte
	var antes: Vector2 = c.camino[0]
	await boton(antes, true)
	for i in range(4, c.camino.size() + 4, 4):
		var q: Vector2 = c.camino[mini(i, c.camino.size() - 1)]
		var e := InputEventMouseMotion.new()
		e.position = q
		e.relative = q - antes
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(e, true)
		antes = q
		if i % 24 == 0:
			await process_frame
		if i == c.camino.size() / 8 * 4:
			await foto("corte_" + nombre)
	await boton(antes, false)
	ok(c.listo(), "el corte termina")
	await espera(0.7)
	await foto("cortado_" + nombre)
	await espera(1.1)
