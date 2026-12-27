extends Control
## Símbolo de un rasgo, con forma y color propios para no depender solo del color.

const COLORES: Array[Color] = [Color("#a25be0"), Color("#38a86b"), Color("#f07b22"), Color("#2f86d6")]
var tipo := 0
var tachado := false


func _init(que := 0, lado := 34.0) -> void:
	tipo = que
	custom_minimum_size = Vector2(lado, lado)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var l := minf(size.x, size.y)
	var o := (size - Vector2(l, l)) / 2.0
	var c := COLORES[tipo]
	match tipo:
		0: # diamante
			_forma([18, 30, 32, 14, 68, 14, 82, 30, 50, 88], c, o, l)
			_forma([36, 32, 64, 32, 50, 72], c.lightened(0.45), o, l)
		1: # nube
			for q: Vector3 in [Vector3(30, 58, 20), Vector3(50, 42, 25), Vector3(72, 56, 20)]:
				draw_circle(o + Vector2(q.x, q.y) * l / 100.0, q.z * l / 100.0, c, true, -1.0, true)
			_forma([30, 56, 72, 56, 72, 77, 30, 78], c, o, l)
		2: # rayo
			_forma([58, 6, 20, 56, 46, 56, 38, 95, 80, 40, 54, 40], c, o, l)
		3: # copo
			for i in 3:
				var d := Vector2.from_angle(PI / 2 + PI * i / 3) * l * 0.42
				var m := o + Vector2(l, l) / 2.0
				draw_line(m - d, m + d, c, l * 0.11, true)
				for s: float in [-1.0, 1.0]:
					for g: float in [-0.7, 0.7]:
						draw_line(m + d * s * 0.52, m + d * s * 0.52 + (d * s).rotated(g) * 0.42, c, l * 0.08, true)


func _forma(p: Array, c: Color, o: Vector2, l: float) -> void:
	var v := PackedVector2Array()
	for i in range(0, p.size(), 2):
		v.append(o + Vector2(p[i], p[i + 1]) * l / 100.0)
	draw_colored_polygon(v, c)
	v.append(v[0])
	draw_polyline(v, c, 1.5, true)
