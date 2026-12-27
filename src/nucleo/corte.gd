extends RefCounted
## Sigue el dedo por el contorno de un molde y mide la precisión. Trabaja en píxeles del lienzo.

const PASO := 6.0        ## Separación entre puntos del camino.
const ALCANCE := 78.0    ## Distancia máxima a la que la tijera sigue al dedo.
const VENTANA := 17      ## Puntos hacia adelante que se miran: impide saltarse una vuelta.
const ERROR_MAXIMO := 26.0

var camino := PackedVector2Array()
var huella := PackedVector2Array()  ## Por donde pasó de verdad la tijera.
var avance := 0
var _error := 0.0
var _muestras := 0


func _init(contorno: PackedVector2Array) -> void:
	var n := contorno.size()
	for i in n:
		var a := contorno[i]
		var b := contorno[(i + 1) % n]
		var k := maxi(1, roundi(a.distance_to(b) / PASO))
		for j in k:
			camino.append(a.lerp(b, float(j) / k))
	camino.append(contorno[0])
	huella.append(camino[0])


func punta() -> Vector2:
	return camino[avance]


func listo() -> bool:
	return avance >= camino.size() - 1


## Mueve el dedo. Devuelve cuántos puntos avanzó la tijera.
func mover(desde: Vector2, hasta: Vector2) -> int:
	var antes := avance
	var pasos := clampi(ceili(desde.distance_to(hasta) / PASO), 1, 200)
	for k in range(1, pasos + 1):
		if listo():
			break
		var dedo := desde.lerp(hasta, float(k) / pasos)
		var mejor := avance
		var d := camino[avance].distance_to(dedo)
		if d > ALCANCE:
			continue
		for i in range(avance + 1, mini(avance + VENTANA, camino.size())):
			var e := camino[i].distance_to(dedo)
			if e < d:
				d = e
				mejor = i
		if mejor > avance:
			_error += d * (mejor - avance)
			_muestras += mejor - avance
			avance = mejor
			huella.append(camino[avance] + (dedo - camino[avance]).limit_length(ERROR_MAXIMO))
	return avance - antes


func precision() -> int:
	if _muestras == 0:
		return 0
	# Los primeros 3 px son temblor normal del dedo.
	return clampi(roundi(100.0 * (1.0 - maxf(0.0, _error / _muestras - 3.0) / ERROR_MAXIMO)), 0, 100)
