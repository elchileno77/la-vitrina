extends Node
## Une la sala 3D, la interfaz y la partida. Los métodos públicos son los mismos que usan los botones.

const Reglas = preload("res://src/nucleo/reglas.gd")
const Partida = preload("res://src/nucleo/partida.gd")
const Progreso = preload("res://src/nucleo/progreso.gd")
const Escena = preload("escena.gd")
const Persona = preload("persona.gd")
const Aspecto = preload("res://src/nucleo/aspecto.gd")
const Biblioteca = preload("res://src/biblioteca.gd")
const Novedades = preload("res://src/novedades.gd")
const Mesa = preload("mesa.gd")
const Rasgo = preload("rasgo.gd")
const Sonido = preload("sonido.gd")
const UI = preload("ui.gd")
enum Estado { PORTADA, CAMARIN, GUARDAR, PERSONAJES, BIBLIOTECA, NIVELES, ENCARGO, TALLER, CORTE, DESFILE, RESULTADO }

var estado := Estado.PORTADA
var niveles: Array = []
var actual := 0
var partida: Partida
var parte := 0
var prenda := ""
var tela := ""
var escena := Escena.new()
var mesa := Mesa.new()
var sonido := Sonido.new()
var _capa := CanvasLayer.new()
var _ui := Control.new()
var _desfile: Tween


func _ready() -> void:
	Progreso.cargar()
	Biblioteca.leer()
	niveles = JSON.parse_string(FileAccess.get_file_as_string("res://niveles.json"))
	add_child(escena)
	add_child(sonido)
	add_child(_capa)
	sonido.activo = Progreso.sonido
	var tema := UI.tema()
	for c: Control in [_ui, mesa]:
		c.theme = tema
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_capa.add_child(c)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mesa.cortado.connect(_cortado)
	mesa.chasquido.connect(func() -> void: sonido.tocar("tijera", randf_range(0.9, 1.15)))
	ir_portada()
	var novedades := Novedades.new()
	add_child(novedades)
	novedades.hay_nueva.connect(avisar_version)
	novedades.consultar()


func avisar_version(version: String, enlace: String) -> void:
	_nueva = {version = version, enlace = enlace}
	if estado == Estado.PORTADA:
		ir_portada()


func _notification(que: int) -> void:
	if que == NOTIFICATION_WM_GO_BACK_REQUEST:
		match estado:
			Estado.PORTADA:
				get_tree().quit()
			Estado.CORTE:
				cancelar_corte()
			Estado.BIBLIOTECA, Estado.GUARDAR, Estado.PERSONAJES:
				ver_modelo(_modelo)
			_:
				ir_portada()


# --- Portada y niveles ---

func ir_portada() -> void:
	_cambiar(Estado.PORTADA)
	sonido.musica("taller")
	escena.portada(Progreso.modelos, Progreso.vitrina)
	_ui.add_child(UI.velo(560))
	var arriba := _bloque(0.0, 0.0, 54, 300)
	arriba.add_theme_constant_override("separation", 2)
	arriba.alignment = BoxContainer.ALIGNMENT_BEGIN
	arriba.add_child(UI.titulo("La Vitrina", 124, UI.CREMA, 2))
	arriba.add_child(UI.titulo("CORTA · COSE · DESFILA", 26, UI.ORO.lerp(UI.CREMA, 0.35), 7))
	if not _nueva.is_empty():
		arriba.add_child(_ancho(UI.boton_fino("Actualizar a la %s" % _nueva.version, true, func() -> void: OS.shell_open(_nueva.enlace), 24), 340, 62))
	var abajo := _bloque(1.0, 1.0, -290, -54)
	abajo.add_theme_constant_override("separation", 22)
	abajo.add_child(_ancho(UI.boton_fino("Jugar · Encargo %d" % (_siguiente() + 1), true, func() -> void: _clic(abrir.bind(_siguiente())), 40), 480, 108))
	var f := UI.fila(14)
	f.add_child(_ancho(UI.boton_fino("Encargos", false, func() -> void: _clic(ir_niveles)), 212, 80))
	f.add_child(_ancho(UI.boton_fino("Camarín", false, func() -> void: _clic(ir_camarin)), 212, 80))
	f.add_child(_ancho(UI.boton_fino("Sonido: sí" if Progreso.sonido else "Sonido: no", false, alternar_sonido), 212, 80))
	abajo.add_child(f)


func alternar_sonido() -> void:
	Progreso.sonido = not Progreso.sonido
	Progreso.guardar()
	sonido.activar(Progreso.sonido)
	ir_portada()


func ir_niveles() -> void:
	_cambiar(Estado.NIVELES)
	_velo()
	var c := _bloque(0.0, 1.0, 60, -40)
	c.add_child(UI.texto("Encargos", 60, UI.CREMA, 16))
	var g := GridContainer.new()
	g.columns = 4
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	for n in niveles.size():
		var abierto := n <= Progreso.estrellas.size()
		var v := UI.fila(2, true)
		v.add_child(UI.texto(str(n + 1), 44))
		if n < Progreso.estrellas.size():
			v.add_child(UI.estrellas(Progreso.estrellas[n], 30))
		elif not abierto:
			v.add_child(UI.texto("cerrado", 20))
		g.add_child(_ancho(UI.tarjeta(v, n == _siguiente(), func() -> void: _clic(abrir.bind(n)), abierto), 150, 140))
		(g.get_child(-1) as Control).mouse_filter = Control.MOUSE_FILTER_PASS
	var filas := _lista(c)
	filas.add_child(g)
	c.add_child(_ancho(UI.boton("Volver", UI.CREMA, func() -> void: _clic(ir_portada)), 260, 84))
	# Baja hasta el encargo que toca.
	_rollo = maxi(0, (_siguiente() / 4 - 4) * 154)
	_guardar_rollo(filas, true)


func _siguiente() -> int:
	return mini(Progreso.estrellas.size(), niveles.size() - 1)


# --- Camarín ---

