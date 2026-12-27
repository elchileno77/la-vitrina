extends RefCounted
## Cómo se ve cada modelo: cara, piel, peinado, maquillaje y joyas. Solo datos; no conoce nodos.

const Caras = preload("res://src/nucleo/caras.gd")
const GENEROS: Array[String] = ["mujer"]
## Sin pelo siempre se puede: es lo que queda si se quitan todos los cortes.
const SIN_PELO := "rapado"
## Lo que hay en la biblioteca (lo llena src/biblioteca.gd). pelos y lentes: id → nombre, por género; colores: rasgo → lista.
static var pelos: Array[Dictionary] = [{}]
static var lentes: Array[Dictionary] = [{}]
static var colores := {}
const COLOR_PELO: Array[Color] = [Color("#17110f"), Color("#3b2215"), Color("#6b3d1f"), Color("#a5652c"), Color("#d2a45c"), Color("#9c3a1a"), Color("#9a9692"), Color("#b0406f"), Color("#3f5f9e"), Color("#efe3c8"), Color("#c2ad8a"), Color("#5a1426"), Color("#eba6bd"), Color("#a58fd0"), Color("#3f9a94"), Color("#dfe3ea")]
## El primer color de cada paleta, transparente, significa «sin maquillaje».
const LABIOS: Array[Color] = [Color("#00000000"), Color("#c4756bb0"), Color("#b8263cd9"), Color("#7c1530e0"), Color("#d8527ed0"), Color("#d9603ec8"), Color("#6b3a2ed0"), Color("#d99a86a8"), Color("#a8615ac0"), Color("#e58fa0b8"), Color("#e0246bd8"), Color("#8c2f6bd8"), Color("#4a1024e6"), Color("#b5713fc4")]
const SOMBRA: Array[Color] = [Color("#00000000"), Color("#8a5a44a0"), Color("#b9793fb0"), Color("#4c3a55c0"), Color("#2f5f78b0"), Color("#b65a7ea8"), Color("#2b2326c8"), Color("#e3b98fa8"), Color("#a83f3fa8"), Color("#6f8f5cb0")]
const RUBOR: Array[Color] = [Color("#00000000"), Color("#ff9d8a90"), Color("#ff7f8fc0"), Color("#e8946ac0")]
const UNAS: Array[Color] = [Color("#00000000"), Color("#f0c9bdff"), Color("#c01f38ff"), Color("#5b1230ff"), Color("#efe9e2ff"), Color("#1d1a22ff"), Color("#2f8f8aff"), Color("#d9a63cff"), Color("#e889a8ff"), Color("#a994d8ff"), Color("#7fb2e0ff"), Color("#b9b9c4ff")]
const MUESTRA_PIEL: Array[Color] = [Color("#e3bba2"), Color("#c98a5f"), Color("#d8ab86"), Color("#6b432e"), Color("#b98463"), Color("#e6b795")]
const MUESTRA_OJOS: Array[Color] = [Color("#5a2d16"), Color("#5c7a45"), Color("#4a7fb0"), Color("#8a939b"), Color("#a06a35"), Color("#3f8f8c"), Color("#28467c"), Color("#a9cbe0")]
## Formas que se cambian por separado, encima de cualquier rostro. La primera, vacía, deja la del rostro elegido.
const FORMAS := {
	forma_ojos = [["Del rostro", {}], ["Grandes", {ojos_grandes = 1.0, ojos_abiertos = 0.5, ojos_rasgados = 0.0}], ["Almendra", {ojos_grandes = 0.3, ojos_abiertos = 0.0, ojos_rasgados = 0.7}], ["Rasgados", {ojos_grandes = 0.0, ojos_abiertos = -0.2, ojos_rasgados = 1.3}], ["Redondos", {ojos_grandes = 0.5, ojos_abiertos = 1.0, ojos_rasgados = -0.3}], ["Felinos", {ojos_grandes = 0.6, ojos_abiertos = 0.2, ojos_rasgados = 1.5, ceja_arqueada = 0.4}], ["Juntos", {ojos_separados = -0.8}], ["Separados", {ojos_separados = 0.9}]],
	forma_nariz = [["Del rostro", {}], ["Fina", {nariz_fina = 1.0, nariz_corta = 0.2, nariz_griega = 0.0}], ["Respingada", {nariz_fina = 0.5, nariz_corta = 1.1, nariz_griega = -0.4}], ["Recta", {nariz_fina = 0.4, nariz_corta = 0.0, nariz_griega = 0.7}], ["Chica", {nariz_fina = 0.7, nariz_corta = 0.7, nariz_griega = 0.0}], ["Larga", {nariz_fina = 0.4, nariz_corta = -0.6, nariz_griega = 0.2}], ["Ancha", {nariz_fina = -0.8, nariz_corta = 0.2, nariz_griega = 0.0}]],
	forma_boca = [["Del rostro", {}], ["Llena", {labio_alto = 0.7, labio_bajo = 0.9}], ["Delicada", {labio_alto = -0.4, labio_bajo = -0.3, boca_ancha = -0.3}], ["Ancha", {boca_ancha = 1.0, labio_alto = 0.0, labio_bajo = 0.2}], ["Chica", {boca_ancha = -0.7, labio_alto = 0.2, labio_bajo = 0.3}], ["Corazón", {boca_ancha = -0.4, labio_alto = 0.8, labio_bajo = 0.5}], ["Fina", {labio_alto = -0.7, labio_bajo = -0.9}]],
	forma_pomulos = [["Del rostro", {}], ["Marcados", {pomulos = 1.1, mejillas = -0.5}], ["Suaves", {pomulos = -0.2, mejillas = 0.1}], ["Llenos", {pomulos = 0.4, mejillas = 0.8}], ["De pasarela", {pomulos = 1.6, mejillas = -0.9}]],
	forma_menton = [["Del rostro", {}], ["Fino", {menton_fino = 1.1, mandibula = -0.4, menton_largo = 0.0}], ["Corazón", {menton_fino = 1.5, mandibula = -0.7, menton_largo = -0.2}], ["Corto", {menton_fino = 0.5, menton_largo = -0.8}], ["Alargado", {menton_fino = 0.8, menton_largo = 0.4}], ["Ovalado", {menton_fino = 0.3, mandibula = -0.2, menton_largo = -0.1}]],
	forma_cejas = [["Del rostro", {}], ["Altas", {ceja_alta = 1.2, ceja_arqueada = 0.0}], ["Arqueadas", {ceja_alta = 0.9, ceja_arqueada = 1.0}], ["Rectas", {ceja_alta = 0.4, ceja_arqueada = -0.5}], ["Bajas", {ceja_alta = 0.0, ceja_arqueada = 0.0}]],
}
## Cuántas opciones hay de cada rasgo. «pelo» se guarda con su id; lo que viene de la biblioteca también es texto.
const OPCIONES := {
	genero = 1, cara = 50, piel = 6, color_pelo = 16, mechas = 4, color_mechas = 16, cejas = 4, pestanas = 4, ojos = 8,
	labios = 14, acabado = 3, volumen = 3, sombra = 10, rubor = 4, delineado = 2, unas = 12,
	lentes = 4, aros = 4, collar = 5, tiara = 2, pulsera = 4, cartera = 2, forma_ojos = 8, forma_nariz = 7, forma_boca = 7, forma_pomulos = 5, forma_menton = 6, forma_cejas = 5, guantes = 2, zapatos = 3,
}
const INICIALES := [
	{genero = 0, cara = 0, piel = 0, pelo = "ondas", color_pelo = 1, mechas = 1, color_mechas = 4, cejas = 0, pestanas = 1, ojos = 1, labios = 8, acabado = 2, volumen = 1, sombra = 1, rubor = 1, delineado = 1, unas = 2, lentes = 0, aros = 2, collar = 1, tiara = 0, pulsera = 1, cartera = 0, forma_ojos = 0, forma_nariz = 0, forma_boca = 0, forma_pomulos = 0, forma_menton = 0, forma_cejas = 0, guantes = 0, zapatos = 2},
	{genero = 0, cara = 1, piel = 3, pelo = "mono", color_pelo = 0, mechas = 0, color_mechas = 2, cejas = 1, pestanas = 1, ojos = 0, labios = 3, acabado = 1, volumen = 0, sombra = 2, rubor = 3, delineado = 1, unas = 7, lentes = 0, aros = 2, collar = 2, tiara = 0, pulsera = 1, cartera = 0, forma_ojos = 0, forma_nariz = 0, forma_boca = 0, forma_pomulos = 0, forma_menton = 0, forma_cejas = 0, guantes = 0, zapatos = 2},
	{genero = 0, cara = 2, piel = 2, pelo = "lob", color_pelo = 0, mechas = 0, color_mechas = 12, cejas = 1, pestanas = 2, ojos = 0, labios = 2, acabado = 1, volumen = 0, sombra = 7, rubor = 1, delineado = 1, unas = 1, lentes = 0, aros = 3, collar = 3, tiara = 0, pulsera = 0, cartera = 0, forma_ojos = 0, forma_nariz = 0, forma_boca = 0, forma_pomulos = 0, forma_menton = 0, forma_cejas = 0, guantes = 0, zapatos = 2},
]


