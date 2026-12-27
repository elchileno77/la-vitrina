extends RefCounted
## Prendas, telas y puntaje. No conoce pantallas ni nodos.

enum { ELEGANTE, COMODO, ATREVIDO, ABRIGADO }
const RASGOS: Array[String] = ["Elegante", "Cómodo", "Atrevido", "Abrigado"]
const PARTES: Array[String] = ["arriba", "abajo", "accesorio"]
## metros: tela que gasta. r: puntos por rasgo, en el orden de RASGOS. entero: ocupa también la parte de abajo.
const PRENDAS := {
	"polera": {nombre = "Polera", parte = 0, metros = 1, r = [0, 2, 0, 0]},
	"blusa": {nombre = "Camisa", parte = 0, metros = 2, r = [2, 1, 0, 0]},
	"chaqueta": {nombre = "Chaqueta", parte = 0, metros = 2, r = [1, 0, 2, 0]},
	"abrigo": {nombre = "Suéter", parte = 0, metros = 3, r = [1, 0, 0, 3]},
	"top": {nombre = "Top", parte = 0, metros = 1, r = [0, 1, 2, 0]},
	"blazer": {nombre = "Blazer", parte = 0, metros = 3, r = [3, 0, 0, 1]},
	"vestido": {nombre = "Vestido", parte = 0, metros = 2, r = [2, 3, 1, 0], entero = true},
	"gala": {nombre = "Vestido largo", parte = 0, metros = 3, r = [5, 0, 2, 0], entero = true},
	"corse": {nombre = "Corsé", parte = 0, metros = 1, r = [2, 0, 2, 0]},
	"tapado": {nombre = "Abrigo largo", parte = 0, metros = 4, r = [3, 0, 0, 3]},
	"coctel": {nombre = "Cóctel", parte = 0, metros = 3, r = [3, 1, 2, 0], entero = true},
	"sirena": {nombre = "Sirena", parte = 0, metros = 4, r = [4, 0, 3, 0], entero = true},
	"alfombra": {nombre = "Alfombra roja", parte = 0, metros = 4, r = [4, 0, 4, 0], entero = true},
	"baile": {nombre = "Princesa", parte = 0, metros = 5, r = [6, 0, 1, 0], entero = true},
	"tubo": {nombre = "Falda tubo", parte = 1, metros = 2, r = [3, 0, 1, 0]},
	"short": {nombre = "Short", parte = 1, metros = 1, r = [0, 1, 1, 0]},
	"pantalon": {nombre = "Pantalón", parte = 1, metros = 2, r = [1, 1, 0, 1]},
	"campana": {nombre = "Campana", parte = 1, metros = 3, r = [0, 1, 3, 0]},
	"falda": {nombre = "Falda larga", parte = 1, metros = 3, r = [3, 0, 0, 1]},
	"minifalda": {nombre = "Minifalda", parte = 1, metros = 1, r = [0, 0, 3, 0]},
	"sombrero": {nombre = "Sombrero", parte = 2, metros = 1, r = [1, 0, 1, 0]},
	"boina": {nombre = "Boina", parte = 2, metros = 1, r = [0, 1, 0, 1]},
	"bufanda": {nombre = "Bufanda", parte = 2, metros = 1, r = [0, 0, 0, 2]},
	"capa": {nombre = "Capa", parte = 2, metros = 2, r = [2, 0, 1, 0]},
}
const TELAS := {
	"retazo": {nombre = "Retazos", r = [0, 0, 0, 0], color = Color("#a99f96")},
	"algodon": {nombre = "Algodón", r = [0, 2, 0, 0], color = Color("#ee7a72")},
	"seda": {nombre = "Seda", r = [2, 0, 0, 0], color = Color("#7d3a92")},
	"mezclilla": {nombre = "Mezclilla", r = [0, 1, 1, 0], color = Color("#3f6397")},
	"lana": {nombre = "Lana", r = [0, 0, 0, 2], color = Color("#1f6e66")},
	"lunares": {nombre = "Lunares", r = [1, 0, 1, 0], color = Color("#f0b433")},
	"lentejuelas": {nombre = "Lentejuelas", r = [0, 0, 2, 0], color = Color("#d3265f")},
	"saten": {nombre = "Satén", r = [2, 0, 1, 0], color = Color("#b3101f")},
	"terciopelo": {nombre = "Terciopelo", r = [2, 0, 0, 1], color = Color("#0c4a3c")},
	"encaje": {nombre = "Encaje", r = [1, 0, 2, 0], color = Color("#5d4f57")},
}
const CORTE_PERFECTO := 85
const CORTE_MALO := 50