## Por pestaña: nombre, zona que mira la cámara y rasgos que se eligen.
const CAMARIN := [
	["Rostro", 0, ["cara", "piel", "rubor"]],
	["Formas", 0, ["forma_pomulos", "forma_menton", "forma_nariz", "forma_cejas"]],
	["Ojos", 0, ["forma_ojos", "ojos", "sombra", "delineado", "pestanas", "cejas"]],
	["Labios", 0, ["forma_boca", "labios", "acabado", "volumen"]],
	["Peinado", 0, ["pelo"]],
	["Color", 0, ["color_pelo", "mechas", "color_mechas"]],
	["Manos", 2, ["unas", "guantes"]],
	["Joyas", 0, ["aros", "collar", "tiara", "pulsera", "cartera", "lentes"]],
	["Zapatos", 1, ["zapatos"]],
]
const TITULOS := {cara = "Cara", piel = "Piel", ojos = "Color", forma_ojos = "Forma", forma_nariz = "Nariz", forma_boca = "Forma", forma_pomulos = "Pómulos", forma_menton = "Mentón", forma_cejas = "Cejas", pelo = "Peinado", color_pelo = "Color base", mechas = "Mechas", color_mechas = "Color de mechas", acabado = "Acabado", volumen = "Volumen", cejas = "Cejas", labios = "Color", sombra = "Sombra de ojos", rubor = "Rubor", delineado = "Delineador", pestanas = "Pestañas", unas = "Uñas", guantes = "Guantes", lentes = "Lentes", aros = "Aros", collar = "Collar", tiara = "Tiara", pulsera = "Pulsera", cartera = "Cartera", zapatos = "Zapatos"}
var _modelo := 0
var _pestana := 0
var _nueva := {}  ## {version, enlace} si hay una versión publicada más nueva.
var _entero := false
var _vuelta: Tween


func ir_camarin() -> void:
	_modelo = 0
	_pestana = 0
	ver_modelo(0)


func ver_modelo(m: int) -> void:
	_modelo = m
	escena.poner(Progreso.modelos[m], [["polera", "algodon"], ["pantalon", "mezclilla"], ["", ""]])
	_pintar_camarin()


