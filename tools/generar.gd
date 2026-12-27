extends SceneTree
## Genera niveles.json con semilla fija. Cada nivel tiene solución de tres estrellas sin bonos de corte.
## Uso: godot --headless --path . -s tools/generar.gd

const Reglas = preload("res://src/nucleo/reglas.gd")
const ENCARGOS := [
	# Título, texto y rasgo que más pide el encargo.
	["Asado del domingo", "Va a repetir plato. Que respire.", 1], ["Primera cita", "Quiere impresionar sin que se note.", 0],
	["Paseo a la nieve", "Nunca ha visto la nieve. Le han dicho que es fría.", 3], ["Cumpleaños de la tía", "La tía se fija en todo.", 0],
	["Noche de karaoke", "Canta mal, pero con una confianza enorme.", 2], ["Entrevista de trabajo", "Dijo que hablaba francés.", 0],
	["Matrimonio en la playa", "Hay arena, viento y un ex.", 1], ["Feria de las pulgas", "Va por una lámpara. Volverá con tres.", 1],
	["Gala del barrio", "Alfombra roja prestada por el vecino.", 0], ["Camping con lluvia", "El pronóstico decía sol.", 3],
	["Reencuentro de curso", "Que nadie note los veinte años.", 0], ["Concierto de rock", "Primera fila, tapones incluidos.", 2],
	["Estreno de teatro", "Actúa de árbol, pero protagonista.", 2], ["Viaje en tren nocturno", "Doce horas y un asiento duro.", 1],
	["Desfile de invierno", "La pasarela no tiene calefacción.", 3], ["Fiesta de disfraces", "Va de sí mismo, pero mejor.", 2],
	["Cena con los suegros", "Ya rompió un florero la última vez.", 0], ["Festival en el desierto", "Calor de día, hielo de noche.", 3],
	["Premio a la trayectoria", "Tiene listo el discurso. Dura una hora.", 0], ["La gran vitrina", "Toda la ciudad mira. Sin presión.", 2],
	# Desde aquí entran vestidos, top, blazer y minifalda.
	["Cóctel en la terraza", "Hay canapés y mucho viento.", 0], ["Tarde de playa", "Lleva libro, pero no lo va a abrir.", 1],
	["Lunes de oficina", "Ascendió. Todavía nadie se entera.", 0], ["Pista de baile", "No piensa sentarse en toda la noche.", 2],
	["Noche de ópera", "Se va a dormir en el segundo acto, pero elegante.", 0], ["Picnic en el parque", "La torta es casera. Las hormigas también.", 1],
	["Foto para la revista", "Página catorce, a todo color.", 2], ["Paseo por el centro", "Tres vitrinas y ningún peso.", 1],
	["Cena de gala", "Hay cinco tenedores. Usará dos.", 0], ["Alfombra roja", "Esta vez la alfombra es de verdad.", 2],
]
const VIEJOS := 20
var _az := RandomNumberGenerator.new()


func _initialize() -> void:
	_az.seed = 20261227
	# Los encargos ya publicados no cambian: la gente tiene su avance en ellos.
	var niveles: Array = JSON.parse_string(FileAccess.get_file_as_string("res://niveles.json")).slice(0, VIEJOS)
	for n in range(niveles.size(), ENCARGOS.size()):
		# Proporción de atuendos que logran tres estrellas: baja con el nivel, con un respiro cada cinco.
		var meta := lerpf(0.30, 0.012, pow(minf(n, 14) / 19.0, 0.6)) * (1.8 if n % 5 == 0 and n > 0 else 1.0)
		var mejor := {}
		var dif := INF
		for intento in 900:
			var c := _candidato(n)
			# El pedido más alto tiene que ser el que cuenta el encargo.
			var alto := 0
			for j: Array in c.jurados:
				alto = maxi(alto, j[1])
			if [ENCARGOS[n][2], alto] not in c.jurados or alto < 3:
				continue
			var a := Reglas.analizar(c)
			if a.tres < 2:
				continue
			var d := absf(log(float(a.tres) / a.total / meta))
			if d < dif:
				dif = d
				c.solucion = a.mejor
				c.facilidad = snappedf(float(a.tres) / a.total, 0.0001)
				c.pasa = snappedf(float(a.dos) / a.total, 0.0001)
				mejor = c
			if dif < 0.12:
				break
		if mejor.is_empty():
			printerr("Sin nivel para ", ENCARGOS[n][0])
			quit(1)
			return
		niveles.append(mejor)
		print("%2d %-26s tres %.2f%%  pasa %.1f%%  %s" % [n + 1, mejor.titulo, mejor.facilidad * 100, mejor.pasa * 100, mejor.jurados])
	var f := FileAccess.open("res://niveles.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(niveles, " "))
	quit()


func _mezcla(lista: Array, k: int) -> Array:
	var l := lista.duplicate()
	for i in range(l.size() - 1, 0, -1):
		var j := _az.randi_range(0, i)
		var t: Variant = l[i]
		l[i] = l[j]
		l[j] = t
	return l.slice(0, k)


func _candidato(n: int) -> Dictionary:
	var opciones := 2 if n < 2 else (3 if n < 8 else 4)
	var prendas: Array = []
	for parte in 3:
		prendas.append(_mezcla(Reglas.de_parte(parte), opciones))
	# Siempre un vestido entre las opciones.
	if not prendas[0].any(Reglas.es_entero):
		prendas[0][0] = ["vestido", "gala"][n % 2]
	var telas := {}
	for t: String in _mezcla(Reglas.TELAS.keys().slice(1), 2 if n < 4 else 3):
		telas[t] = _az.randi_range(2, 4)
	var nivel := {titulo = ENCARGOS[n][0], texto = ENCARGOS[n][1], modelo = n % 3, prendas = prendas, telas = telas, destacada = _az.randi_range(0, 2), jurados = []}
	# Los pedidos salen de un atuendo real, así que siempre existe al menos uno que los cumple.
	var libres := telas.duplicate()
	var total: Array[int] = [0, 0, 0, 0]
	var usa := [0, 1, 2].map(func(i: int) -> String: return prendas[i][_az.randi_range(0, opciones - 1)])
	for parte: int in _mezcla([0, 2] if Reglas.es_entero(usa[0]) else [0, 1, 2], 3):
		var p: String = usa[parte]
		var tela := "retazo"
		for t: String in _mezcla(libres.keys(), 3):
			if libres[t] >= Reglas.PRENDAS[p].metros:
				tela = t
				libres[t] -= Reglas.PRENDAS[p].metros
				break
		total = Reglas.sumar(total, Reglas.puntos(p, tela, Reglas.destaca(p, nivel.destacada)))
	for r: int in _mezcla([0, 1, 2, 3], 3):
		nivel.jurados.append([r, maxi(1, total[r] - (1 if n < 4 else 0))])
	return nivel
