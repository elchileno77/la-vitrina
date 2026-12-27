extends SceneTree
## Mide cuadros por segundo del desfile en ventana, sin sincronía vertical. Uso: godot --path . -s tools/medir.gd

func _initialize() -> void:
	_medir.call_deferred()


func _medir() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var t0 := Time.get_ticks_msec()
	load("res://src/nucleo/progreso.gd").ruta = "user://medir.json"
	var j: Node = load("res://principal.tscn").instantiate()
	var t1 := Time.get_ticks_msec()
	root.add_child(j)
	var t2 := Time.get_ticks_msec()
	await process_frame
	await process_frame
	print("Carga: escena %d ms, armado %d ms, primer cuadro %d ms" % [t1 - t0, t2 - t1, Time.get_ticks_msec() - t2])
	t2 = Time.get_ticks_msec()
	j.abrir(2)
	for s: Array in j.niveles[2].solucion:
		if s[0] != "":
			j.partida.coser(s[0], s[1], 60)
	j.escena.persona.vestir_todo(j.niveles[2].solucion)
	j.desfilar()
	for i in 3:  # El primer cuadro compila sombreadores: se informa aparte.
		await process_frame
	print("Entrar al desfile: %d ms" % (Time.get_ticks_msec() - t2))
	var t := PackedFloat32Array()
	var ini := Time.get_ticks_usec()
	var antes := ini
	while Time.get_ticks_usec() - ini < 5000000:
		await process_frame
		var a := Time.get_ticks_usec()
		t.append((a - antes) / 1000.0)
		antes = a
	t.sort()
	print("Desfile: %.0f FPS medios, percentil 95 %.1f ms, %d llamadas, %d triángulos" % [t.size() / 5.0, t[int(t.size() * 0.95)], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	quit()
