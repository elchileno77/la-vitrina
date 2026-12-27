extends RefCounted
## Biblioteca de cortes, lentes y colores. Cada paquete es un .zip con ficha.json y, si trae malla, mujer.glb u hombre.glb y hebras.png.
## Los del juego están en res://biblioteca; los que carga la persona, en user://biblioteca. Formato en docs/BIBLIOTECA.md.

const Aspecto = preload("res://src/nucleo/aspecto.gd")
const Progreso = preload("res://src/nucleo/progreso.gd")
const PROPIOS := "res://biblioteca/"
const TIPOS := {"peinado": "Corte de pelo", "lentes": "Lentes", "colores": "Colores"}
const RASGOS_COLOR := ["labios", "sombra", "rubor", "unas", "color_pelo"]
const MAX_ARCHIVO := 24 * 1024 * 1024
const MAX_VERTICES := 60000

static var cargados := "user://biblioteca/"
static var fichas := {}  ## id → ficha, con «ruta» y «propio».
static var _mallas := {}
static var _texturas := {}


## Vuelve a leer las carpetas y avisa al aspecto qué hay disponible.
static func leer() -> void:
	fichas.clear()
	_mallas.clear()
	_texturas.clear()
	for carpeta: String in [PROPIOS, cargados]:
		for archivo in DirAccess.get_files_at(carpeta) if DirAccess.dir_exists_absolute(carpeta) else PackedStringArray():
			if not archivo.ends_with(".zip"):
				continue
			var f := _ficha(carpeta + archivo)
			if f.has("error") or (carpeta == PROPIOS and f.id in Progreso.quitados):
				continue
			f.ruta = carpeta + archivo
			f.propio = carpeta == PROPIOS
			fichas[f.id] = f
	var orden := fichas.values()
	orden.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return [int(a.get("orden", 999)), a.nombre] < [int(b.get("orden", 999)), b.nombre])
	fichas.clear()
	for f: Dictionary in orden:
		fichas[f.id] = f
	Aspecto.pelos = [{}, {}]
	Aspecto.lentes = [{}, {}]
	Aspecto.colores = {}
	for f: Dictionary in orden:
		if f.tipo == "colores":
			for r: String in [f.rasgo, "color_mechas"] if f.rasgo == "color_pelo" else [f.rasgo]:
				Aspecto.colores[r] = Aspecto.colores.get(r, []) + f.colores
		else:
			for g in 2:
				if Aspecto.GENEROS[g] in f.para:
					(Aspecto.pelos if f.tipo == "peinado" else Aspecto.lentes)[g][f.id] = f.nombre
	for i in 3:
		Progreso.modelos[i] = Aspecto.sanar(Progreso.modelos[i], i)


## Lee y revisa un paquete. Si no sirve, devuelve {error = motivo}.
static func _ficha(ruta: String) -> Dictionary:
	var z := ZIPReader.new()
	if z.open(ruta) != OK:
		return {error = "no es un paquete válido"}
	var hay := z.get_files()
	var json := JSON.new()
	var ok := "ficha.json" in hay and json.parse(z.read_file("ficha.json").get_string_from_utf8()) == OK
	z.close()
	if not ok or json.data is not Dictionary:
		return {error = "le falta la ficha"}
	var f: Dictionary = json.data
	for k: String in ["id", "nombre", "tipo", "licencia"]:
		if f.get(k) is not String or f[k] == "":
			return {error = "la ficha no dice «%s»" % k}
	if RegEx.create_from_string("^[a-z0-9_]{2,40}$").search(f.id) == null or f.id == Aspecto.SIN_PELO:
		return {error = "el id «%s» no sirve" % f.id}
	if not TIPOS.has(f.tipo):
		return {error = "no conozco el tipo «%s»" % f.tipo}
	if f.tipo == "colores":
		if f.get("rasgo") not in RASGOS_COLOR or f.get("colores") is not Array or f.colores.is_empty() or f.colores.size() > 32 or not f.colores.all(func(c: Variant) -> bool: return c is String and Color.html_is_valid(c)):
			return {error = "la lista de colores no sirve"}
		return f
	if f.get("para") is not Array or f.para.is_empty():
		return {error = "la ficha no dice para quién es"}
	for g: Variant in f.para:
		if g not in Aspecto.GENEROS or "%s.glb" % g not in hay:
			return {error = "le falta el modelo de %s" % g}
	if "hebras.png" not in hay:
		return {error = "le falta la textura"}
	return f