static func de_parte(parte: int) -> Array:
	return PRENDAS.keys().filter(func(p: String) -> bool: return PRENDAS[p].parte == parte)


static func es_entero(prenda: String) -> bool:
	return PRENDAS.has(prenda) and PRENDAS[prenda].get("entero", false)


## Un vestido cuenta doble si se destaca lo de arriba o lo de abajo.
static func destaca(prenda: String, destacada: int) -> bool:
	return PRENDAS[prenda].parte == destacada or (es_entero(prenda) and destacada == 1)


## Puntos de una pieza. La parte destacada cuenta la tela doble.
## Un corte perfecto suma 1 al rasgo fuerte de la prenda; uno malo lo resta.
static func puntos(prenda: String, tela: String, destacada: bool, corte := CORTE_MALO) -> Array[int]:
	var out: Array[int] = []
	for i in 4:
		out.append(int(PRENDAS[prenda].r[i]) + int(TELAS[tela].r[i]) * (2 if destacada else 1))
	if corte >= CORTE_PERFECTO:
		out[fuerte(prenda)] += 1
	elif corte < CORTE_MALO:
		out[fuerte(prenda)] -= 1
	return out


static func fuerte(prenda: String) -> int:
	var r: Array = PRENDAS[prenda].r
	return r.find(r.max())


static func sumar(a: Array, b: Array) -> Array[int]:
	var out: Array[int] = []
	for i in 4:
		out.append(int(a[i]) + int(b[i]))
	return out


static func estrellas(total: Array, jurados: Array) -> int:
	return jurados.filter(func(j: Array) -> bool: return int(total[int(j[0])]) >= int(j[1])).size()


## Recorre todos los atuendos posibles sin contar bonos de corte.
## Devuelve {total, tres, dos, mejor}: mejor es una solución de tres estrellas o [].
static func analizar(nivel: Dictionary) -> Dictionary:
	var telas: Array = nivel.telas.keys() + ["retazo"]
	var piezas: Array = []
	for parte in 3:
		var lista: Array = []
		for prenda: String in nivel.prendas[parte]:
			for t in telas.size():
				lista.append([prenda, telas[t], t, int(PRENDAS[prenda].metros), puntos(prenda, telas[t], destaca(prenda, int(nivel.destacada)))])
		piezas.append(lista)
	var res := {total = 0, tres = 0, dos = 0, mejor = []}
	for a: Array in piezas[0]:
		for b: Array in [["", "", 0, 0, [0, 0, 0, 0]]] if es_entero(a[0]) else piezas[1]:
			var ab := sumar(a[4], b[4])
			for c: Array in piezas[2]:
				var gasto := [0, 0, 0, 0, 0, 0, 0]
				for x: Array in [a, b, c]:
					gasto[x[2]] += x[3]
				var cabe := true
				for t in telas.size() - 1:
					cabe = cabe and gasto[t] <= int(nivel.telas[telas[t]])
				if not cabe:
					continue
				res.total += 1
				var e := estrellas(sumar(ab, c[4]), nivel.jurados)
				if e >= 2:
					res.dos += 1
				if e == 3:
					res.tres += 1
					if res.mejor.is_empty():
						res.mejor = [[a[0], a[1]], [b[0], b[1]], [c[0], c[1]]]
	return res
