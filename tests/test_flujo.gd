extends SceneTree
## Perder, corregir, cancelar el corte y volver atrás. Uso: godot --headless --path . -s tests/test_flujo.gd

const Reglas = preload("res://src/nucleo/reglas.gd")
var fallas := 0


func ok(c: bool, que: String) -> void:
	if not c:
		fallas += 1
		printerr("FALLA: ", que)


func _initialize() -> void:
	_probar.call_deferred()


func _probar() -> void:
	var Progreso := load("res://src/nucleo/progreso.gd")
	Progreso.ruta = "user://prueba_flujo.json"
	if FileAccess.file_exists(Progreso.ruta):
		DirAccess.remove_absolute(Progreso.ruta)
	var j: Node = load("res://principal.tscn").instantiate()
	root.add_child(j)
	await process_frame
	j.abrir(19)
	j.ir_taller()
	j.cortar()
	ok(j.estado == j.Estado.TALLER, "sin prenda no se corta")
	j.elegir_prenda(j.partida.nivel.prendas[0][0])
	j.cortar()
	ok(j.estado == j.Estado.CORTE and j.mesa.visible, "abre la mesa")
	j._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(j.estado == j.Estado.TALLER and not j.mesa.visible, "atrás cancela el corte")
	ok(j.partida.historial.is_empty(), "cancelar no gasta tela")
	j.elegir_parte(1)
	ok(j.escena.persona.puesto[0] == "", "cambiar de parte quita la prenda en prueba")
	for i in 3:
		j.elegir_parte(i)
		j.elegir_prenda(j.partida.nivel.prendas[i][0])
		j.elegir_tela("retazo")
		j.cortar()
		j._cortado(10)
	ok(j.partida.completa() and not j.partida.gana(), "puros retazos mal cortados no ganan")
	j.desfilar()
	j.saltar()
	ok(j.estado == j.Estado.RESULTADO and Progreso.estrellas.is_empty(), "perder no guarda avance")
	j.corregir()
	ok(j.estado == j.Estado.TALLER and j.partida.historial.size() == 2 and j.parte == 2, "corregir descose la última pieza")
	ok(j.escena.persona.position == Vector3.ZERO, "la persona vuelve al taller")
	j._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(j.estado == j.Estado.PORTADA, "atrás vuelve a la portada")
	for ropa: String in Reglas.PRENDAS:
		for t: String in Reglas.TELAS:
			j.escena.persona.vestir(Reglas.PRENDAS[ropa].parte, ropa, t)
	_camarin(j)
	j.queue_free()
	await process_frame
	print("Flujo: ", "OK" if fallas == 0 else "%d fallas" % fallas)
	quit(mini(fallas, 1))


## Todas las opciones del camarín, en mujer y hombre: cada una debe tener su malla.
func _camarin(j: Node) -> void:
	var Aspecto := load("res://src/nucleo/aspecto.gd")
	var Progreso := load("res://src/nucleo/progreso.gd")
	j.ir_camarin()
	ok(j.estado == j.Estado.CAMARIN, "abre el camarín")
	for g in 2:
		j.elegir_rasgo("genero", g)
		for p in j.CAMARIN.size():
			j.ver_pestana(p)
			for rasgo: String in j.CAMARIN[p][2]:
				if rasgo == "genero":
					continue
				for o: Array in j._opciones(rasgo, Progreso.modelos[0]):
					j.elegir_rasgo(rasgo, o[0])
					var persona: Node3D = j.escena.persona
					ok(persona.aspecto[rasgo] == o[0], "se aplica %s %s" % [rasgo, o[0]])
					var ver: Array = persona._mallas.keys().filter(func(n: String) -> bool: return persona._mallas[n].visible)
					for inicio: String in ["pelo_", "ceja", "pestana", "zapato"]:
						ok(ver.filter(func(n: String) -> bool: return n.begins_with(inicio)).size() == 1, "un solo %s a la vista" % inicio)
	for i in 30:
		j.al_azar()
	ok(Aspecto.PELOS[j.escena.persona.aspecto.genero].has(j.escena.persona.aspecto.pelo), "al azar da un peinado válido")
	j._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(j.estado == j.Estado.PORTADA, "atrás sale del camarín")
