extends RefCounted
## Tema y piezas de interfaz.

const Rasgo = preload("rasgo.gd")
const TINTA := Color("#33203f")
const CREMA := Color("#fff6ea")
const ORO := Color("#ffc93c")
const ROSA := Color("#e23a62")


static func caja(c: Color, radio := 22, borde := Color.TRANSPARENT, margen := 12, ancho := 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radio)
	s.set_content_margin_all(margen)
	if borde.a > 0.0:
		s.border_color = borde
		s.set_border_width_all(ancho)
	return s


static func tema() -> Theme:
	var t := Theme.new()
	t.default_font = load("res://assets/fuentes/NotoSans-Bold.ttf")
	t.default_font_size = 28
	t.set_color("font_color", "Label", TINTA)
	for e: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(e, "Button", TINTA)
	t.set_color("font_disabled_color", "Button", Color(TINTA, 0.45))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	return t


static func boton(texto: String, color: Color, accion: Callable, letra := 32) -> Button:
	var b := Button.new()
	b.text = texto
	b.add_theme_font_size_override("font_size", letra)
	var n := caja(color, 24)
	n.border_width_bottom = 8
	n.border_color = color.darkened(0.25)
	var p := caja(color.darkened(0.08), 24)
	p.border_width_top = 5
	p.border_color = Color.TRANSPARENT
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", n)
	b.add_theme_stylebox_override("pressed", p)
	b.add_theme_stylebox_override("disabled", caja(Color("#cfc3cf"), 24))
	b.pressed.connect(accion)
	return b


static func texto(t: String, alto := 28, c := TINTA, borde := 0) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", alto)
	l.add_theme_color_override("font_color", c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if borde > 0:
		l.add_theme_constant_override("outline_size", borde)
		l.add_theme_color_override("font_outline_color", TINTA)
	return l


## Letra de portada de revista, con aire entre letras.
static func titulo(t: String, alto: int, c := CREMA, aire := 0) -> Label:
	var l := texto(t, alto, c)
	var f := FontVariation.new()
	f.base_font = load("res://assets/fuentes/Titulo.ttf")
	f.spacing_glyph = aire
	l.add_theme_font_override("font", f)
	return l


## Botón fino para dejar ver la escena: lleno de oro o solo el contorno.
static func boton_fino(t: String, lleno: bool, accion: Callable, letra := 28) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_size_override("font_size", letra)
	var tono := ORO.lerp(Color("#f3d9a4"), 0.55)
	for e: String in ["normal", "hover", "pressed"]:
		var s := caja(tono if lleno else Color(0.08, 0.03, 0.10, 0.45), 60, tono if lleno else Color(tono, 0.65), 12, 2)
		if e == "pressed":
			s.bg_color = s.bg_color.darkened(0.15) if lleno else Color(tono, 0.25)
		b.add_theme_stylebox_override(e, s)
	for e: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(e, TINTA if lleno else CREMA)
	b.pressed.connect(accion)
	return b


## Sombra que sube desde el borde para que se lean los botones.
static func velo(alto: float, arriba := false) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(0.05, 0.015, 0.07, 0.0))
	g.set_color(1, Color(0.05, 0.015, 0.07, 0.94))
	g.add_point(0.62, Color(0.05, 0.015, 0.07, 0.72))
	var x := GradientTexture2D.new()
	x.gradient = g
	x.fill_from = Vector2(0, 1.0 if arriba else 0.0)
	x.fill_to = Vector2(0, 0.0 if arriba else 1.0)
	var r := TextureRect.new()
	r.texture = x
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.anchor_right = 1.0
	r.anchor_top = 0.0 if arriba else 1.0
	r.anchor_bottom = r.anchor_top
	r.offset_top = 0.0 if arriba else -alto
	r.offset_bottom = alto if arriba else 0.0
	return r


static func fila(sep := 10, vertical := false) -> BoxContainer:
	var f: BoxContainer = VBoxContainer.new() if vertical else HBoxContainer.new()
	f.add_theme_constant_override("separation", sep)
	f.alignment = BoxContainer.ALIGNMENT_CENTER
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return f


## Muestra de color; transparente significa «nada».
static func muestra(c: Color, elegida: bool, accion: Callable) -> Button:
	var b := Button.new()
	var nada := c.a == 0.0
	var s := caja(CREMA if nada else c, 18, ROSA if elegida else Color("#8d7690"), 4, 7 if elegida else 2)
	for e: String in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(e, s)
	if nada:
		b.text = "No"
		b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(accion)
	return b


## Símbolos con su número, solo de los rasgos que suman.
static func rasgos(r: Array, doble := false) -> Control:
	var f := fila(3)
	for i in 4:
		if int(r[i]) > 0:
			f.add_child(Rasgo.new(i, 28))
			f.add_child(texto(str(int(r[i]) * (2 if doble else 1)), 24))
	if f.get_child_count() == 0:
		f.add_child(texto("sin puntos", 18, Color(TINTA, 0.7)))
	return f


## Botón con contenido propio.
static func tarjeta(contenido: Control, elegida: bool, accion: Callable, activa := true) -> Button:
	var b := Button.new()
	b.disabled = not activa
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var s := caja(Color.WHITE if elegida else CREMA, 20, ROSA if elegida else Color("#d9c5d6"), 6, 6 if elegida else 3)
	for e: String in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(e, s)
	contenido.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	contenido.mouse_filter = Control.MOUSE_FILTER_IGNORE
	contenido.modulate.a = 1.0 if activa else 0.4
	b.add_child(contenido)
	b.pressed.connect(accion)
	return b


static func estrellas(n: int, alto := 60) -> Control:
	var f := fila(6)
	for i in 3:
		var e := Estrella.new()
		e.llena = i < n
		e.custom_minimum_size = Vector2(alto, alto)
		f.add_child(e)
	return f


class Estrella extends Control:
	var llena := false

	func _draw() -> void:
		var v := PackedVector2Array()
		var r := size.y / 2.0
		for i in 10:
			v.append(size / 2.0 + Vector2.UP.rotated(TAU * i / 10.0) * r * (0.96 if i % 2 == 0 else 0.48))
		draw_colored_polygon(v, ORO if llena else Color("#cdbccb"))
		v.append(v[0])
		draw_polyline(v, Color("#c98a12") if llena else Color("#a996aa"), maxf(2.0, r * 0.10), true)
