extends RefCounted
## Un encargo: tres piezas, telas con metros contados y tres jurados.

const Reglas = preload("reglas.gd")
var nivel: Dictionary
var metros: Dictionary = {}
var piezas: Array = [{}, {}, {}]  ## Por parte: {prenda, tela, corte} o vacío.
var historial: Array[int] = []


func _init(datos: Dictionary) -> void:
	nivel = datos
	for t: String in nivel.telas:
		metros[t] = int(nivel.telas[t])


func puede(prenda: String, tela: String) -> bool:
	return tela == "retazo" or int(metros.get(tela, 0)) >= int(Reglas.PRENDAS[prenda].metros)


func coser(prenda: String, tela: String, corte: int) -> bool:
	var parte: int = Reglas.PRENDAS[prenda].parte
	if not piezas[parte].is_empty() or not puede(prenda, tela) or prenda not in nivel.prendas[parte]:
		return false
	if tela != "retazo":
		metros[tela] -= int(Reglas.PRENDAS[prenda].metros)
	piezas[parte] = {prenda = prenda, tela = tela, corte = corte}
	historial.append(parte)
	return true


## Quita la última pieza y devuelve su tela.
func descoser() -> int:
	if historial.is_empty():
		return -1
	var parte: int = historial.pop_back()
	var p: Dictionary = piezas[parte]
	if p.tela != "retazo":
		metros[p.tela] += int(Reglas.PRENDAS[p.prenda].metros)
	piezas[parte] = {}
	return parte


func puntos_de(parte: int) -> Array[int]:
	var p: Dictionary = piezas[parte]
	if p.is_empty():
		return [0, 0, 0, 0]
	return Reglas.puntos(p.prenda, p.tela, parte == int(nivel.destacada), p.corte)


func total() -> Array[int]:
	var t: Array[int] = [0, 0, 0, 0]
	for i in 3:
		t = Reglas.sumar(t, puntos_de(i))
	return t


func completa() -> bool:
	return piezas.all(func(p: Dictionary) -> bool: return not p.is_empty())


func estrellas() -> int:
	return Reglas.estrellas(total(), nivel.jurados) if completa() else 0


func gana() -> bool:
	return estrellas() >= 2
