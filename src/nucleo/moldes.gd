extends RefCounted
## Moldes de corte propios. Coordenadas de 0 a 100; los que llevan espejo dan solo el lado derecho, de arriba hacia abajo.

const MEDIOS := {
	"polera": [50, 20, 60, 17, 66, 10, 92, 26, 84, 45, 71, 38, 72, 90, 50, 91],
	"blusa": [50, 19, 57, 17, 62, 9, 82, 13, 96, 32, 86, 50, 70, 40, 65, 57, 80, 90, 50, 94],
	"chaqueta": [50, 34, 63, 9, 80, 16, 95, 70, 82, 74, 72, 40, 73, 89, 54, 91, 50, 84],
	"abrigo": [50, 17, 60, 14, 66, 8, 80, 14, 96, 56, 85, 61, 71, 37, 73, 88, 50, 89],
	"short": [50, 20, 78, 20, 90, 78, 58, 82, 50, 52],
	"pantalon": [50, 8, 72, 8, 78, 93, 58, 94, 50, 38],
	"campana": [50, 8, 70, 8, 71, 50, 90, 93, 57, 95, 50, 38],
	"falda": [50, 11, 64, 10, 78, 50, 93, 86, 73, 93, 50, 95],
	"capa": [50, 24, 59, 21, 64, 10, 84, 34, 95, 82, 73, 92, 50, 89],
}
const ENTEROS := {
	"bufanda": [36, 6, 62, 7, 65, 35, 60, 62, 67, 92, 38, 94, 33, 64, 38, 36],
	"boina": [46, 20, 47, 7, 53, 7, 54, 20, 78, 26, 94, 46, 94, 66, 78, 84, 50, 90, 22, 84, 6, 66, 6, 46, 22, 26],
	"sombrero": [50, 18, 70, 24, 74, 56, 95, 68, 88, 82, 50, 88, 12, 82, 5, 68, 26, 56, 30, 24],
}


static func contorno(prenda: String, lienzo: Rect2) -> PackedVector2Array:
	var crudo := PackedVector2Array()
	if MEDIOS.has(prenda):
		var m: Array = MEDIOS[prenda]
		for i in range(0, m.size(), 2):
			crudo.append(Vector2(m[i], m[i + 1]))
		for i in range(m.size() - 4, 0, -2):
			crudo.append(Vector2(100 - m[i], m[i + 1]))
	else:
		var e: Array = ENTEROS[prenda]
		for i in range(0, e.size(), 2):
			crudo.append(Vector2(e[i], e[i + 1]))
	# Redondea las esquinas (Chaikin) para que el dedo pueda seguirlas.
	for vuelta in 2:
		var suave := PackedVector2Array()
		for i in crudo.size():
			var a := crudo[i]
			var b := crudo[(i + 1) % crudo.size()]
			suave.append(a.lerp(b, 0.22))
			suave.append(a.lerp(b, 0.78))
		crudo = suave
	var out := PackedVector2Array()
	for p in crudo:
		out.append(lienzo.position + p / 100.0 * lienzo.size)
	return out