static func _leer_archivo(id: String, archivo: String) -> PackedByteArray:
	var z := ZIPReader.new()
	if not fichas.has(id) or z.open(fichas[id].ruta) != OK:
		return PackedByteArray()
	var b := z.read_file(archivo)
	z.close()
	return b


## Malla nueva para colgar del esqueleto, o null si el paquete no se pudo leer.
static func malla(id: String, genero: int) -> MeshInstance3D:
	var clave := "%s/%d" % [id, genero]
	if not _mallas.has(clave):
		_mallas[clave] = _abrir_malla(_leer_archivo(id, Aspecto.GENEROS[genero] + ".glb"))
	if _mallas[clave].is_empty():
		return null
	var m := MeshInstance3D.new()
	m.mesh = _mallas[clave][0]
	m.skin = _mallas[clave][1]
	return m


static func _abrir_malla(datos: PackedByteArray) -> Array:
	if datos.is_empty():
		return []
	var doc := GLTFDocument.new()
	var estado := GLTFState.new()
	if doc.append_from_buffer(datos, "", estado) != OK:
		return []
	var raiz := doc.generate_scene(estado)
	if raiz == null:
		return []
	var out := []
	var esqueletos := raiz.find_children("*", "Skeleton3D", true, false)
	for m: MeshInstance3D in raiz.find_children("*", "MeshInstance3D", true, false):
		if esqueletos.is_empty() or m.skin == null or m.mesh == null or not out.is_empty():
			continue
		var n := 0
		for s in m.mesh.get_surface_count():
			n += (m.mesh as ArrayMesh).surface_get_array_len(s)
		if n > MAX_VERTICES:
			continue
		# Los huesos se buscan por nombre: el orden cambia de un archivo a otro.
		var piel: Skin = m.skin.duplicate()
		for i in piel.get_bind_count():
			if piel.get_bind_name(i) == &"":
				piel.set_bind_name(i, esqueletos[0].get_bone_name(piel.get_bind_bone(i)))
		out = [m.mesh, piel]
	raiz.free()
	return out


static func textura(id: String) -> Texture2D:
	if not _texturas.has(id):
		var im := Image.new()
		if im.load_png_from_buffer(_leer_archivo(id, "hebras.png")) != OK:
			im = Image.create(4, 4, false, Image.FORMAT_RGBA8)
			im.fill(Color.GRAY)
		if maxi(im.get_width(), im.get_height()) > 2048:
			im.resize(1024, 1024)
		im.generate_mipmaps()
		_texturas[id] = ImageTexture.create_from_image(im)
	return _texturas[id]


static func material(id: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = textura(id)
	m.roughness = 0.2
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Copia un paquete a la biblioteca. Devuelve "" si quedó, o el motivo por el que no.
static func instalar(ruta: String) -> String:
	var datos := FileAccess.get_file_as_bytes(ruta)
	if datos.is_empty() or datos.size() > MAX_ARCHIVO:
		return "no se pudo leer o pesa demasiado"
	DirAccess.make_dir_recursive_absolute(cargados)
	var paso := cargados + "revisar.tmp"
	var w := FileAccess.open(paso, FileAccess.WRITE)
	if w == null:
		return "no hay espacio para guardarlo"
	w.store_buffer(datos)
	w.close()
	var f := _ficha(paso)
	if not f.has("error") and f.tipo != "colores":
		fichas["_revisar"] = {ruta = paso}
		for g: String in f.para:
			if _abrir_malla(_leer_archivo("_revisar", g + ".glb")).is_empty():
				f = {error = "el modelo de %s no sirve" % g}
				break
		fichas.erase("_revisar")
	if not f.has("error") and fichas.has(f.id) and fichas[f.id].propio:
		f = {error = "ya viene con el juego"}
	if f.has("error"):
		DirAccess.remove_absolute(paso)
		return f.error
	DirAccess.rename_absolute(paso, cargados + f.id + ".zip")
	leer()
	return ""


## Los cargados se borran del equipo; los del juego se esconden y se pueden reponer.
static func eliminar(id: String) -> void:
	if not fichas.has(id):
		return
	if fichas[id].propio:
		Progreso.quitados.append(id)
	else:
		DirAccess.remove_absolute(fichas[id].ruta)
	leer()
	Progreso.guardar()


static func reponer() -> void:
	Progreso.quitados.clear()
	leer()
	Progreso.guardar()
