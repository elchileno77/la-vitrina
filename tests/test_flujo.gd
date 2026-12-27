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
	load("res://src/biblioteca.gd").cargados = "user://prueba_biblioteca/"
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
	var botones: Array = j._ui.find_children("*", "Button", true, false)
	ok(botones.size() == 3, "el desfile tiene saltar, acercar y alejar")
	for b: Button in botones:
		ok(j._ui.get_global_rect().encloses(b.get_global_rect()) or j._ui.size == Vector2.ZERO, "botón %s fuera de la pantalla" % b.text)
	j.escena.tomar_camara()
	j.escena.mover_camara(PI, 0.0)
	j._al_final()
	ok(j.estado == j.Estado.DESFILE and j.escena.libre, "con la cámara en mano, el jurado espera")
	j.saltar()
	ok(not j.escena.libre, "al jurado se suelta la cámara")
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


## Todas las opciones del camarín, cada una debe tener su malla.
func _camarin(j: Node) -> void:
	var Aspecto := load("res://src/nucleo/aspecto.gd")
	var Progreso := load("res://src/nucleo/progreso.gd")
	j.ir_camarin()
	ok(j.estado == j.Estado.CAMARIN, "abre el camarín")
	for g in 1:
		for p in j.CAMARIN.size():
			j.ver_pestana(p)
			for rasgo: String in j.CAMARIN[p][2]:
				for o: Array in j._opciones(rasgo, Progreso.modelos[0]):
					j.elegir_rasgo(rasgo, o[0])
					var persona: Node3D = j.escena.persona
					ok(persona.aspecto[rasgo] == o[0], "se aplica %s %s" % [rasgo, o[0]])
					var ver: Array = persona._mallas.keys().filter(func(n: String) -> bool: return persona._mallas[n].visible)
					var ceja: Vector4 = persona._piel.get_shader_parameter("ceja")  # Van pintadas en la piel.
					ok(ceja[persona.aspecto.cejas] > 0.5 and absf(ceja.x + ceja.y + ceja.z + ceja.w - ceja[persona.aspecto.cejas]) < 0.01, "una ceja a la vista")
					for inicio: String in ["pelo_", "pestana", "zapato"]:
						var espera := 0 if inicio == "pelo_" and persona.aspecto.pelo == Aspecto.SIN_PELO else 1
						ok(ver.filter(func(n: String) -> bool: return n.begins_with(inicio)).size() == espera, "%d %s a la vista" % [espera, inicio])
	_biblioteca(j)
	_personajes(j)
	for i in 30:
		j.al_azar()
	ok(Aspecto.pelos[j.escena.persona.aspecto.genero].has(j.escena.persona.aspecto.pelo), "al azar da un peinado válido")
	j._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(j.estado == j.Estado.PORTADA, "atrás sale del camarín")


func _zip(ruta: String, partes: Dictionary) -> void:
	var z := ZIPPacker.new()
	z.open(ruta)
	for n: String in partes:
		z.start_file(n)
		z.write_file(partes[n] if partes[n] is PackedByteArray else String(partes[n]).to_utf8_buffer())
		z.close_file()
	z.close()


