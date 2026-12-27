extends Node
## Voces limitadas y música en bucle.

const EFECTOS := {
	"tijera": preload("res://assets/audio/tijera.wav"), "boton": preload("res://assets/audio/boton.wav"),
	"coser": preload("res://assets/audio/coser.wav"), "bien": preload("res://assets/audio/bien.wav"),
	"mal": preload("res://assets/audio/mal.wav"), "tela": preload("res://assets/audio/tela.wav"),
	"jurado": preload("res://assets/audio/jurado.wav"), "ganar": preload("res://assets/audio/ganar.wav"),
	"aplauso": preload("res://assets/audio/aplauso.wav"),
}
const PISTAS := {"taller": preload("res://assets/audio/taller.ogg"), "pasarela": preload("res://assets/audio/pasarela.ogg")}
var activo := true
var _pista := ""
## Sin pantalla nadie escucha, y las voces abiertas quedarían sin liberar al salir.
var _mudo := DisplayServer.get_name() == "headless"
var _musica := AudioStreamPlayer.new()
var _voces: Array[AudioStreamPlayer] = []
var _turno := 0


func _init() -> void:
	_musica.volume_db = -11.0
	add_child(_musica)
	for i in 6:
		_voces.append(AudioStreamPlayer.new())
		add_child(_voces[i])
	for p: AudioStreamOggVorbis in PISTAS.values():
		p.loop = true


func tocar(nombre: String, tono := 1.0) -> void:
	if _mudo or not activo:
		return
	var voz := _voces[_turno]
	_turno = (_turno + 1) % _voces.size()
	voz.stream = EFECTOS[nombre]
	voz.pitch_scale = tono
	voz.play()


func musica(nombre: String) -> void:
	_pista = nombre
	if _mudo or not activo:
		_musica.stop()
	elif _musica.stream != PISTAS[nombre] or not _musica.playing:
		_musica.stream = PISTAS[nombre]
		_musica.play()


func activar(si: bool) -> void:
	activo = si
	if not _pista.is_empty():
		musica(_pista)


## Al cerrar, suelta lo que esté sonando.
func _exit_tree() -> void:
	for n in get_children():
		if n is AudioStreamPlayer:
			n.stop()
			n.stream = null
