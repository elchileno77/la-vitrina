extends Control
## Mesa de corte: el dedo lleva la tijera por el contorno del molde.

signal cortado(precision: int)
signal chasquido

const Corte = preload("res://src/nucleo/corte.gd")
const Moldes = preload("res://src/nucleo/moldes.gd")
const TIZA := Color("#fffdf4")
var corte: Corte
var _tela: Texture2D
var _molde := PackedVector2Array()
var _uv := PackedVector2Array()
var _paño := Rect2()
var _dedo := Vector2.INF
var _abre := 0.0
var _fin := 0.0  ## Avance de la animación con la pieza suelta.
var _emitido := false
var _letra: Font


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	visible = false


func empezar(prenda: String, tela: String) -> void:
	visible = true
	_letra = get_theme_default_font()
	var lado := minf(size.x - 40.0, size.y - 460.0)
	_paño = Rect2((size.x - lado) / 2.0, 250.0 + maxf(0.0, (size.y - 460.0 - lado) / 2.0), lado, lado)
	_tela = load("res://assets/telas/%s.png" % tela)
	_molde = Moldes.contorno(prenda, _paño.grow(-34.0))
	_uv = PackedVector2Array()
	for p in _molde:
		_uv.append((p - _paño.position) / 330.0)
	corte = Corte.new(_molde)
	_dedo = Vector2.INF
	_fin = 0.0
	_emitido = false
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if corte == null or corte.listo():
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_dedo = e.position if e.pressed else Vector2.INF
	elif e is InputEventMouseMotion and _dedo != Vector2.INF:
		arrastrar(_dedo, e.position)
		_dedo = e.position


func arrastrar(desde: Vector2, hasta: Vector2) -> void:
	var n := corte.mover(desde, hasta)
	if n > 0:
		_abre += n * 0.34
		if fmod(_abre, 4.0) < n * 0.34:
			chasquido.emit()
	queue_redraw()


func _process(delta: float) -> void:
	if not visible or corte == null:
		return
	if corte.listo():
		_fin += delta
		if _fin > 1.35 and not _emitido:
			_emitido = true
			cortado.emit(corte.precision())
	queue_redraw()


func _draw() -> void:
	if corte == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color("#6d4630"))
	for i in 14:
		draw_line(Vector2(0, i * size.y / 14.0), Vector2(size.x, i * size.y / 14.0), Color(0, 0, 0, 0.10), 3.0)
	draw_rect(Rect2(_paño.position + Vector2(8, 12), _paño.size), Color(0, 0, 0, 0.28))
	draw_texture_rect_region(_tela, _paño, Rect2(Vector2.ZERO, _paño.size / 330.0 * 512.0), Color(1, 1, 1) if not corte.listo() else Color(0.55, 0.52, 0.56))
	_texto("Corta por la línea", 150.0, 40, Color.WHITE)
	if corte.listo():
		_pieza()
		return
	draw_colored_polygon(_molde, Color(1, 1, 1, 0.16))
	# Camino pendiente en tiza, con borde oscuro para que se lea sobre cualquier tela.
	for i in range(corte.avance, corte.camino.size() - 1):
		if i % 4 < 2:
			draw_line(corte.camino[i], corte.camino[i + 1], Color(0.12, 0.06, 0.16, 0.75), 11.0)
	for i in range(corte.avance, corte.camino.size() - 1):
		if i % 4 < 2:
			draw_line(corte.camino[i], corte.camino[i + 1], TIZA, 6.0)
	if corte.huella.size() > 1:
		draw_polyline(corte.huella, Color("#24142e"), 9.0, true)
	_tijera()
	var pct := float(corte.avance) / (corte.camino.size() - 1)
	var barra := Rect2(_paño.position.x, _paño.end.y + 40.0, _paño.size.x, 18.0)
	draw_rect(barra, Color(0, 0, 0, 0.35))
	draw_rect(Rect2(barra.position, Vector2(barra.size.x * pct, 18.0)), Color("#ffcf4a"))
	_texto("Precisión %d %%" % corte.precision() if corte.avance > 6 else "Arrastra la tijera", barra.end.y + 58.0, 32, Color("#ffeccd"))


func _tijera() -> void:
	var p := corte.punta()
	var sig := corte.camino[mini(corte.avance + 3, corte.camino.size() - 1)]
	var dir := (sig - p).normalized()
	if corte.avance < 3 and _dedo == Vector2.INF:
		draw_circle(p, 34.0 + 8.0 * sin(Time.get_ticks_msec() * 0.006), Color(1, 0.81, 0.29, 0.55), false, 7.0, true)
	var ang := dir.angle()
	var abre := 0.16 + 0.24 * absf(sin(_abre))
	for s: float in [-1.0, 1.0]:
		draw_set_transform(p, ang + s * abre, Vector2.ONE)
		draw_colored_polygon(PackedVector2Array([Vector2(34, 0), Vector2(-26, -7 * s), Vector2(-26, 5 * s)]), Color("#eef1f6"))
		draw_polyline(PackedVector2Array([Vector2(34, 0), Vector2(-26, -7 * s), Vector2(-26, 5 * s), Vector2(34, 0)]), Color("#4b4a5c"), 2.0, true)
		draw_line(Vector2(-26, 0), Vector2(-46, s * -6), Color("#e23a62"), 10.0, true)
		draw_circle(Vector2(-62, s * -10), 15.0, Color("#e23a62"), false, 9.0, true)
	draw_set_transform(p, ang, Vector2.ONE)
	draw_circle(Vector2(-22, 0), 4.0, Color("#4b4a5c"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _pieza() -> void:
	var k := minf(_fin / 0.35, 1.0)
	var m := _paño.get_center()
	var g := 1.0 + 0.10 * sin(k * PI / 2.0)
	var giro := sin(_fin * 5.0) * 0.03 * k
	draw_set_transform(m - (m * g).rotated(giro) + Vector2(10, 18) * k, giro, Vector2(g, g))
	draw_colored_polygon(_molde, Color(0, 0, 0, 0.35))
	draw_set_transform(m - (m * g).rotated(giro) - Vector2(0, 14) * k, giro, Vector2(g, g))
	draw_colored_polygon(_molde, Color.WHITE, _uv, _tela)
	var borde := _molde.duplicate()
	borde.append(_molde[0])
	draw_polyline(borde, TIZA, 5.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var p := corte.precision()
	_texto(("¡Corte perfecto!" if p >= 85 else ("Buen corte" if p >= 50 else "Quedó chueco")) + "  %d %%" % p, _paño.end.y + 50.0, 46, Color("#ffcf4a"))
	_texto("+1 al rasgo fuerte" if p >= 85 else ("Sin bono" if p >= 50 else "−1 al rasgo fuerte"), _paño.end.y + 112.0, 32, Color("#ffeccd"))


func _texto(t: String, y: float, alto: int, c: Color) -> void:
	draw_string_outline(_letra, Vector2(0, y + alto), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, alto, 10, Color("#2a1636"))
	draw_string(_letra, Vector2(0, y + alto), t, HORIZONTAL_ALIGNMENT_CENTER, size.x, alto, c)
