extends SceneTree
## Uso: godot --headless --path . -s tests/test_nucleo.gd

const Reglas = preload("res://src/nucleo/reglas.gd")
const Partida = preload("res://src/nucleo/partida.gd")
const Corte = preload("res://src/nucleo/corte.gd")
const Moldes = preload("res://src/nucleo/moldes.gd")
const Aspecto = preload("res://src/nucleo/aspecto.gd")
const Progreso = preload("res://src/nucleo/progreso.gd")
var fallas := 0


func ok(cond: bool, que: String) -> void:
	if not cond:
		fallas += 1
		printerr("FALLA: ", que)


func _initialize() -> void:
	_novedades()
	load("res://src/biblioteca.gd").leer()
	var niveles: Array = JSON.parse_string(FileAccess.get_file_as_string("res://niveles.json"))
	ok(niveles.size() == 30, "30 niveles")
	for n in niveles.size():
		var nivel: Dictionary = niveles[n]
		var p := Partida.new(nivel)
		for s: Array in nivel.solucion:
			if s[0] == "":
				ok(p.con_vestido(), "nivel %d: solo falta lo de abajo si hay vestido" % (n + 1))
				continue
			ok(p.coser(s[0], s[1], 60), "nivel %d: se puede coser %s" % [n + 1, s])
		ok(p.estrellas() == 3, "nivel %d: la solución da tres estrellas" % (n + 1))
		ok(p.metros.values().all(func(m: int) -> bool: return m >= 0), "nivel %d: metros no negativos" % (n + 1))
		ok(nivel.facilidad < 0.6, "nivel %d: no se gana solo" % (n + 1))
	_partida(niveles[0])
	_vestidos()
	_corte()
	_aspecto()
	_progreso()
	print("Núcleo: ", "OK" if fallas == 0 else "%d fallas" % fallas)
	quit(mini(fallas, 1))


func _partida(nivel: Dictionary) -> void:
	var p := Partida.new(nivel)
	var antes := p.metros.duplicate()
	var s: Array = nivel.solucion[0]
	ok(p.descoser() == -1, "descoser sin piezas no hace nada")
	p.coser(s[0], s[1], 90)
	ok(not p.coser(s[0], s[1], 90), "no se cose dos veces la misma parte")
	p.descoser()
	ok(p.metros == antes and p.piezas[0].is_empty(), "descoser devuelve la tela")
	var bien := Reglas.puntos("abrigo", "lana", true, 90)
	ok(bien == [1, 0, 0, 8], "tela doble en la parte destacada y bono de corte")
	ok(Reglas.puntos("abrigo", "lana", false, 20) == [1, 0, 0, 4], "un corte malo resta")


func _vestidos() -> void:
	var nivel := {telas = {seda = 9}, prendas = [["vestido", "top"], ["short"], ["boina"]], destacada = 1, jurados = [[0, 1], [1, 1], [2, 1]]}
	var p := Partida.new(nivel)
	ok(p.coser("vestido", "seda", 60) and not p.coser("short", "seda", 60), "con vestido no va nada abajo")
	ok(not p.completa() and p.coser("boina", "seda", 60) and p.completa(), "vestido y accesorio completan el atuendo")
	ok(p.puntos_de(0)[0] == 6 and p.puntos_de(1) == [0, 0, 0, 0], "el vestido cuenta doble si se destaca lo de abajo")
	p.descoser()
	p.descoser()
	ok(p.metros.seda == 9 and p.libre(1), "descoser el vestido libera las dos partes")
	ok(p.coser("short", "seda", 60) and not p.coser("vestido", "seda", 60) and p.coser("top", "seda", 60), "con algo abajo no va vestido")


func _corte() -> void:
	for prenda: String in Reglas.PRENDAS:
		var c := Moldes.contorno(prenda, Rect2(60, 200, 600, 700))
		ok(Geometry2D.triangulate_polygon(c).size() > 0, "el molde de %s no se cruza" % prenda)
		ok(_seguir(c, 0.0).precision() == 100, "%s: seguir la línea da 100" % prenda)
		var temblor := _seguir(c, 14.0)
		ok(temblor.listo(), "%s: con temblor también se termina" % prenda)
		ok(temblor.precision() < 95, "%s: el temblor se nota" % prenda)
	var c := Moldes.contorno("polera", Rect2(60, 200, 600, 700))
	var corte := Corte.new(c)
	corte.mover(Vector2(360, 1100), Vector2(360, 1100))
	ok(corte.avance == 0, "tocar lejos no corta")
	corte.mover(corte.camino[0], corte.camino[corte.camino.size() / 2])
	ok(not corte.listo(), "cruzar por el medio no termina el corte")


