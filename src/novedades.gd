extends HTTPRequest
## Pregunta una vez, al abrir, si hay una versión nueva publicada en GitHub. Sin internet no pasa nada.

signal hay_nueva(version: String, enlace: String)

const REPO := "elchileno77/la-vitrina"
const CONSULTA := "https://api.github.com/repos/" + REPO + "/releases/latest"
const DESCARGAS := "https://github.com/" + REPO + "/releases/download/"


func consultar() -> void:
	if DisplayServer.get_name() == "headless":
		return
	timeout = 10.0
	body_size_limit = 512 * 1024
	request_completed.connect(_respuesta)
	request(CONSULTA, ["User-Agent: la-vitrina", "Accept: application/vnd.github+json"])


func _respuesta(resultado: int, codigo: int, _cabeceras: PackedStringArray, cuerpo: PackedByteArray) -> void:
	if resultado != RESULT_SUCCESS or codigo != 200:
		return
	var json := JSON.new()
	if json.parse(cuerpo.get_string_from_utf8()) != OK:
		return
	var n := revisar(json.data, ProjectSettings.get_setting("application/config/version"), ".apk" if OS.has_feature("android") else ".zip")
	if not n.is_empty():
		hay_nueva.emit(n.version, n.enlace)


## Devuelve {version, enlace} si lo publicado es más nuevo y trae archivo para este equipo; si no, {}.
static func revisar(datos: Variant, actual: String, extension: String) -> Dictionary:
	if datos is not Dictionary or datos.get("tag_name") is not String or datos.get("assets") is not Array:
		return {}
	var version: String = datos.tag_name.trim_prefix("v")
	if not es_mayor(version, actual):
		return {}
	for a: Variant in datos.assets:
		if a is Dictionary and a.get("browser_download_url") is String:
			var enlace: String = a.browser_download_url
			# Solo se abre lo que está en el repositorio del juego.
			if enlace.begins_with(DESCARGAS) and enlace.ends_with(extension):
				return {version = version, enlace = enlace}
	return {}


static func es_mayor(a: String, b: String) -> bool:
	if RegEx.create_from_string("^\\d+\\.\\d+\\.\\d+$").search(a) == null:
		return false
	var x := a.split(".")
	var y := b.split(".")
	for i in 3:
		if x[i].to_int() != y[i].to_int():
			return x[i].to_int() > y[i].to_int()
	return false