static func iniciales() -> Array:
	return INICIALES.duplicate(true)


## Colores del rasgo que trae el juego.
static func paleta(rasgo: String) -> Array[Color]:
	match rasgo:
		"labios": return LABIOS
		"sombra": return SOMBRA
		"rubor": return RUBOR
		"unas": return UNAS
		"piel": return MUESTRA_PIEL
		"ojos": return MUESTRA_OJOS
		"color_pelo", "color_mechas": return COLOR_PELO
	return []


## Color guardado: un número de la paleta del juego o el texto de uno de la biblioteca.
static func color(rasgo: String, v: Variant) -> Color:
	return Color(v as String) if v is String else paleta(rasgo)[int(v)]


## Completa y corrige un aspecto guardado; lo que falte, no exista o se haya eliminado toma otro valor.
static func sanar(v: Variant, modelo: int) -> Dictionary:
	var a: Dictionary = INICIALES[modelo].duplicate()
	if v is Dictionary:
		for k: String in OPCIONES:
			var x: Variant = v.get(k)
			if (x is int or x is float) and int(x) >= 0 and int(x) < OPCIONES[k]:
				a[k] = int(x)
			elif x is String and (x in colores.get(k, []) or (k == "lentes" and lentes[a.genero].has(x))):
				a[k] = x
		if v.get("pelo") is String and (v.pelo == SIN_PELO or pelos[a.genero].has(v.pelo)):
			a.pelo = v.pelo
	if a.pelo != SIN_PELO and not pelos[a.genero].has(a.pelo):
		a.pelo = SIN_PELO if pelos[a.genero].is_empty() else pelos[a.genero].keys()[0]
	return a


static func al_azar(modelo: int) -> Dictionary:
	var a := {}
	for k: String in OPCIONES:
		a[k] = randi() % int(OPCIONES[k])
	# La mitad de las veces, colores de pelo naturales.
	if randf() < 0.5:
		a.color_pelo = randi() % 6
		a.color_mechas = a.color_pelo + 1
	# La piel suele ir con el rostro; tiara, lentes y cartera, solo a veces.
	if randf() < 0.8:
		a.piel = Caras.PIEL[a.cara]
	for k: String in ["tiara", "lentes", "cartera", "forma_ojos", "forma_nariz", "forma_boca", "forma_pomulos", "forma_menton", "forma_cejas"]:
		if randf() < 0.6:
			a[k] = 0
	a.guantes = 0
	if not pelos[a.genero].is_empty():
		a.pelo = pelos[a.genero].keys().pick_random()
	return sanar(a, modelo)
