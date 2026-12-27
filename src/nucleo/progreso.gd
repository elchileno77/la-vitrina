extends RefCounted
## Avance guardado en el teléfono. Sin red ni datos personales.

const Aspecto = preload("aspecto.gd")
static var ruta := "user://progreso.json"
static var estrellas: Array = []  ## Por nivel terminado.
static var vitrina: Array = []    ## Últimos atuendos ganados: [modelo, [prenda, tela] x3].
static var modelos: Array = Aspecto.iniciales()  ## Aspecto de cada una de las tres personas.
static var sonido := true


static func cargar() -> void:
	estrellas = []
	vitrina = []
	modelos = Aspecto.iniciales()
	sonido = true
	if not FileAccess.file_exists(ruta):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(ruta)) != OK or json.data is not Dictionary:
		return
	var d: Dictionary = json.data
	if d.get("estrellas") is Array:
		for e: Variant in d.estrellas:
			estrellas.append(clampi(int(e), 2, 3) if e is float else 2)
	if d.get("vitrina") is Array:
		vitrina = (d.vitrina as Array).filter(_valido)
	if d.get("modelos") is Array:
		for i in mini(3, d.modelos.size()):
			modelos[i] = Aspecto.sanar(d.modelos[i], i)
	sonido = d.get("sonido") != false


static func _valido(v: Variant) -> bool:
	if v is not Array or v.size() != 2 or v[0] is not float or int(v[0]) not in [0, 1, 2] or v[1] is not Array or v[1].size() != 3:
		return false
	return v[1].all(func(p: Variant) -> bool: return p is Array and p.size() == 2 and p[0] is String and p[1] is String)


static func guardar() -> void:
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({estrellas = estrellas, vitrina = vitrina, modelos = modelos, sonido = sonido}))


static func ganar(n: int, e: int, atuendo: Array) -> void:
	if n < estrellas.size():
		estrellas[n] = maxi(estrellas[n], e)
	elif n == estrellas.size():
		estrellas.append(e)
	vitrina.push_front(atuendo)
	vitrina.resize(mini(vitrina.size(), 2))
	guardar()