func _seguir(c: PackedVector2Array, ruido: float) -> Corte:
	var corte := Corte.new(c)
	var antes := corte.camino[0]
	for i in range(1, corte.camino.size()):
		var q := corte.camino[i] + Vector2(sin(i * 0.31), cos(i * 0.23)) * ruido * (1.0 if i < corte.camino.size() - 6 else 0.0)
		corte.mover(antes, q)
		antes = q
	return corte


func _aspecto() -> void:
	for m in 3:
		ok(Aspecto.sanar(Aspecto.INICIALES[m], m) == Aspecto.INICIALES[m], "el aspecto inicial %d es válido" % m)
		ok(Aspecto.sanar({cara = 999, piel = "x", pelo = "nada", ojos = 2.0}, m).ojos == 2, "corrige un aspecto dañado")
		ok(Aspecto.sanar({cara = 999, pelo = "nada"}, m) == Aspecto.INICIALES[m], "lo inválido vuelve al inicial")
	var h := Aspecto.sanar({genero = 1, cara = 1, pelo = "corto2"}, 1)
	ok(h.genero == 0 and Aspecto.pelos[0].has(h.pelo), "un modelo hombre guardado pasa a mujer")
	var C := Aspecto.Caras
	ok(C.RECETAS.size() == Aspecto.OPCIONES.cara and C.PIEL.size() == C.RECETAS.size(), "hay una receta por cara")
	for rasgo: String in Aspecto.FORMAS:
		ok(Aspecto.FORMAS[rasgo].size() == Aspecto.OPCIONES[rasgo], "%s: una forma por opción" % rasgo)
		for q: Array in Aspecto.FORMAS[rasgo]:
			ok(q[1].keys().all(func(k: String) -> bool: return k in C.RASGOS), "%s %s usa rasgos que existen" % [rasgo, q[0]])
	ok(C.RECETAS.all(func(q: Array) -> bool: return q.size() == C.RASGOS.size()), "cada receta trae todos los rasgos")
	for n: String in ["labios", "sombra", "rubor", "unas", "color_pelo", "color_mechas", "piel", "ojos"]:
		ok(Aspecto.paleta(n).size() == Aspecto.OPCIONES[n], "hay un color por opción de %s" % n)
	for i in 50:
		var a := Aspecto.al_azar(0)
		ok(Aspecto.sanar(a, 0) == a, "al azar siempre es válido")


func _progreso() -> void:
	Progreso.ruta = "user://prueba_progreso.json"
	for basura: String in ["{", "[]", "{\"estrellas\":[\"x\",9],\"vitrina\":[1,[0,[]]]}"]:
		var f := FileAccess.open(Progreso.ruta, FileAccess.WRITE)
		f.store_string(basura)
		f.close()
		Progreso.cargar()
		ok(Progreso.vitrina.is_empty(), "un guardado dañado no rompe el juego")
	Progreso.estrellas = []
	Progreso.ganar(0, 2, [0.0, [["polera", "seda"], ["short", "seda"], ["boina", "seda"]]])
	Progreso.ganar(0, 3, [0.0, [["polera", "seda"], ["short", "seda"], ["boina", "seda"]]])
	Progreso.modelos[1].cara = 3
	Progreso.guardar()
	Progreso.cargar()
	ok(Progreso.modelos[1].cara == 3, "guarda el aspecto")
	ok(Progreso.estrellas == [3] and Progreso.vitrina.size() == 2, "guarda y recupera")
	DirAccess.remove_absolute(Progreso.ruta)


func _novedades() -> void:
	var N := load("res://src/novedades.gd")
	ok(N.es_mayor("0.10.0", "0.9.9") and not N.es_mayor("0.2.0", "0.2.0") and not N.es_mayor("0.1.9", "0.2.0") and not N.es_mayor("beta", "0.2.0"), "compara versiones")
	var bueno: String = N.DESCARGAS + "v9.0.0/la-vitrina.apk"
	ok(N.revisar({tag_name = "v9.0.0", assets = [{browser_download_url = bueno}]}, "0.2.0", ".apk").get("enlace") == bueno, "avisa la versión nueva")
	ok(N.revisar({tag_name = "v9.0.0", assets = [{browser_download_url = "https://otro.sitio/x.apk"}]}, "0.2.0", ".apk").is_empty(), "no abre enlaces ajenos")
	for malo: Variant in [null, [], {}, {tag_name = 3, assets = []}, {tag_name = "v9.0.0", assets = "x"}, {tag_name = "v9.0.0", assets = []}]:
		ok(N.revisar(malo, "0.2.0", ".apk").is_empty(), "respuesta rara no rompe nada")