## Una vuelta completa, para ver el corte y la ropa por detrás.
func girar_entero() -> void:
	if _vuelta:
		_vuelta.kill()
	var p := escena.persona
	_vuelta = p.create_tween()
	_vuelta.tween_property(p, "rotation:y", p.rotation.y + TAU, 5.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func alternar_entero() -> void:
	_entero = not _entero
	_pintar_camarin()


func ver_pestana(p: int) -> void:
	_pestana = p
	_entero = false
	_pintar_camarin()


func elegir_rasgo(rasgo: String, valor: Variant) -> void:
	var a: Dictionary = Progreso.modelos[_modelo].duplicate()
	a[rasgo] = valor
	_guardar_aspecto(a)


func al_azar() -> void:
	_guardar_aspecto(Aspecto.al_azar(_modelo))


func _guardar_aspecto(a: Dictionary) -> void:
	Progreso.modelos[_modelo] = Aspecto.sanar(a, _modelo)
	Progreso.guardar()
	escena.persona.arreglar(Progreso.modelos[_modelo])
	_pintar_camarin()


func _pintar_camarin() -> void:
	_cambiar(Estado.CAMARIN)
	escena.camarin(3 if _entero else CAMARIN[_pestana][1])
	_botones_lupa(330)
	var arriba := _bloque(0.0, 0.0, 30, 190)
	var abierto := Progreso.personaje(Progreso.abiertos[_modelo])
	arriba.add_child(UI.texto("Camarín" if abierto.is_empty() else abierto.nombre, 48, UI.CREMA, 16))
	var fm := UI.fila(10)
	for m in 3:
		fm.add_child(_ancho(UI.boton("Modelo %d" % (m + 1), UI.ORO if m == _modelo else UI.CREMA, func() -> void: _clic(ver_modelo.bind(m)), 26), 200, 68))
	arriba.add_child(fm)
	var lado := UI.fila(10, true)
	lado.anchor_left = 1.0
	lado.anchor_right = 1.0
	lado.offset_left = -176
	lado.offset_right = -16
	lado.offset_top = 210
	for b: Array in [["Girar 360°", girar_entero], ["De cerca" if _entero else "Entero", alternar_entero], ["Guardar", ir_guardar], ["Mis modelos", ir_personajes]]:
		lado.add_child(_ancho(UI.boton(b[0], UI.CREMA, func() -> void: _clic(b[1]), 22), 160, 62))
	_ui.add_child(lado)
	var c := _panel(1.0, -590, -14)
	for grupo in 2:
		var fp := UI.fila(8)
		for p in range(grupo * 5, mini(grupo * 5 + 5, CAMARIN.size())):
			fp.add_child(_ancho(UI.boton(CAMARIN[p][0], UI.ROSA.lightened(0.45) if p == _pestana else UI.CREMA, func() -> void: _clic(ver_pestana.bind(p)), 22), 126 if grupo == 0 else 158, 52))
		c.add_child(fp)
	var a: Dictionary = Progreso.modelos[_modelo]
	var filas := _lista(c)
	for rasgo: String in CAMARIN[_pestana][2]:
		var fr := UI.fila(8)
		var t := UI.texto(TITULOS[rasgo], 22)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size = Vector2(138, 54)
		fr.add_child(t)
		var op := _opciones(rasgo, a)
		var g := GridContainer.new()
		g.columns = 5 if rasgo == "cara" else 3 if op.size() > 4 and op[0][1] is String else (ceili(op.size() / 2.0) if op.size() > 9 else op.size())
		g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for sep: String in ["h_separation", "v_separation"]:
			g.add_theme_constant_override(sep, 8)
		for o: Array in op:
			var elegida: bool = a[rasgo] == o[0]
			var accion := func() -> void: _clic(elegir_rasgo.bind(rasgo, o[0]))
			var b := UI.muestra(o[1], elegida, accion) if o[1] is Color else UI.boton(o[1], UI.ORO if elegida else UI.CREMA, accion, 22)
			if rasgo == "cara":
				_retrato(b, o[0])
			b.name = ("%s_%s" % [rasgo, o[0]]).validate_node_name()
			b.mouse_filter = Control.MOUSE_FILTER_PASS
			b.custom_minimum_size = Vector2(0, 104 if rasgo == "cara" else 54)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			g.add_child(b)
		fr.add_child(g)
		filas.add_child(fr)
	var fb := UI.fila(12)
	fb.add_child(_ancho(UI.boton("Al azar", UI.CREMA, func() -> void: _clic(al_azar), 26), 170, 74))
	fb.add_child(_ancho(UI.boton("Biblioteca", UI.CREMA, func() -> void: _clic(ir_biblioteca), 26), 210, 74))
	fb.add_child(_ancho(UI.boton("Listo", UI.ORO, func() -> void: _clic(ir_portada), 34), 240, 74))
	c.add_child(fb)


## Pone la foto del rostro en su botón.
func _retrato(b: Button, cara: int) -> void:
	var t := AtlasTexture.new()
	t.atlas = preload("res://assets/caras.jpg")
	t.region = Rect2(cara % 10 * 128, cara / 10 * 128, 128, 128)
	b.text = ""
	b.icon = t
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER


## Lista de [valor, texto o color] de un rasgo: lo del juego y después lo de la biblioteca.
func _opciones(rasgo: String, a: Dictionary) -> Array:
	var textos := {mechas = ["No", "Balayage", "Rayitos", "Frontal"], acabado = ["Mate", "Satinado", "Brillo"], volumen = ["Natural", "Medio", "Lleno"], lentes = ["No", "Redondos", "De marco", "De sol"], aros = ["No", "Argollas", "Brillantes", "Perlas"], collar = ["No", "Cadena", "Brillantes", "Perlas", "Largo"], pulsera = ["No", "Brillantes", "Perlas", "Dorada"], zapatos = ["Botines", "Bajos", "Tacos"]}
	var out := []
	if rasgo == "pelo":
		for p: String in Aspecto.pelos[a.genero]:
			out.append([p, Aspecto.pelos[a.genero][p]])
		out.append([Aspecto.SIN_PELO, "Rapado"])
		return out
	var paleta := Aspecto.paleta(rasgo)
	for i in int(Aspecto.OPCIONES[rasgo]):
		if not paleta.is_empty():
			out.append([i, Color(paleta[i], 1.0) if paleta[i].a > 0.0 else paleta[i]])
		elif Aspecto.FORMAS.has(rasgo):
			out.append([i, Aspecto.FORMAS[rasgo][i][0]])
		elif textos.has(rasgo):
			out.append([i, textos[rasgo][i]])
		elif int(Aspecto.OPCIONES[rasgo]) == 2:
			out.append([i, ["No", "Sí"][i]])
		else:
			out.append([i, str(i + 1)])
	for c: String in Aspecto.colores.get(rasgo, []):
		out.append([c, Color(Color(c), 1.0)])
	if rasgo == "lentes":
		for p: String in Aspecto.lentes[a.genero]:
			out.append([p, Aspecto.lentes[a.genero][p]])
	return out


# --- Personajes guardados ---

func ir_guardar() -> void:
	_cambiar(Estado.GUARDAR)
	escena.camarin(3)
	var p := Progreso.personaje(Progreso.abiertos[_modelo])
	var c := _panel(0.0, 40, 330)  # Arriba, para que el teclado del teléfono no lo tape.
	c.add_child(UI.texto("Guardar personaje", 38))
	var campo := LineEdit.new()
	campo.name = "nombre"
	campo.text = p.get("nombre", "")
	campo.placeholder_text = "Nombre"
	campo.max_length = 24
	campo.alignment = HORIZONTAL_ALIGNMENT_CENTER
	campo.add_theme_font_size_override("font_size", 32)
	campo.add_theme_color_override("font_color", UI.TINTA)
	campo.add_theme_color_override("font_placeholder_color", Color(UI.TINTA, 0.5))
	campo.add_theme_color_override("caret_color", UI.TINTA)
	for e: String in ["normal", "focus"]:
		campo.add_theme_stylebox_override(e, UI.caja(Color.WHITE, 18, UI.ROSA, 10, 3))
	c.add_child(_ancho(campo, 560, 70))
	var f := UI.fila(12)
	f.add_child(_ancho(UI.boton("Seguir después", UI.CREMA, func() -> void: _clic(guardar_personaje.bind(campo, false)), 26), 280, 78))
	f.add_child(_ancho(UI.boton("Terminado", UI.ORO, func() -> void: _clic(guardar_personaje.bind(campo, true)), 30), 280, 78))
	c.add_child(f)
	var fb := UI.fila(12)
	if not p.is_empty():
		fb.add_child(_ancho(UI.boton("Guardar como nuevo", UI.CREMA, func() -> void: _clic(guardar_nuevo.bind(campo)), 22), 280, 56))
	fb.add_child(_ancho(UI.boton("Cancelar", UI.CREMA, func() -> void: _clic(_pintar_camarin), 22), 280, 56))
	c.add_child(fb)


func guardar_personaje(campo: LineEdit, listo: bool) -> void:
	if Progreso.guardar_personaje(_modelo, campo.text, listo):
		ir_personajes()
	else:
		campo.text = ""
		campo.placeholder_text = "No caben más: elimina alguno"


func guardar_nuevo(campo: LineEdit) -> void:
	Progreso.abiertos[_modelo] = ""
	guardar_personaje(campo, false)


func ir_personajes(por_borrar := "") -> void:
	_cambiar(Estado.PERSONAJES)
	_velo()
	var c := _bloque(0.0, 1.0, 40, -30)
	c.add_child(UI.texto("Mis modelos", 56, UI.CREMA, 16))
	c.add_child(UI.texto("Al abrir uno, queda como Modelo %d" % (_modelo + 1), 24, UI.ORO))
	var filas := _lista(c)
	if Progreso.personajes.is_empty():
		filas.add_child(UI.texto("Aún no guardas ninguno", 28, UI.CREMA))
	for p: Dictionary in Progreso.personajes:
		var seguro: bool = p.id == por_borrar
		var h := _fila_lista(filas, p.nombre, "Terminado" if p.listo else "En borrador", Color("#23794a") if p.listo else UI.ROSA)
		h.add_child(_ancho(UI.boton("Usar" if p.listo else "Seguir", UI.ORO, func() -> void: _clic(abrir_personaje.bind(p.id)), 24), 130, 64))
		h.add_child(_ancho(UI.boton("¿Seguro?" if seguro else "Eliminar", UI.ROSA.lightened(0.45) if seguro else Color("#eadbe6"), func() -> void: _clic(borrar_personaje.bind(p.id) if seguro else ir_personajes.bind(p.id)), 22), 140, 64))
	_guardar_rollo(filas, por_borrar != "")
	c.add_child(_ancho(UI.boton("Volver", UI.CREMA, func() -> void: _clic(ver_modelo.bind(_modelo)), 28), 260, 84))


func abrir_personaje(id: String) -> void:
	Progreso.abrir_personaje(id, _modelo)
	ver_modelo(_modelo)


func borrar_personaje(id: String) -> void:
	Progreso.borrar_personaje(id)
	ir_personajes()


## Fila clara con título y detalle; devuelve la caja donde van los botones.
func _fila_lista(en: Control, titulo: String, detalle: String, tono := UI.TINTA) -> BoxContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_theme_stylebox_override("panel", UI.caja(UI.CREMA, 20, Color("#d9c5d6"), 10, 3))
	var h := UI.fila(10)
	var v := UI.fila(0, true)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for t: Array in [[titulo, 28, UI.TINTA], [detalle, 19, tono]]:
		var l := UI.texto(t[0], t[1], t[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.clip_text = true
		v.add_child(l)
	h.add_child(v)
	p.add_child(h)
	en.add_child(p)
	return h


var _rollo := 0


## Al pedir confirmación, la lista no debe saltar al principio.
func _guardar_rollo(filas: Control, mantener: bool) -> void:
	var r: ScrollContainer = filas.get_parent()
	var y := _rollo if mantener else 0
	r.ready.connect(func() -> void: r.set_deferred("scroll_vertical", y))
	r.set_deferred("scroll_vertical", y)
	r.get_v_scroll_bar().value_changed.connect(func(x: float) -> void: _rollo = int(x))


# --- Biblioteca ---

var _aviso := ""


func ir_biblioteca() -> void:
	_aviso = ""
	_pintar_biblioteca()


func _pintar_biblioteca(por_borrar := "") -> void:
	_cambiar(Estado.BIBLIOTECA)
	_velo()
	var c := _bloque(0.0, 1.0, 40, -30)
	c.add_child(UI.texto("Biblioteca", 56, UI.CREMA, 16))
	var nota := UI.texto(_aviso if _aviso != "" else "%d paquetes. Cada uno es un archivo .zip" % Biblioteca.fichas.size(), 24, UI.ORO)
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(nota)
	var filas := _lista(c)
	for id: String in Biblioteca.fichas:
		var f: Dictionary = Biblioteca.fichas[id]
		var h := _fila_lista(filas, f.nombre, "%s · %s · %s" % [Biblioteca.TIPOS[f.tipo], "del juego" if f.propio else "cargado", f.licencia])
		var seguro := id == por_borrar
		var b := UI.boton("¿Seguro?" if seguro else "Eliminar", UI.ROSA.lightened(0.45) if seguro else Color("#eadbe6"), func() -> void: _clic(eliminar_paquete.bind(id) if seguro else _pintar_biblioteca.bind(id)), 24)
		b.name = "quitar_" + id
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.custom_minimum_size = Vector2(160, 64)
		h.add_child(b)
	_guardar_rollo(filas, por_borrar != "")
	var fb := UI.fila(12)
	fb.add_child(_ancho(UI.boton("Cargar…", UI.ORO, func() -> void: _clic(_elegir_archivos), 30), 230, 84))
	var rep := UI.boton("Reponer", UI.CREMA, func() -> void: _clic(reponer_paquetes), 28)
	rep.disabled = Progreso.quitados.is_empty()
	fb.add_child(_ancho(rep, 200, 84))
	fb.add_child(_ancho(UI.boton("Volver", UI.CREMA, func() -> void: _clic(ver_modelo.bind(_modelo)), 28), 200, 84))
	c.add_child(fb)


func _elegir_archivos() -> void:
	var d := FileDialog.new()
	d.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	d.access = FileDialog.ACCESS_FILESYSTEM
	d.use_native_dialog = true
	d.title = "Elige uno o más paquetes"
	d.filters = PackedStringArray(["*.zip ; Paquetes de La Vitrina"])
	d.files_selected.connect(cargar_paquetes)
	d.visibility_changed.connect(func() -> void:
		if not d.visible:
			d.queue_free())
	add_child(d)
	d.popup_centered(Vector2i(680, 900))


func cargar_paquetes(rutas: PackedStringArray) -> void:
	var bien := 0
	var mal := PackedStringArray()
	for r in rutas:
		var error := Biblioteca.instalar(r)
		if error == "":
			bien += 1
		else:
			mal.append("%s: %s" % [r.get_file(), error])
	_aviso = "Cargados: %d" % bien + ("" if mal.is_empty() else ". No sirvió " + "; ".join(mal))
	_pintar_biblioteca()


func eliminar_paquete(id: String) -> void:
	var nombre: String = Biblioteca.fichas[id].nombre
	Biblioteca.eliminar(id)
	_aviso = "Se eliminó «%s»" % nombre
	_pintar_biblioteca()


func reponer_paquetes() -> void:
	Biblioteca.reponer()
	_aviso = "Volvieron los paquetes del juego"
	_pintar_biblioteca()


## Arrastrar el dedo gira a la persona.
var _dedos := {}  ## Dedos en la pantalla durante el desfile.


## En el desfile: arrastrar da la vuelta alrededor de la modelo; dos dedos o la rueda acercan.
func _manejar(e: InputEvent) -> void:
	if e is InputEventScreenTouch:
		if e.pressed:
			_dedos[e.index] = e.position
		else:
			_dedos.erase(e.index)
	elif e is InputEventScreenDrag:
		if _dedos.size() == 2 and _dedos.has(e.index):
			var otro: Vector2 = _dedos[_dedos.keys().filter(func(i: int) -> bool: return i != e.index)[0]]
			var antes: float = maxf(otro.distance_to(_dedos[e.index]), 20.0)
			_tomar_camara()
			escena.acercar(antes / maxf(otro.distance_to(e.position), 20.0))
		_dedos[e.index] = e.position
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT and _dedos.size() < 2:
		_tomar_camara()
		escena.mover_camara(e.relative.x * 0.0095, e.relative.y * 0.005)
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_tomar_camara()
		escena.acercar(0.92 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.087)


## Vistiéndola: dos dedos o la rueda acercan justo ahí, y dos dedos (o el botón derecho) corren el cuadro.
func _ampliar_con(e: InputEvent) -> bool:
	var pantalla := get_viewport().get_visible_rect().size
	if e is InputEventScreenTouch:
		if e.pressed:
			if e.index == 0:
				_dedos.clear()  # Un dedo soltado sobre un botón no avisa: se parte de nuevo.
			_dedos[e.index] = e.position
		else:
			_dedos.erase(e.index)
		return _dedos.size() > 1
	if e is InputEventScreenDrag:
		var mueve := _dedos.size() == 2 and _dedos.has(e.index)
		if mueve:
			var otro: Vector2 = _dedos[_dedos.keys().filter(func(i: int) -> bool: return i != e.index)[0]]
			var antes: Vector2 = _dedos[e.index]
			escena.correr_lupa((e.position - antes) * 0.5 / pantalla)
			escena.ampliar(maxf(otro.distance_to(e.position), 20.0) / maxf(otro.distance_to(antes), 20.0), (otro + e.position) * 0.5 / pantalla)
		_dedos[e.index] = e.position
		return mueve
	if e is InputEventMouseMotion and e.button_mask & (MOUSE_BUTTON_MASK_RIGHT | MOUSE_BUTTON_MASK_MIDDLE):
		escena.correr_lupa(e.relative / pantalla)
		return true
	if e is InputEventMouseButton and e.pressed:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			escena.ampliar(1.13 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.13, e.position / pantalla)
			return true
		if e.double_click and e.button_index == MOUSE_BUTTON_LEFT:
			# Doble toque: se acerca ahí, o vuelve a verla entera.
			if escena.lupa > 1.4:
				escena.soltar_lupa()
			else:
				escena.ampliar(3.0, e.position / pantalla)
			return true
	return false


## Botones + y − al borde, para quien no use dos dedos.
func _botones_lupa(y: float) -> void:
	var fila := UI.fila(10, true)
	for q: Array in [["+", 1.5], ["−", 1.0 / 1.5]]:
		fila.add_child(_ancho(UI.boton_fino(q[0], false, func() -> void: escena.ampliar(q[1], Vector2(0.5, 0.33)), 38), 76, 76))
	_esquina(fila, 0.0, y, 76, 162)
	fila.anchor_left = 0.0
	fila.anchor_right = 0.0
	fila.offset_left = 24
	fila.offset_right = 100


func _tomar_camara() -> void:
	if escena.libre:
		return
	escena.tomar_camara()
	if is_instance_valid(_ayuda):
		_ayuda.text = "Dos dedos para acercarte"
		create_tween().tween_property(_ayuda, "modulate:a", 0.0, 0.8).set_delay(2.5)
	if is_instance_valid(_salida):
		_salida.text = "Al jurado"


## Si el jugador lleva la cámara, la modelo sigue posando hasta que él pase al jurado.
func _al_final() -> void:
	if not escena.libre:
		_votar()
		return
	_desfile = create_tween().set_loops()
	for p: int in [Persona.Pose.JARRA, Persona.Pose.PERFIL, Persona.Pose.POSAR]:
		_desfile.tween_callback(func() -> void: escena.persona.pose = p)
		_desfile.tween_interval(3.0)


func _unhandled_input(e: InputEvent) -> void:
	if estado == Estado.DESFILE:
		_manejar(e)
		return
	if estado in [Estado.CAMARIN, Estado.TALLER, Estado.GUARDAR] and _ampliar_con(e):
		return
	if estado in [Estado.CAMARIN, Estado.TALLER, Estado.GUARDAR] and _dedos.size() < 2 and e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if _vuelta:
			_vuelta.kill()
		escena.persona.rotation.y += e.relative.x * 0.009


# --- Encargo ---

func abrir(n: int) -> void:
	actual = n
	partida = Partida.new(niveles[n])
	_cambiar(Estado.ENCARGO)
	sonido.musica("taller")
	escena.poner(Progreso.modelos[int(partida.nivel.modelo)])
	escena.encargo()
	var c := _panel(1.0, -650, -40)
	c.add_child(UI.texto("ENCARGO %d" % (n + 1), 26, UI.ROSA))
	c.add_child(UI.texto(partida.nivel.titulo, 48))
	var t := UI.texto(partida.nivel.texto, 28)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(t)
	c.add_child(UI.texto("El jurado pide", 26, UI.ROSA))
	for j: Array in partida.nivel.jurados:
		var f := UI.fila(12)
		f.add_child(Rasgo.new(int(j[0]), 46))
		f.add_child(UI.texto("%s: %d o más" % [Reglas.RASGOS[int(j[0])], int(j[1])], 32))
		c.add_child(f)
	c.add_child(UI.texto("Convence al menos a dos de los tres", 24, Color(UI.TINTA, 0.8)))
	c.add_child(_ancho(UI.boton("Al taller", UI.ORO, func() -> void: _clic(ir_taller), 38), 340, 92))


# --- Taller ---

func ir_taller() -> void:
	parte = _primera_libre()
	prenda = ""
	tela = ""
	if estado == Estado.ENCARGO:
		escena.persona.pose = Persona.Pose.QUIETO
		escena.taller(false)
	_pintar_taller()


func elegir_parte(p: int) -> void:
	_quitar_prueba()
	parte = p
	prenda = ""
	tela = ""
	_clic(_pintar_taller)


func elegir_prenda(p: String) -> void:
	if not partida.libre(parte, p):
		return
	prenda = p
	if tela == "" or not partida.puede(prenda, tela):
		tela = _tela_posible()
	_probar()


func elegir_tela(t: String) -> void:
	tela = t
	_probar()


func descoser() -> void:
	_quitar_prueba()
	var p := partida.descoser()
	if p < 0:
		return
	escena.persona.vestir(p)
	parte = p
	prenda = ""
	tela = ""
	sonido.tocar("tela", 0.8)
	_pintar_taller()


func _tela_posible() -> String:
	for t: String in partida.metros:
		if partida.puede(prenda, t):
			return t
	return "retazo"


func _probar() -> void:
	escena.persona.vestir(parte, prenda, tela)
	escena.persona.estrenar()
	sonido.tocar("tela", randf_range(0.95, 1.1))
	_pintar_taller()


func _quitar_prueba() -> void:
	if parte >= 0 and partida.piezas[parte].is_empty():
		escena.persona.vestir(parte)


func _primera_libre() -> int:
	for i in 3:
		if partida.libre(i):
			return i
	return -1


func _pintar_taller() -> void:
	_cambiar(Estado.TALLER)
	_marcador()
	_botones_lupa(300)
	var c := _panel(1.0, -572, -14)
	if partida.completa():
		escena.persona.pose = Persona.Pose.POSAR
		c.add_child(UI.texto("Atuendo listo", 44))
		c.add_child(UI.texto("Convence a %d de 3 jurados" % partida.estrellas(), 32, Color("#23794a") if partida.gana() else UI.ROSA))
		c.add_child(_ancho(UI.boton("¡A la pasarela!", UI.ORO, func() -> void: _clic(desfilar), 42), 460, 110))
		c.add_child(_ancho(UI.boton("Descoser la última pieza", UI.CREMA, descoser, 28), 460, 80))
		return
	escena.persona.pose = Persona.Pose.QUIETO
	var pesta := UI.fila(8)
	for i in 3:
		var hecho := not partida.libre(i)
		var f := UI.fila(0, true)
		f.add_child(UI.texto(Reglas.PARTES[i].capitalize(), 26))
		var nota := "va el vestido" if i == 1 and partida.con_vestido() else "cosido" if hecho else ("tela vale doble" if i == int(partida.nivel.destacada) else "")
		if nota != "":
			f.add_child(UI.texto(nota, 19, UI.ROSA if not hecho else Color("#23794a")))
		pesta.add_child(_ancho(UI.tarjeta(f, i == parte, elegir_parte.bind(i), not hecho), 0, 72))
	c.add_child(pesta)
	var fp := UI.fila(8)
	for p: String in partida.nivel.prendas[parte]:
		var d: Dictionary = Reglas.PRENDAS[p]
		var v := UI.fila(0, true)
		var im := TextureRect.new()
		im.texture = load("res://assets/iconos/%s.png" % p)
		im.custom_minimum_size = Vector2(0, 88)
		im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		im.self_modulate = Color("#c3a6d6")
		im.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(im)
		v.add_child(UI.texto(d.nombre, 22))
		v.add_child(UI.texto(("entero · %d m" if Reglas.es_entero(p) else "gasta %d m") % d.metros, 19, Color(UI.TINTA, 0.8)))
		v.add_child(UI.rasgos(d.r))
		fp.add_child(_ancho(UI.tarjeta(v, p == prenda, elegir_prenda.bind(p), partida.libre(parte, p)), 0, 196))
	c.add_child(fp)
	var ft := UI.fila(8)
	for t: String in partida.metros.keys() + ["retazo"]:
		var v := UI.fila(1, true)
		var m := Panel.new()
		m.custom_minimum_size = Vector2(0, 34)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var e := StyleBoxTexture.new()
		e.texture = load("res://assets/telas/%s.png" % t)
		e.region_rect = Rect2(0, 0, 512, 128)
		m.add_theme_stylebox_override("panel", e)
		v.add_child(m)
		v.add_child(UI.texto(Reglas.TELAS[t].nombre, 20))
		v.add_child(UI.texto("sin límite" if t == "retazo" else "quedan %d m" % partida.metros[t], 18, Color(UI.TINTA, 0.8)))
		v.add_child(UI.rasgos(Reglas.TELAS[t].r, parte == int(partida.nivel.destacada)))
		ft.add_child(_ancho(UI.tarjeta(v, t == tela, elegir_tela.bind(t), prenda != "" and partida.puede(prenda, t)), 0, 152))
	c.add_child(ft)
	var fb := UI.fila(12)
	var des := UI.boton("Descoser", UI.CREMA, descoser, 26)
	des.disabled = partida.historial.is_empty()
	fb.add_child(_ancho(des, 200, 78))
	var cor := UI.boton("Cortar" if prenda != "" else "Elige una prenda", UI.ORO, func() -> void: _clic(cortar), 36)
	cor.disabled = prenda == ""
	fb.add_child(_ancho(cor, 420, 78))
	c.add_child(fb)


## Los tres jurados con lo que llevas y lo que piden. En gris claro, lo que sumaría la prenda en prueba.
func _marcador() -> void:
	var c := _bloque(0.0, 0.0, 24, 200)
	c.add_child(UI.texto(partida.nivel.titulo, 34, UI.CREMA, 12))
	var f := UI.fila(10)
	var total := partida.total()
	var extra: Array[int] = [0, 0, 0, 0]
	if prenda != "" and tela != "":
		extra = Reglas.puntos(prenda, tela, Reglas.destaca(prenda, int(partida.nivel.destacada)))
	for j: Array in partida.nivel.jurados:
		var r := int(j[0])
		var suma := total[r] + extra[r]
		var cumple := suma >= int(j[1])
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", UI.caja(Color("#d8f5dd") if cumple else UI.CREMA, 20, Color("#38a86b") if cumple else Color("#d9c5d6"), 8, 4))
		var v := UI.fila(0, true)
		var h := UI.fila(6)
		h.add_child(Rasgo.new(r, 38))
		h.add_child(UI.texto("%d / %d" % [suma, int(j[1])], 34))
		v.add_child(h)
		v.add_child(UI.texto(Reglas.RASGOS[r] + (" (+%d)" % extra[r] if extra[r] > 0 else ""), 22))
		p.add_child(v)
		f.add_child(p)
	c.add_child(f)


# --- Corte ---

func cortar() -> void:
	if estado != Estado.TALLER or prenda == "":
		return
	_cambiar(Estado.CORTE)
	mesa.empezar(prenda, tela)
	var b := UI.boton("Volver", UI.CREMA, func() -> void: _clic(cancelar_corte), 26)
	b.position = Vector2(24, 40)
	b.size = Vector2(150, 72)
	mesa.add_child(b)


func cancelar_corte() -> void:
	if mesa.corte.listo():
		return
	_cerrar_mesa()
	_pintar_taller()


func _cerrar_mesa() -> void:
	mesa.visible = false
	for h in mesa.get_children():
		h.queue_free()


func _cortado(precision: int) -> void:
	_cerrar_mesa()
	partida.coser(prenda, tela, precision)
	sonido.tocar("coser")
	sonido.tocar("bien" if precision >= Reglas.CORTE_MALO else "mal")
	escena.persona.estrenar()
	ir_taller()


# --- Desfile ---

func desfilar() -> void:
	if not partida.completa():
		return
	_cambiar(Estado.DESFILE)
	sonido.musica("pasarela")
	var m := escena.persona
	m.pose = Persona.Pose.CAMINAR
	m.position = Vector3(0, 0, -0.9)
	m.rotation.y = 0.0
	_toma = -1
	_desfile = create_tween()
	_paso(0.0)
	_desfile.tween_method(_paso, 0.0, 1.0, 4.9)
	# Al fondo: dos poses, media vuelta para mostrar la espalda y vuelta al frente.
	var remate: int = [Persona.Pose.JARRA, Persona.Pose.PERFIL][actual % 2]
	_posar(Persona.Pose.POSAR, Vector3(0, 1.15, 9.8), Vector3(0, 0.90, FONDO), 1.5, true)
	_posar(remate, Vector3(-0.55, 1.50, 7.3), Vector3(0, 1.33, FONDO), 1.6, true)
	_desfile.tween_callback(func() -> void:
		m.pose = Persona.Pose.CAMINAR
		escena.encuadrar(Vector3(0.35, 1.20, 9.9), Vector3(0.35, 0.90, FONDO), true))
	_desfile.tween_method(_girar, 0.0, PI, 1.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_posar(Persona.Pose.HOMBRO, Vector3(0.55, 1.25, 9.2), Vector3(0.70, 0.92, FONDO), 1.6)
	_desfile.tween_callback(func() -> void:
		m.pose = Persona.Pose.CAMINAR
		escena.encuadrar(Vector3(0, 1.15, 9.8), Vector3(0.1, 0.90, FONDO)))
	_desfile.tween_method(_girar, PI, TAU, 1.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_posar(Persona.Pose.POSAR, Vector3(0, 1.15, 9.8), Vector3(0, 0.90, FONDO), 0.7)
	_desfile.tween_callback(_al_final)
	_dedos.clear()
	escena.soltar_camara()
	_ayuda = UI.texto("Arrastra para dar la vuelta", 28, UI.CREMA, 10)
	_bloque(1.0, 1.0, -110, -50).add_child(_ayuda)
	var b := UI.boton("Saltar", UI.CREMA, saltar, 26)
	_salida = b
	var zoom := UI.fila(12, true)
	for q: Array in [["+", 0.78], ["−", 1.28]]:
		zoom.add_child(_ancho(UI.boton_fino(q[0], false, func() -> void:
			_tomar_camara()
			escena.acercar(q[1]), 40), 84, 84))
	_esquina(zoom, 0.5, -90, 84, 180)
	_esquina(b, 0.0, 40, 170, 72)


## Pega algo al borde derecho, a la altura pedida.
func _esquina(c: Control, ancla_y: float, y: float, ancho: float, alto: float) -> void:
	c.anchor_left = 1.0
	c.anchor_right = 1.0
	c.anchor_top = ancla_y
	c.anchor_bottom = ancla_y
	c.offset_left = -ancho - 24
	c.offset_right = -24
	c.offset_top = y
	c.offset_bottom = y + alto
	_ui.add_child(c)


var _ayuda: Label
var _salida: Button
const FONDO := 4.6  ## Dónde termina la pasarela.
const VUELTA := 0.36  ## Radio de la media vuelta: la da caminando.
var _toma := -1


## Encola una pose: cámara, aplauso la primera vez y dos fotos.
func _posar(pose: int, lugar: Vector3, mira: Vector3, dura: float, corte := false) -> void:
	_desfile.tween_callback(func() -> void:
		escena.persona.pose = pose
		escena.encuadrar(lugar, mira, corte)
		if corte and pose == Persona.Pose.POSAR:
			sonido.tocar("aplauso"))
	_desfile.tween_interval(dura * 0.45)
	_desfile.tween_callback(escena.flash)
	_desfile.tween_interval(dura * 0.55)


## Media vuelta caminando en un arco: los pies avanzan lo mismo que el cuerpo.
func _girar(a: float) -> void:
	var m := escena.persona
	m.rotation.y = a
	m.position = Vector3(VUELTA * (1.0 - cos(a)), 0, FONDO + VUELTA * sin(a))
	m.avance = FONDO + 0.9 + VUELTA * a


## Arranca y frena de a poco, como una persona.
func _paso(u: float) -> void:
	const R := 0.12
	var v := 1.0 / (1.0 - R)
	var x := v * (u - R / 2.0)
	if u < R:
		x = v * u * u / (2.0 * R)
	elif u > 1.0 - R:
		x = 1.0 - v * (1.0 - u) * (1.0 - u) / (2.0 * R)
	_caminar(-0.9 + 5.5 * x)


func _caminar(z: float) -> void:
	escena.persona.avance = z + 0.9
	escena.persona.position.z = z
	# Tomas de la pasarela: de frente, a ras de piso, el rostro y de nuevo entera.
	var u := (z + 0.9) / 5.5
	var toma := 0 if u < 0.36 else 1 if u < 0.58 else 2 if u < 0.80 else 3
	var ojos := escena.persona.alto_cara()
	match toma:
		0: escena.encuadrar(Vector3(0.75 - u, 1.30, z + 4.3), Vector3(0, 0.92, z), true)
		1: escena.encuadrar(Vector3(-1.05, 0.55, z + 4.1), Vector3(0, 0.98, z), true)
		2: escena.encuadrar(Vector3(0.62, ojos - 0.01, z + 2.75), Vector3(0, ojos - 0.13, z), true, 22.5)
		3: escena.encuadrar(Vector3(0, 1.15, 9.8), Vector3(0, 0.90, maxf(z, 3.6)), true)
	if toma != _toma and toma > 0:
		escena.flash()
	_toma = toma


func saltar() -> void:
	if estado == Estado.DESFILE:
		escena.soltar_camara()
		_caminar(FONDO)
		escena.persona.pose = Persona.Pose.POSAR
		escena.encuadrar(Vector3(0, 1.15, 9.8), Vector3(0, 0.90, FONDO), true)
		_votar()


func _votar() -> void:
	escena.soltar_camara()
	escena.persona.rotation.y = 0.0
	escena.persona.position = Vector3(0, 0, FONDO)
	_cambiar(Estado.RESULTADO)
	var total := partida.total()
	var gana := partida.gana()
	var ultimo := actual == niveles.size() - 1
	if gana:
		var ropa: Array = partida.piezas.map(func(p: Dictionary) -> Array: return [p.get("prenda", ""), p.get("tela", "retazo")])
		Progreso.ganar(actual, partida.estrellas(), [int(partida.nivel.modelo), ropa])
	escena.encuadrar(Vector3(0, 1.0, 12.5), Vector3(0, 0.20, 4.6))
	var c := _panel(1.0, -560, -30)
	_desfile = create_tween()
	for j: Array in partida.nivel.jurados:
		var r := int(j[0])
		var bien := total[r] >= int(j[1])
		var f := UI.fila(12)
		f.add_child(Rasgo.new(r, 46))
		f.add_child(_ancho(UI.texto("%s %d (pedía %d)" % [Reglas.RASGOS[r], total[r], int(j[1])], 28), 390, 54))
		f.add_child(_ancho(UI.texto("¡Encanta!" if bien else "Le falta", 28, Color("#23794a") if bien else UI.ROSA), 150, 54))
		f.modulate.a = 0.0
		c.add_child(f)
		_desfile.tween_interval(0.35)
		_desfile.tween_callback(sonido.tocar.bind("jurado" if bien else "mal"))
		_desfile.tween_property(f, "modulate:a", 1.0, 0.2)
	var fin := UI.fila(14, true)
	fin.modulate.a = 0.0
	fin.add_child(UI.estrellas(partida.estrellas(), 84))
	fin.add_child(UI.texto("¡Ciudad conquistada!" if gana and ultimo else ("¡Aplausos de pie!" if gana else "El jurado bosteza"), 44))
	var fb := UI.fila(14)
	fb.add_child(_ancho(UI.boton("Repetir", UI.CREMA, func() -> void: _clic(abrir.bind(actual)), 30), 230, 92))
	if gana:
		fb.add_child(_ancho(UI.boton("Portada" if ultimo else "Siguiente", UI.ORO, func() -> void: _clic(ir_portada if ultimo else abrir.bind(actual + 1)), 36), 330, 92))
	else:
		fb.add_child(_ancho(UI.boton("Descoser y cambiar", UI.ORO, func() -> void: _clic(corregir), 30), 330, 92))
	fin.add_child(fb)
	c.add_child(fin)
	_desfile.tween_callback(func() -> void:
		escena.persona.pose = Persona.Pose.CELEBRAR if gana else Persona.Pose.PENA
		if gana:
			escena.papelitos()
			sonido.tocar("ganar"))
	_desfile.tween_property(fin, "modulate:a", 1.0, 0.25)


func corregir() -> void:
	sonido.musica("taller")
	escena.taller()
	descoser()


# --- Interfaz ---

func _cambiar(e: Estado) -> void:
	estado = e
	_dedos.clear()
	if _desfile:
		_desfile.kill()
		_desfile = null
	for h in _ui.get_children():
		_ui.remove_child(h)
		h.queue_free()


func _clic(que: Callable) -> void:
	sonido.tocar("boton")
	que.call()


func _bloque(ancla_y0: float, ancla_y1: float, y0: float, y1: float) -> BoxContainer:
	var c := UI.fila(16, true)
	c.anchor_right = 1.0
	c.anchor_top = ancla_y0
	c.anchor_bottom = ancla_y1
	c.offset_left = 18
	c.offset_right = -18
	c.offset_top = y0
	c.offset_bottom = y1
	_ui.add_child(c)
	return c


func _panel(ancla: float, y0: float, y1: float) -> BoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.caja(Color("#f7e6ee"), 34, Color("#b88bb5"), 14, 5))
	p.anchor_right = 1.0
	p.anchor_top = ancla
	p.anchor_bottom = ancla
	p.offset_left = 14
	p.offset_right = -14
	p.offset_top = y0
	p.offset_bottom = y1
	_ui.add_child(p)
	var c := UI.fila(10, true)
	p.add_child(c)
	return c


## Columna que se desliza cuando no cabe.
func _lista(en: Control) -> BoxContainer:
	var r := ScrollContainer.new()
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	en.add_child(r)
	var f := UI.fila(10, true)
	f.alignment = BoxContainer.ALIGNMENT_BEGIN
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(f)
	return f


func _velo() -> void:
	var v := ColorRect.new()
	v.color = Color("#25152fdd")
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(v)


func _ancho(c: Control, ancho: float, alto: float) -> Control:
	c.custom_minimum_size = Vector2(ancho, alto)
	if ancho > 0.0:
		c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return c
