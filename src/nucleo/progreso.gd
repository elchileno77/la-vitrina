extends RefCounted
## Avance guardado en el teléfono. Sin red ni datos personales.

const Aspecto = preload("aspecto.gd")
static var ruta := "user://progreso.json"
static var estrellas: Array = []  ## Por nivel terminado.
static var vitrina: Array = []    ## Últimos atuendos ganados: [modelo, [prenda, tela] x3].
static var modelos: Array = Aspecto.iniciales()  ## Aspecto de cada una de las tres personas.
const MAX_PERSONAJES := 60
static var personajes: Array = []  ## Guardados: {id, nombre, listo, aspecto}.
static var abiertos: Array = ["", "", ""]  ## Qué personaje guardado está puesto en cada modelo.
static var quitados: Array = []   ## Paquetes del juego que se eliminaron de la biblioteca.
static var sonido := true


## Lo que depende de la biblioteca se revisa después, en src/biblioteca.gd: aquí se lee tal cual.
static func cargar() -> void:
	estrellas = []
	vitrina = []
	modelos = Aspecto.iniciales()
	quitados = []
	personajes = []
	abiertos = ["", "", ""]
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
			if d.modelos[i] is Dictionary:
				modelos[i] = d.modelos[i]
	if d.get("personajes") is Array:
		for p: Variant in d.personajes:
			if p is Dictionary and p.get("id") is String and p.get("nombre") is String and p.get("aspecto") is Dictionary and personajes.size() < MAX_PERSONAJES:
				personajes.append({id = p.id, nombre = p.nombre.left(24), listo = p.get("listo") == true, aspecto = p.aspecto})
	if d.get("abiertos") is Array and d.abiertos.size() == 3:
		for i in 3:
			abiertos[i] = d.abiertos[i] if d.abiertos[i] is String and not personaje(d.abiertos[i]).is_empty() else ""
	if d.get("quitados") is Array:
		quitados = (d.quitados as Array).filter(func(x: Variant) -> bool: return x is String)
	sonido = d.get("sonido") != false


static func _valido(v: Variant) -> bool:
	if v is not Array or v.size() != 2 or v[0] is not float or int(v[0]) not in [0, 1, 2] or v[1] is not Array or v[1].size() != 3:
		return false
	return v[1].all(func(p: Variant) -> bool: return p is Array and p.size() == 2 and p[0] is String and p[1] is String)


static func guardar() -> void:
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({estrellas = estrellas, vitrina = vitrina, modelos = modelos, quitados = quitados, personajes = personajes, abiertos = abiertos, sonido = sonido}))


static func personaje(id: String) -> Dictionary:
	for p: Dictionary in personajes:
		if p.id == id:
			return p
	return {}


## Guarda el aspecto de un modelo. Si ya venía de un personaje guardado, lo actualiza. Devuelve false si no caben más.
static func guardar_personaje(modelo: int, nombre: String, listo: bool) -> bool:
	var p := personaje(abiertos[modelo])
	if p.is_empty():
		if personajes.size() >= MAX_PERSONAJES:
			return false
		p = {id = "%d_%d" % [int(Time.get_unix_time_from_system()), randi() % 1000000]}
		personajes.push_front(p)
		abiertos[modelo] = p.id
	p.nombre = nombre.strip_edges().left(24) if nombre.strip_edges() != "" else "Sin nombre"
	p.listo = listo
	p.aspecto = modelos[modelo].duplicate()
	guardar()
	return true


static func abrir_personaje(id: String, modelo: int) -> void:
	var p := personaje(id)
	if not p.is_empty():
		modelos[modelo] = Aspecto.sanar(p.aspecto, modelo)
		abiertos[modelo] = id
		guardar()


static func borrar_personaje(id: String) -> void:
	personajes = personajes.filter(func(p: Dictionary) -> bool: return p.id != id)
	abiertos = abiertos.map(func(a: String) -> String: return "" if a == id else a)
	guardar()


static func ganar(n: int, e: int, atuendo: Array) -> void:
	if n < estrellas.size():
		estrellas[n] = maxi(estrellas[n], e)
	elif n == estrellas.size():
		estrellas.append(e)
	vitrina.push_front(atuendo)
	vitrina.resize(mini(vitrina.size(), 2))
	guardar()
