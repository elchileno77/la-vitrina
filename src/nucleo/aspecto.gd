extends RefCounted
## Cómo se ve cada modelo: cara, piel, peinado, maquillaje y joyas. Solo datos; no conoce nodos.

enum { MUJER, HOMBRE }
const GENEROS: Array[String] = ["mujer", "hombre"]
const PELOS := [
	{"largo": "Largo", "cola": "Cola", "trenza": "Trenza", "bob": "Melena corta", "chasquilla": "Chasquilla", "afro": "Afro"},
	{"corto1": "Peinado", "corto2": "Corto", "corto3": "Al ras", "corto4": "Rapado", "melena": "Melena", "afro": "Afro"},
]
const COLOR_PELO: Array[Color] = [Color("#17110f"), Color("#3b2215"), Color("#6b3d1f"), Color("#a5652c"), Color("#d2a45c"), Color("#9c3a1a"), Color("#9a9692"), Color("#b0406f"), Color("#3f5f9e")]
## El primer color de cada paleta, transparente, significa «sin maquillaje».
const LABIOS: Array[Color] = [Color("#00000000"), Color("#c4756bb0"), Color("#b8263cd9"), Color("#7c1530e0"), Color("#d8527ed0"), Color("#d9603ec8"), Color("#6b3a2ed0")]
const SOMBRA: Array[Color] = [Color("#00000000"), Color("#8a5a44a0"), Color("#b9793fb0"), Color("#4c3a55c0"), Color("#2f5f78b0"), Color("#b65a7ea8"), Color("#2b2326c8")]
const RUBOR: Array[Color] = [Color("#00000000"), Color("#ff9d8a90"), Color("#ff7f8fc0"), Color("#e8946ac0")]
const UNAS: Array[Color] = [Color("#00000000"), Color("#f0c9bdff"), Color("#c01f38ff"), Color("#5b1230ff"), Color("#efe9e2ff"), Color("#1d1a22ff"), Color("#2f8f8aff"), Color("#d9a63cff")]
const MUESTRA_PIEL: Array[Color] = [Color("#e3bba2"), Color("#c98a5f"), Color("#d8ab86"), Color("#6b432e")]
const MUESTRA_OJOS: Array[Color] = [Color("#5a2d16"), Color("#5c7a45"), Color("#4a7fb0"), Color("#8a939b")]
## Cuántas opciones hay de cada rasgo. «pelo» se guarda con su nombre.
const OPCIONES := {
	genero = 2, cara = 4, piel = 4, color_pelo = 9, cejas = 4, pestanas = 4, ojos = 4,
	labios = 7, sombra = 7, rubor = 4, delineado = 2, unas = 8,
	lentes = 3, aros = 2, collar = 2, guantes = 2, zapatos = 2,
}
const INICIALES := [
	{genero = 0, cara = 0, piel = 0, pelo = "largo", color_pelo = 1, cejas = 0, pestanas = 1, ojos = 1, labios = 2, sombra = 2, rubor = 1, delineado = 1, unas = 2, lentes = 0, aros = 1, collar = 1, guantes = 0, zapatos = 1},
	{genero = 1, cara = 1, piel = 3, pelo = "corto2", color_pelo = 0, cejas = 1, pestanas = 0, ojos = 0, labios = 0, sombra = 0, rubor = 0, delineado = 0, unas = 0, lentes = 0, aros = 0, collar = 0, guantes = 0, zapatos = 0},
	{genero = 0, cara = 2, piel = 2, pelo = "chasquilla", color_pelo = 0, cejas = 1, pestanas = 2, ojos = 0, labios = 4, sombra = 5, rubor = 2, delineado = 1, unas = 1, lentes = 0, aros = 1, collar = 0, guantes = 0, zapatos = 0},
]


static func iniciales() -> Array:
	return INICIALES.duplicate(true)


## Completa y corrige un aspecto guardado; lo que falte o no exista toma el valor inicial.
static func sanar(v: Variant, modelo: int) -> Dictionary:
	var a: Dictionary = INICIALES[modelo].duplicate()
	if v is Dictionary:
		for k: String in OPCIONES:
			var x: Variant = v.get(k)
			if (x is int or x is float) and int(x) >= 0 and int(x) < OPCIONES[k]:
				a[k] = int(x)
		if v.get("pelo") is String and PELOS[a.genero].has(v.pelo):
			a.pelo = v.pelo
	if not PELOS[a.genero].has(a.pelo):
		a.pelo = PELOS[a.genero].keys()[0]
	return a


static func al_azar(modelo: int) -> Dictionary:
	var a := {}
	for k: String in OPCIONES:
		a[k] = randi() % int(OPCIONES[k])
	if a.genero == HOMBRE:
		for k: String in ["labios", "sombra", "rubor", "delineado", "unas", "aros", "collar"]:
			a[k] = 0
	a.guantes = 0
	a.pelo = PELOS[a.genero].keys().pick_random()
	a.color_pelo = randi() % 6
	return sanar(a, modelo)