## Cargar, usar y eliminar paquetes; y que uno dañado no entre ni rompa nada.
func _biblioteca(j: Node) -> void:
	var B := load("res://src/biblioteca.gd")
	var Progreso := load("res://src/nucleo/progreso.gd")
	var z := ZIPReader.new()
	z.open("res://biblioteca/ondas.zip")
	var ficha: Dictionary = JSON.parse_string(z.read_file("ficha.json").get_string_from_utf8())
	var glb := z.read_file("mujer.glb")
	var png := z.read_file("hebras.png")
	z.close()
	ficha.id = "mi_corte"
	ficha.nombre = "Mi corte"
	var t := "user://prueba_paquete_"
	_zip(t + "corte.zip", {"ficha.json": JSON.stringify(ficha), "mujer.glb": glb, "hebras.png": png})
	_zip(t + "labios.zip", {"ficha.json": JSON.stringify({id = "neon", nombre = "Neón", tipo = "colores", rasgo = "labios", licencia = "propia", colores = ["#ff2bd6e0"]})})
	_zip(t + "malla_mala.zip", {"ficha.json": JSON.stringify(ficha.merged({id = "malo"}, true)), "mujer.glb": "basura", "hebras.png": png})
	_zip(t + "ruta_mala.zip", {"ficha.json": JSON.stringify(ficha.merged({id = "../../x"}, true)), "mujer.glb": glb, "hebras.png": png})
	_zip(t + "sin_ficha.zip", {"hola.txt": "hola"})
	_zip(t + "repetido.zip", {"ficha.json": JSON.stringify(ficha.merged({id = "ondas"}, true)), "mujer.glb": glb, "hebras.png": png})
	var f := FileAccess.open(t + "falso.zip", FileAccess.WRITE)
	f.store_string("no soy un zip")
	f.close()
	var antes: int = B.fichas.size()
	j.cargar_paquetes(PackedStringArray([t + "corte.zip", t + "labios.zip"]))
	ok(B.fichas.size() == antes + 2, "carga dos paquetes de una vez")
	j.elegir_rasgo("pelo", "mi_corte")
	j.elegir_rasgo("labios", "#ff2bd6e0")
	ok(j.escena.persona._mallas.has("pelo_mi_corte") and Progreso.modelos[j._modelo].labios == "#ff2bd6e0", "se pueden usar")
	Progreso.cargar()
	B.leer()
	ok(Progreso.modelos[j._modelo].pelo == "mi_corte", "siguen al volver a abrir el juego")
	for malo: String in ["malla_mala", "ruta_mala", "sin_ficha", "repetido", "falso"]:
		ok(B.instalar(t + malo + ".zip") != "", "rechaza %s" % malo)
	ok(B.fichas.size() == antes + 2, "los dañados no entran")
	j.eliminar_paquete("mi_corte")
	j.eliminar_paquete("neon")
	ok(Progreso.modelos[j._modelo].pelo != "mi_corte" and Progreso.modelos[j._modelo].labios is not String, "al eliminar se usa otro")
	ok(DirAccess.get_files_at(B.cargados).is_empty(), "el archivo se borra")
	j.ver_modelo(j._modelo)
	for id: String in B.fichas.keys():
		j.eliminar_paquete(id)
	ok(Progreso.modelos[j._modelo].pelo == "rapado", "sin ningún corte también funciona")
	j.ver_modelo(j._modelo)
	j.reponer_paquetes()
	ok(B.fichas.size() == antes, "reponer trae de vuelta los del juego")
	for n: String in ["corte", "labios", "malla_mala", "ruta_mala", "sin_ficha", "repetido", "falso"]:
		DirAccess.remove_absolute(t + n + ".zip")
	DirAccess.remove_absolute(B.cargados)


func _personajes(j: Node) -> void:
	var Progreso := load("res://src/nucleo/progreso.gd")
	j.ver_modelo(0)
	j.elegir_rasgo("cara", 2)
	j.ir_guardar()
	var campo: LineEdit = j.find_child("nombre", true, false) if j.find_child("nombre", true, false) else j._ui.find_children("nombre", "LineEdit", true, false)[0]
	campo.text = "Antonia"
	j.guardar_personaje(campo, false)
	ok(Progreso.personajes.size() == 1 and not Progreso.personajes[0].listo, "guarda un borrador")
	j.ver_modelo(0)
	j.elegir_rasgo("cara", 3)
	Progreso.guardar_personaje(0, "Antonia", true)
	ok(Progreso.personajes.size() == 1 and Progreso.personajes[0].listo and Progreso.personajes[0].aspecto.cara == 3, "terminarlo actualiza el mismo")
	j.elegir_rasgo("cara", 0)
	Progreso.cargar()
	load("res://src/biblioteca.gd").leer()
	j.abrir_personaje(Progreso.personajes[0].id)
	ok(j.escena.persona.aspecto.cara == 3, "se recupera después de cerrar")
	j.girar_entero()
	j.alternar_entero()
	j.borrar_personaje(Progreso.personajes[0].id)
	ok(Progreso.personajes.is_empty() and Progreso.abiertos[0] == "", "se elimina")
	j.ver_modelo(0)
