extends Node3D
## Modelo humano hecho en Blender (tools/blender/). Se viste mostrando mallas y se anima por código.
## Mira a +Z y pisa en Y = 0.

const Aspecto = preload("res://src/nucleo/aspecto.gd")
const Caras = preload("res://src/nucleo/caras.gd")
const Biblioteca = preload("res://src/biblioteca.gd")
const Reglas = preload("res://src/nucleo/reglas.gd")
const MODELOS := ["res://assets/modelos/mujer.glb"]
const DIR := "res://assets/personas/"
enum Pose { QUIETO, CAMINAR, POSAR, CELEBRAR, PENA, JARRA, PERFIL, HOMBRO }
## Lo que se suma a todos los rostros: nariz chica y respingada, mejillas menos llenas, mandíbula fina y labio inferior delgado.
const AFINA := {ojos_grandes = 0.75, pomulos = -0.35, mejillas = -0.10, mandibula = -0.20, menton_fino = 0.40, boca_ancha = -0.10, labio_bajo = -0.35, nariz_corta = 0.40, nariz_fina = 0.10, nariz_griega = -0.10}
## Color parejo de la cara en cada piel, entre el de la foto y el del cuello para que calcen.
const TONO_CARA: Array[Vector3] = [Vector3(0.867, 0.712, 0.606), Vector3(0.841, 0.637, 0.516), Vector3(0.870, 0.716, 0.599), Vector3(0.390, 0.248, 0.190), Vector3(0.725, 0.487, 0.342), Vector3(0.831, 0.666, 0.550)]
## Proporción de pasarela: unas 7,6 cabezas de alto. Pelo, aros y gorros siguen a la cabeza.
const CABEZA := 1.10
const HOMBROS := 0.88
const SIN_MANGAS := ["corse", "sirena", "alfombra", "baile", "coctel"]
const TAPA_BRAZOS := ["blusa", "chaqueta", "abrigo", "blazer", "tapado"]
const TAPA_PIERNAS := ["pantalon", "campana"]
## Faldas y vestidos: largo del paso y si un tajo deja ver la pierna.
const FALDONES := {
	"falda": {paso = 0.62}, "gala": {paso = 0.55}, "vestido": {paso = 0.80}, "minifalda": {paso = 0.92}, "coctel": {paso = 0.70}, "tubo": {paso = 0.66},
	"sirena": {paso = 0.52}, "alfombra": {paso = 0.72, tajo = 0.74}, "baile": {paso = 0.66},
}
## Qué dibujo de costuras usa cada prenda (algunas comparten molde).
const COSTURAS := {"blusa": "camisa", "abrigo": "sueter", "campana": "pantalon"}
const BRAZO_CAIDO := Vector3(0.13, -1.0, 0.03)

static var _hechos := {}  ## Materiales compartidos entre personas.
static var _rostros := {}  ## Mallas con la cara ya armada.
static var _claves := {}  ## Rasgos de cada malla, leídos una vez.
var pose := Pose.QUIETO
var puesto: Array = ["", "", ""]
var aspecto := {}
var _esq: Skeleton3D
var _raiz: Node3D
var _mallas := {}
var _hueso := {}
## Metros que avanza con dos pasos. El paso sale de la distancia y no del reloj: así el pie no resbala.
const ZANCADA := 5.5 / 4.0
const APOYO := 0.62          ## Parte del ciclo en que el pie está en el suelo.
const CONTACTO := 0.325      ## Qué tan adelante cae el talón.
const ATRAS := -0.05         ## Del tobillo al punto en que pivota el talón.
## Inclinación del pie en el ciclo (grados, + es punta abajo): cae el talón, apoya plano, despega y cuelga.
const PIE := [[-0.10, -10.0], [-0.03, -16.0], [0.0, -16.0], [0.07, -3.0], [0.12, 0.0], [0.33, 0.0], [0.48, 17.0], [0.56, 35.0], [0.62, 50.0], [0.70, 46.0], [0.80, 14.0], [0.90, -10.0], [0.97, -16.0], [1.0, -16.0], [1.07, -3.0]]

var avance := -1.0  ## Metros recorridos en la pasarela; -1 camina en el lugar.
var _giros := {}  ## Gesto actual por hueso, en ejes del cuerpo (cuaternión).
var _antes := {}  ## Gesto que tenía al cambiar de pose, para pasar de uno a otro sin salto.
var _pose_antes := -1
var _mezcla := 1.0
var _rest := {}   ## Pose original de cada hueso, y sus giros ya listos para animar.
var _rep := {}
var _base := {}
var _ruedo := {}  ## Dónde quedó cada pierna al dejar de caminar.
var _codo := {}  ## Cuánto trae doblado el codo cada cuerpo.
var _lugar := Vector3.ZERO
var _lugar_antes := Vector3.ZERO
var _caido := {}  ## Giro que baja cada brazo desde la pose en que se hizo la ropa.
var _dedos := {}  ## Dedos relajados y juntos, calculados una vez por cuerpo.
var _dedos_puestos := false
var _taco := 0.0  ## Cuánto levantan los zapatos.
var _t := 0.0
var _salto := 0.0
var _tela_puesta: Array = ["", "", ""]
var _piel := ShaderMaterial.new()
var _pelo := ShaderMaterial.new()
var _sueltos := ShaderMaterial.new()  ## Pelos sueltos sobre el peinado.
var _rulos: Array[ShaderMaterial] = []  ## Afro: capas de rulos, de adentro hacia afuera.
# Cada persona tiene sus materiales. Antes se usaban valores por instancia, y en algunos equipos podía faltar piel.
var _piel_pierna := ShaderMaterial.new()
var _piel_brazo := ShaderMaterial.new()
var _lente: ShaderMaterial
var _ojos := ShaderMaterial.new()
var _pestana := ShaderMaterial.new()
var _azar := RandomNumberGenerator.new()
var _parpado := 2.0   ## Segundos hasta el próximo parpadeo; negativo mientras dura.
var _fijo := 0.0      ## Segundos hasta mover la mirada.
var _mira := Vector2.ZERO
var _mira_va := Vector2.ZERO
var _forro := ShaderMaterial.new()
var _telas := {}


func _init(como: Dictionary, desfase := 0.0) -> void:
	_t = desfase
	_ojos.shader = preload("res://src/sombras/ojos.gdshader")
	_pestana.shader = preload("res://src/sombras/pestana.gdshader")
	_azar.seed = int(desfase * 1000.0) + 7
	_piel.shader = preload("res://src/sombras/piel.gdshader")
	_pelo.shader = preload("res://src/sombras/pelo.gdshader")
	_sueltos.shader = _pelo.shader
	_sueltos.set_shader_parameter("suelto", true)
	_pelo.next_pass = _sueltos
	_piel_pierna.shader = _piel.shader
	_piel_brazo.shader = _piel.shader
	_forro.shader = preload("res://src/sombras/malla.gdshader")
	arreglar(como)


## Aplica un aspecto completo. El cuerpo se carga una sola vez.
func arreglar(como: Dictionary) -> void:
	var otro: bool = aspecto.is_empty() or aspecto.genero != como.genero
	aspecto = como.duplicate()
	if otro:
		_cargar()
	var g: String = Aspecto.GENEROS[aspecto.genero]
	_piel.set_shader_parameter("piel", load(DIR + "piel_%s_%d.jpg" % [g, aspecto.piel]))
	_piel.set_shader_parameter("poros", preload("res://assets/personas/poros.png"))
	var propio: bool = aspecto.piel == 3 and Caras.TONO.has(aspecto.cara)
	_piel.set_shader_parameter("claridad", [0.92, 0.98, 0.98, 1.12 if propio else 1.05, 0.90, 0.96][aspecto.piel])
	var tono: Color = Caras.TONO[aspecto.cara] if propio else Color.WHITE
	_piel.set_shader_parameter("tono", Vector3(tono.r, tono.g, tono.b))
	_piel.set_shader_parameter("rostro", preload("res://assets/personas/rostro.png"))
	_piel.set_shader_parameter("afeites", preload("res://assets/personas/afeites.png"))
	_piel.set_shader_parameter("cejas", preload("res://assets/personas/cejas.png"))
	_piel.set_shader_parameter("ceja", Vector4(float(aspecto.cejas == 0), float(aspecto.cejas == 1), float(aspecto.cejas == 2), float(aspecto.cejas == 3)) * 0.92)
	_piel.set_shader_parameter("tinta_ceja", Aspecto.color("color_pelo", aspecto.color_pelo).darkened(0.45))
	_piel.set_shader_parameter("base_cara", TONO_CARA[aspecto.piel])
	_piel.set_shader_parameter("pecas", 0.75 if aspecto.piel == 5 else 0.12)
	_piel.set_shader_parameter("maquillaje", load(DIR + "maquillaje_%s.png" % g))
	_piel.set_shader_parameter("detalle", load(DIR + "detalle_%s.png" % g))
	_piel.set_shader_parameter("labios", Aspecto.color("labios", aspecto.labios))
	_piel.set_shader_parameter("acabado", 0.5 * aspecto.acabado)
	_piel.set_shader_parameter("sombra", Aspecto.color("sombra", aspecto.sombra))
	_piel.set_shader_parameter("rubor", Aspecto.color("rubor", aspecto.rubor))
	var esmalte: Color = Aspecto.color("unas", aspecto.unas)
	var piel_dedo: Vector3 = TONO_CARA[aspecto.piel]
	_esmalte.albedo_color = esmalte if esmalte.a > 0.0 else Color(piel_dedo.x, piel_dedo.y, piel_dedo.z).lerp(Color("#f3c4bb"), 0.45)
	_piel.set_shader_parameter("delineado", 0.9 * aspecto.delineado)
	var tinte: Color = Aspecto.color("color_pelo", aspecto.color_pelo)
	_piel.set_shader_parameter("cabello", Color(tinte.darkened(0.25), 0.0 if aspecto.pelo in ["pixie", "chasquilla", "asimetrico"] else 0.75))  # Con flequillo la frente no lleva pelitos.
	for k: String in ["piel", "poros", "claridad", "tono", "base_cara", "maquillaje", "detalle"]:
		_piel_pierna.set_shader_parameter(k, _piel.get_shader_parameter(k))
		_piel_brazo.set_shader_parameter(k, _piel.get_shader_parameter(k))
	if aspecto.pelo == "afro" and _rulos.is_empty():
		for i in 5:
			var capa := ShaderMaterial.new()
			capa.shader = _pelo.shader
			if i > 0:
				_rulos[i - 1].next_pass = capa
			_rulos.append(capa)
	_peinar("color", tinte)
	_peinar("capas", aspecto.pelo == "capas")
	_peinar("color2", Aspecto.color("color_mechas", aspecto.color_mechas))
	_peinar("mechas", aspecto.mechas)
	for i in _rulos.size():
		_rulos[i].set_shader_parameter("rizo", 0.02 + 0.98 * i / 4.0)
	_poner_paquete("pelo_", aspecto.pelo)
	_poner_paquete("extra_", aspecto.lentes if aspecto.lentes is String else "")
	if _mallas.has("pelo_" + aspecto.pelo):
		_peinar("largo", _mallas.cabeza.mesh.get_aabb().end.y - _mallas["pelo_" + aspecto.pelo].mesh.get_aabb().position.y)
		_peinar("hebras", Biblioteca.textura(aspecto.pelo))
	for n: String in _mallas:
		var m: MeshInstance3D = _mallas[n]
		if n.begins_with("ceja"):
			m.set_surface_override_material(0, _vello(DIR + "%s_%s.png" % [n, g], tinte.darkened(0.45)))
		if n == "pestana%d" % aspecto.pestanas:
			_pestana.set_shader_parameter("vello", load(DIR + n + ".png"))
		if n in ["cabeza", "ojos", "pestana%d" % aspecto.pestanas, "ceja%d" % aspecto.cejas]:
			var peinado: MeshInstance3D = _mallas.get("pelo_" + aspecto.pelo)
			m.mesh = _rostro(n, aspecto, peinado.mesh if peinado else null)
	_ojos.set_shader_parameter("ojos", load(DIR + "ojos_%d.png" % aspecto.ojos))
	(_mallas.ojos as MeshInstance3D).set_surface_override_material(0, _ojos)
	_mostrar()


## Arma la malla de un rostro: la cara base más los rasgos de su receta. Queda como malla común, sin formas que mezclar al dibujar.
static func _rostro(n: String, a_: Dictionary, pelo: Mesh = null) -> ArrayMesh:
	var cara: int = a_.cara
	var volumen: int = a_.volumen
	var clave := "%s/%d/%d" % [n, cara, volumen if n == "cabeza" else 0]
	for rasgo: String in Aspecto.FORMAS:
		clave += "/%d" % a_[rasgo]
	if n == "cabeza":
		clave += "/" + String(a_.pelo)
	if _rostros.has(clave):
		return _rostros[clave]
	if _rostros.size() > 80:
		_rostros.clear()
	var base: ArrayMesh = _claves[n].malla
	var a: Array = base.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var pesos := {}
	for i in Caras.RASGOS.size():
		pesos["cara%d" % (i + 1)] = Caras.RECETAS[cara][i]
	for rasgo: String in Aspecto.FORMAS:
		var forma: Dictionary = Aspecto.FORMAS[rasgo][a_[rasgo]][1]
		for k: String in forma:
			pesos["cara%d" % (Caras.RASGOS.find(k) + 1)] = forma[k]
	for k: String in AFINA:
		var c := "cara%d" % (Caras.RASGOS.find(k) + 1)
		pesos[c] = clampf(pesos[c] + AFINA[k], -1.6, 1.8)
	var propio := _caracter(cara)
	for k: String in propio.rasgos:
		pesos["cara%d" % (Caras.RASGOS.find(k) + 1)] += propio.rasgos[k]
	pesos["labios"] = 0.15 * volumen
	pesos["sonrisa"] = propio.sonrisa
	for f: Array in _claves[n].formas:
		var w: float = pesos.get(f[0], 0.0)
		if absf(w) < 0.01:
			continue
		var dv: PackedVector3Array = f[1]
		var dn: PackedVector3Array = f[2]
		for i: int in f[3]:
			v[i] += dv[i] * w
			nor[i] += dn[i] * w
	for i in nor.size():
		nor[i] = nor[i].normalized()
	if n == "cabeza":
		_perfilar(v, nor, propio.ovalo)
		_respingar(v, nor, propio)
		_tallar(v, propio)
		var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var cerca := _raiz_de(a_.pelo, pelo, a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX])
		for i in cerca.size():
			col[i].g = cerca[i]
		a[Mesh.ARRAY_COLOR] = col
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nor
	var formato := 0
	for f: Array in _claves[n].formas:
		if f[0] == "parpado":
			var baja := PackedFloat32Array()
			baja.resize(v.size() * 4)
			for i: int in f[3]:
				baja[i * 4] = f[1][i].x
				baja[i * 4 + 1] = f[1][i].y
				baja[i * 4 + 2] = f[1][i].z
			a[Mesh.ARRAY_CUSTOM0] = baja
			formato = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, formato)
	m.surface_set_material(0, base.surface_get_material(0))
	_rostros[clave] = m
	return m


## Óvalo de la cara: cuánto entra cada costado según la altura (metros bajo la coronilla).
## El molde trae la mandíbula tan ancha como las sienes; una cara real se angosta desde el pómulo.
const OVALO := [[0.080, 0.0], [0.105, 0.09], [0.125, 0.125], [0.150, 0.125], [0.170, 0.110], [0.190, 0.085], [0.208, 0.07], [0.240, 0.0]]
const CORONILLA := 1.9373


static func _entra(y: float) -> float:
	var h := CORONILLA - y
	for i in OVALO.size() - 1:
		if h >= OVALO[i][0] and h < OVALO[i + 1][0]:
			return lerpf(OVALO[i][1], OVALO[i + 1][1], smoothstep(OVALO[i][0], OVALO[i + 1][0], h))
	return 0.0


static func _perfilar(v: PackedVector3Array, nor: PackedVector3Array, cuanto := 1.0) -> void:
	for i in v.size():
		var k := _entra(v[i].y) * cuanto
		var ancho := absf(v[i].x)
		if k == 0.0 or ancho < 0.020 or ancho > 0.115 or v[i].z < -0.02:
			continue
		var d := (minf(ancho, 0.075) - 0.020) * smoothstep(-0.02, 0.03, v[i].z)
		var pend := (_entra(v[i].y + 0.002) - _entra(v[i].y - 0.002)) / 0.004 * d
		nor[i] = Vector3(nor[i].x / (1.0 - k * 0.8), nor[i].y + absf(nor[i].x) * pend, nor[i].z).normalized()
		v[i].x -= signf(v[i].x) * k * d


## Lo que hace distinta a cada una: siempre igual para el mismo número de cara.
static var _caracteres: Dictionary = {}


static func _caracter(cara: int) -> Dictionary:
	if _caracteres.has(cara):
		return _caracteres[cara]
	var az := RandomNumberGenerator.new()
	az.seed = 7919 * (cara + 3)
	var de := func(a: float, b: float) -> float: return az.randf_range(a, b)
	_caracteres[cara] = {
		rasgos = {ojos_grandes = de.call(-0.10, 0.65), ojos_rasgados = de.call(-0.60, 0.50), ojos_separados = de.call(-0.50, 0.50), ceja_alta = de.call(-0.60, 0.50), pomulos = de.call(-0.45, 0.55), mejillas = de.call(-0.50, 0.05)},
		nariz_sale = de.call(0.04, 0.20), nariz_ancho = de.call(-0.10, 0.08) + 0.10 * Caras.RECETAS[cara][0], nariz_sube = de.call(-0.0015, 0.0025),
		ovalo = de.call(0.45, 1.15), corta = de.call(0.02, 0.10), quijada = de.call(-0.07, 0.01), frente = de.call(-0.03, 0.04),
		parpado = de.call(0.02, 0.20), sonrisa = de.call(0.02, 0.32), menton = de.call(-0.0045, 0.0035),
		boca_ancho = de.call(-0.13, 0.02), labio = de.call(0.12, 0.34) - 0.10 * Caras.RECETAS[cara][0], boca_sube = de.call(0.0010, 0.0034),
	}
	return _caracteres[cara]


static func _punta(v: PackedVector3Array) -> Vector3:
	var punta := Vector3(0, 0, -9)
	for p: Vector3 in v:
		if absf(p.x) < 0.004 and p.y > 1.765 and p.y < 1.803 and p.z > punta.z:
			punta = p
	return punta


## Boca más fina y cerca de la nariz, mentón de largo propio y cuello esbelto.
static func _tallar(v: PackedVector3Array, propio: Dictionary) -> void:
	var punta := _punta(v)
	var boca := punta.y - 0.0355
	for i in v.size():
		var y := v[i].y
		var ancho := absf(v[i].x)
		if ancho < 0.115 and v[i].z > -0.02:
			var de_frente := smoothstep(-0.02, 0.04, v[i].z)
			# Largo de la mitad de abajo y ancho de mandíbula y frente: lo que más separa una cara de otra.
			v[i].x *= 1.0 - propio.quijada * de_frente * smoothstep(0.022, 0.050, ancho) * smoothstep(-0.075, -0.035, y - boca) * (1.0 - smoothstep(-0.010, 0.030, y - boca))
			v[i].x *= 1.0 + propio.frente * de_frente * smoothstep(0.022, 0.050, ancho) * smoothstep(0.075, 0.110, y - boca) * (1.0 - smoothstep(0.120, 0.150, y - boca))
			var sube: float = propio.corta * de_frente * minf(maxf(punta.y - 0.010 - y, 0.0), 0.070) * smoothstep(-0.130, -0.075, y - boca)
			v[i].y += sube
			y = v[i].y - sube
		if v[i].z > 0.06 and y > boca - 0.075 and y < boca + 0.030:
			var d := y - boca
			var m := (1.0 - smoothstep(0.026, 0.044, ancho)) * smoothstep(-0.030, -0.013, d) * (1.0 - smoothstep(0.009, 0.024, d))
			v[i].y += propio.boca_sube * m - d * propio.labio * m
			v[i].x *= 1.0 + propio.boca_ancho * m
			# Menton: se estira o acorta desde debajo del labio.
			v[i].y += propio.menton * (1.0 - smoothstep(-0.050, -0.016, d)) * smoothstep(-0.075, -0.055, d) * smoothstep(0.06, 0.10, v[i].z)
		var cuello := smoothstep(1.56, 1.62, y) * (1.0 - smoothstep(1.68, 1.73, y))
		if cuello > 0.0 and ancho < 0.09:
			v[i].x *= 1.0 - 0.10 * cuello


## Nariz más corta y con menos punta. Se guía por la punta de cada cara, así sirve para todas.
static func _respingar(v: PackedVector3Array, nor: PackedVector3Array, propio: Dictionary) -> void:
	var punta := _punta(v)
	for i in v.size():
		var d := v[i] - punta
		if absf(v[i].x) > 0.026 or d.y < -0.018 or d.y > 0.040 or d.z < -0.045:
			continue
		var m := (1.0 - smoothstep(0.013, 0.026, absf(v[i].x))) * smoothstep(-0.018, -0.008, d.y) * (1.0 - smoothstep(0.010, 0.040, d.y))
		var sale: float = propio.nariz_sale * m
		var angosta: float = -propio.nariz_ancho * m
		v[i].z -= maxf(d.z + 0.026, 0.0) * sale
		v[i].x *= 1.0 - angosta
		# El tabique colgaba en punta entre las aletas: sube, y la base queda redonda.
		var centro := 1.0 - smoothstep(0.002, 0.009, absf(v[i].x))
		v[i].y += propio.nariz_sube * m + 0.0006 * m * centro * (1.0 - smoothstep(-0.004, 0.006, d.y))
		nor[i] = Vector3(nor[i].x / (1.0 - angosta), nor[i].y, nor[i].z / (1.0 - sale)).normalized()


## Los aros siguen a la oreja, que entra con el óvalo.
static func _calzar_aros(m: MeshInstance3D) -> void:
	var clave := "aro/" + m.name
	if not _rostros_fijos.has(clave):
		var nueva := ArrayMesh.new()
		var corre := _entra(CORONILLA - 0.168) * 0.055
		for s in m.mesh.get_surface_count():
			var a: Array = m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			for i in v.size():
				v[i].x -= signf(v[i].x) * corre
			a[Mesh.ARRAY_VERTEX] = v
			nueva.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			nueva.surface_set_material(s, m.mesh.surface_get_material(s))
		_rostros_fijos[clave] = nueva
	m.mesh = _rostros_fijos[clave]


static var _rostros_fijos := {}
static var _raices := {}  ## Por peinado: qué tan cerca del pelo está cada punto de la cabeza.


## 1 donde la piel toca el pelo, 0 a poco más de un centímetro.
static func _raiz_de(id: String, pelo: Mesh, v: PackedVector3Array, tri: PackedInt32Array) -> PackedFloat32Array:
	if _raices.has(id):
		return _raices[id]
	var r := PackedFloat32Array()
	r.resize(v.size())
	if pelo:
		const C := 0.004
		var hay := {}
		for s in pelo.get_surface_count():
			for p: Vector3 in pelo.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				# Igual que en pelo.gdshader: la línea del pelo baja un poco.
				var baja := 0.006 if p.z > 0.09 and p.y < CORONILLA - 0.02 else 0.0
				hay[Vector3i(((p - Vector3(0, baja, 0)) / C).round())] = true
		var lejos: Array = []
		for x in range(-3, 4):
			for y in range(-3, 4):
				for z in range(-3, 4):
					var d := Vector3(x, y, z).length()
					if d <= 3.5:
						lejos.append([d, Vector3i(x, y, z)])
		lejos.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		var alto := -9.0
		for p: Vector3 in v:
			alto = maxf(alto, p.y)
		for i in v.size():
			if v[i].y < alto - 0.17 or v[i].z < 0.0:
				continue  # Solo la frente y las sienes.
			var c := Vector3i((v[i] / C).round())
			for e: Array in lejos:
				if hay.has(c + e[1]):
					r[i] = 1.0 - e[0] / 3.6
					break
	# Se promedia con los vecinos para que no queden manchas sueltas.
	for pasada in 3:
		var suma := r.duplicate()
		var veces := PackedFloat32Array()
		veces.resize(r.size())
		veces.fill(1.0)
		for t in range(0, tri.size(), 3):
			for k in 3:
				var de := tri[t + k]
				var otro := tri[t + (k + 1) % 3]
				suma[de] += r[otro]
				veces[de] += 1.0
		for i in r.size():
			r[i] = suma[i] / veces[i]
	_raices[id] = r
	return r


## Guarda cuánto mueve cada rasgo a cada vértice.
static func _leer_formas(n: String, malla: ArrayMesh) -> void:
	if _claves.has(n):
		return
	var a: Array = malla.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var entero := malla.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var formas := []
	var todas := malla.surface_get_blend_shape_arrays(0)
	for k in todas.size():
		var dv: PackedVector3Array = todas[k][Mesh.ARRAY_VERTEX]
		var dn: PackedVector3Array = todas[k][Mesh.ARRAY_NORMAL]
		var mueve := PackedInt32Array()
		for i in dv.size():
			if entero:
				dv[i] -= v[i]
				dn[i] -= nor[i]
			if dv[i].length_squared() > 1e-10:
				mueve.append(i)
		formas.append([String(malla.get_blend_shape_name(k)), dv, dn, mueve])
	_claves[n] = {malla = malla, formas = formas}


## Cuelga del esqueleto la malla de un paquete de la biblioteca y suelta la anterior del mismo tipo.
func _poner_paquete(prefijo: String, id: String) -> void:
	for n: String in _mallas.keys():
		if n.begins_with(prefijo) and n != prefijo + id:
			_mallas[n].queue_free()
			_mallas.erase(n)
	if id == "" or id == Aspecto.SIN_PELO or _mallas.has(prefijo + id):
		return
	var m := Biblioteca.malla(id, aspecto.genero)
	if m == null:
		return
	if prefijo == "pelo_":
		m.mesh = _asentar(id, m.mesh, _claves.cabeza.malla)
	_esq.add_child(m)
	m.skeleton = NodePath("..")
	m.extra_cull_margin = 1.0
	_mallas[prefijo + id] = m
	var mat: Material = Biblioteca.material(id) if prefijo != "pelo_" else _rulos[0] if id == "afro" else _pelo
	for s in m.mesh.get_surface_count():
		m.set_surface_override_material(s, mat)


## Cuánto se conserva del volumen que un peinado trae sobre el cráneo. Los recogidos ya vienen ceñidos.
const VOLUMEN := {"cola": 1.0, "mono": 1.0, "afro": 0.55, "trenza": 0.50, "asimetrico": 0.55, "pixie": 0.50}
const VOLUMEN_COMUN := 0.32
const CRANEO := Vector3(0.0, 1.83, 0.04)  ## Centro de la cabeza, a la altura de las sienes.
const VUELTA := 32
const ALZA := 10
static var _asentados := {}
static var _craneo := PackedFloat32Array()


## Radio del cráneo en cada dirección, de las sienes hacia arriba.
static func _medir_craneo(cabeza: Mesh) -> void:
	_craneo.resize(VUELTA * (ALZA + 1))
	_craneo.fill(0.0)
	for p: Vector3 in cabeza.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if p.y < CRANEO.y - 0.01:
			continue
		var d := p - CRANEO
		d.x = clampf(d.x, -0.082, 0.082)  # Sin contar las orejas.
		var g := int(round(fposmod(atan2(d.x, d.z), TAU) / TAU * VUELTA)) % VUELTA
		var h := int(round(maxf(asin(clampf(d.y / d.length(), 0.0, 1.0)), 0.0) / (PI / 2) * ALZA))
		_craneo[h * VUELTA + g] = maxf(_craneo[h * VUELTA + g], d.length())
	for vez in 4:  # Rellena lo que no tocó ningún punto.
		for i in _craneo.size():
			if _craneo[i] == 0.0:
				var h := i / VUELTA
				var g := i % VUELTA
				_craneo[i] = maxf(_craneo[h * VUELTA + (g + 1) % VUELTA], _craneo[h * VUELTA + (g + VUELTA - 1) % VUELTA])


static func _radio(d: Vector3) -> float:
	var g := fposmod(atan2(d.x, d.z), TAU) / TAU * VUELTA
	var h := asin(clampf(d.y / d.length(), 0.0, 1.0)) / (PI / 2) * ALZA
	var g0 := int(g) % VUELTA
	var g1 := (g0 + 1) % VUELTA
	var h0 := mini(int(h), ALZA - 1)
	var u := g - floorf(g)
	return lerpf(lerpf(_craneo[h0 * VUELTA + g0], _craneo[h0 * VUELTA + g1], u), lerpf(_craneo[(h0 + 1) * VUELTA + g0], _craneo[(h0 + 1) * VUELTA + g1], u), h - h0)


## Acerca el pelo al cráneo: muchos moldes vienen inflados y agrandan la cabeza.
static func _asentar(id: String, pelo: Mesh, cabeza: Mesh) -> Mesh:
	var queda: float = VOLUMEN.get(id, VOLUMEN_COMUN)
	if queda >= 1.0:
		return pelo
	id += "/%d" % pelo.surface_get_array_len(0)  # Por si se cambia el paquete.
	if _asentados.has(id):
		return _asentados[id]
	if _craneo.is_empty():
		_medir_craneo(cabeza)
	var m := ArrayMesh.new()
	for s in pelo.get_surface_count():
		var a: Array = pelo.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in v.size():
			# Bajo las sienes se corre lo mismo que en las sienes, cada vez menos hasta los hombros.
			var d := Vector3(v[i].x, maxf(v[i].y, CRANEO.y), v[i].z) - CRANEO
			var largo := d.length()
			if largo < 0.02:
				continue
			var sobra := largo - _radio(d) - 0.005
			if sobra > 0.0:
				v[i] -= d / largo * sobra * (1.0 - queda) * smoothstep(1.60, 1.78, v[i].y)
		a[Mesh.ARRAY_VERTEX] = v
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(s, pelo.surface_get_material(s))
	_asentados[id] = m
	return m


func _cargar() -> void:
	if _raiz:
		remove_child(_raiz)
		_raiz.queue_free()
	_mallas.clear()
	_hueso.clear()
	_giros.clear()
	_raiz = (load(MODELOS[aspecto.genero]) as PackedScene).instantiate()
	add_child(_raiz)
	_esq = _raiz.find_children("*", "Skeleton3D", true, false)[0]
	for m: MeshInstance3D in _raiz.find_children("*", "MeshInstance3D", true, false):
		_mallas[String(m.name)] = m
		# Los huesos se alejan de la pose original; así la malla no desaparece en los bordes.
		m.extra_cull_margin = 1.0
		if m.get_blend_shape_count() > 0:
			_leer_formas(String(m.name), m.mesh)
		if String(m.name).begins_with("aros"):
			_calzar_aros(m)
		_vestir_malla(String(m.name), m)
	_mallas.unas = _poner_unas(_mallas.manos)
	for i in _esq.get_bone_count():
		_hueso[_esq.get_bone_name(i)] = i
		var h := _esq.get_bone_name(i)
		var p := _esq.get_bone_parent(i)
		_giros[h] = Quaternion.IDENTITY
		_rest[h] = _esq.get_bone_global_rest(i)
		_rep[h] = Basis(_rest[h].basis).orthonormalized()
		_base[h] = _esq.get_bone_global_rest(p).basis.orthonormalized().inverse() if p >= 0 else Basis.IDENTITY
	for l: String in ["Left", "Right"]:
		var d := _reposo(l + "ForeArm").origin - _reposo(l + "Arm").origin
		var meta := BRAZO_CAIDO * Vector3(signf(d.x), 1, 1)
		_caido[l] = Quaternion(d.normalized(), meta.normalized())
		var ante: Vector3 = _caido[l] * (_reposo(l + "Hand").origin - _reposo(l + "ForeArm").origin)
		_codo[l] = atan2(ante.z, -ante.y)
	_relajar_manos()
	for p in 3:
		if puesto[p] != "":
			_poner_tela(puesto[p], _tela_puesta[p])
	_pose_antes = -1
	_animar(0.0)


## La mano viene abierta, como la necesita el modelado. Aquí se juntan los dedos y se curvan, más hacia el meñique.
func _relajar_manos() -> void:
	_dedos.clear()
	_dedos_puestos = false
	for l: String in ["Left", "Right"]:
		var mano := _reposo(l + "Hand").origin
		var palma := (_reposo(l + "HandIndex1").origin - mano).cross(_reposo(l + "HandPinky1").origin - mano).normalized()
		palma *= signf((_reposo(l + "HandThumb3").origin - mano).dot(palma))
		var medio := (_reposo(l + "HandMiddle2").origin - _reposo(l + "HandMiddle1").origin).normalized()
		var curva := {Index = [-0.10, -0.02, -0.12], Middle = [-0.03, 0.04, -0.10], Ring = [0.03, 0.08, -0.08], Pinky = [0.04, 0.08, -0.08], Thumb = [0.06, 0.06, 0.02]}
		for d: String in curva:
			var eje := (_reposo(l + "Hand%s2" % d).origin - _reposo(l + "Hand%s1" % d).origin).normalized()
			var juntar := eje.signed_angle_to(medio, palma) * (0.38 if d == "Thumb" else 0.85)
			for k in 3:
				var giro := Basis(eje.cross(palma).normalized(), curva[d][k])
				if k == 0:
					giro = Basis(palma, juntar) * giro
				_dedos[l + "Hand%s%d" % [d, k + 1]] = giro
		# Mano más chica en ella; los dedos heredan la escala.
		_esq.set_bone_pose_scale(_hueso[l + "Hand"], Vector3.ONE * 0.92)
		# Hombros más juntos: el molde los trae anchos para una cabeza de este porte.
		var brazo: int = _hueso[l + "Arm"]
		_esq.set_bone_pose_position(brazo, _esq.get_bone_rest(brazo).origin * HOMBROS)
	_esq.set_bone_pose_scale(_hueso.Head, Vector3.ONE * CABEZA)


func _reposo(hueso: String) -> Transform3D:
	return _rest[hueso]


## Materiales que no son tela elegida por el jugador.
func _vestir_malla(n: String, m: MeshInstance3D) -> void:
	var g: String = Aspecto.GENEROS[aspecto.genero]
	for s in m.mesh.get_surface_count():
		var mat: Material
		match String(m.mesh.surface_get_material(s).resource_name):
			"piel":
				mat = _piel_pierna if n == "piernas" else _piel_brazo if n == "brazos" else _piel
			"pelo":
				mat = _pelo
			"pestana":
				mat = _pestana
			"malla":
				mat = _forro
			"camisa_int":
				mat = _plano("camisa_int", Color("#ece7df"), 0.8)
			"corbata":
				mat = _plano("corbata", Color("#2b2440"), 0.45)
			"boton":
				mat = _plano("boton", Color("#1c1716"), 0.3)
			"oro":
				mat = _plano("oro", Color("#e0ac4e"), 0.22, 0.9)
			"brillante":
				mat = _joya()
			"perla":
				mat = _plano("perla", Color("#f3e9df"), 0.18, 0.15)
			"cartera":
				mat = _plano("cartera", Color("#241a22"), 0.30, 0.1)
			"cuero" when n.begins_with("zapato"):
				mat = ShaderMaterial.new()
				mat.shader = preload("res://src/sombras/cuero.gdshader")
				mat.set_shader_parameter("dibujo", load(DIR + "%s_%s.png" % [n, g]))
			"cuero":
				mat = _liso(DIR + (n + ".png" if n == "guantes" else "%s_%s.png" % [n, g]), 0.38)
			"lente":
				mat = _liso(DIR + n + ".png", 0.15, true)
				if n == "lentes1":
					_lente = ShaderMaterial.new()
					_lente.shader = preload("res://src/sombras/lente.gdshader")
					_lente.render_priority = 1  # Después de cejas y pestañas.
					mat = _lente
		if mat:
			m.set_surface_override_material(s, mat)


## Brillantes: sin un reflejo de la sala se verían grises, así que traen luz propia.
static func _joya() -> StandardMaterial3D:
	var m := _plano("brillante", Color("#eef4ff"), 0.05)
	m.emission_enabled = true
	m.emission = Color("#aebfe0")
	m.emission_energy_multiplier = 0.45
	return m


static func _plano(id: String, c: Color, rugoso: float, metal := 0.0) -> StandardMaterial3D:
	if not _hechos.has(id):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rugoso
		m.metallic = metal
		m.vertex_color_use_as_albedo = metal == 0.0
		_hechos[id] = m
	return _hechos[id]


static func _liso(ruta: String, rugoso: float, transparente := false) -> StandardMaterial3D:
	if not _hechos.has(ruta):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(ruta)
		m.roughness = rugoso
		if transparente:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_hechos[ruta] = m
	return _hechos[ruta]


## Cejas y pestañas.
static func _vello(ruta: String, c: Color) -> StandardMaterial3D:
	var id := ruta + c.to_html()
	if not _hechos.has(id):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(ruta)
		m.albedo_color = c
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 1.0
		m.metallic_specular = 0.0
		_hechos[id] = m
	return _hechos[id]


func tela(prenda: String, id: String, genero: int) -> ShaderMaterial:
	var clave := "%s/%s/%d" % [prenda, id, genero]
	if not _telas.has(clave):
		var m := ShaderMaterial.new()
		m.shader = preload("res://src/sombras/tela.gdshader")
		m.set_shader_parameter("tela", load("res://assets/telas/%s.png" % id))
		m.set_shader_parameter("trama", load("res://assets/telas/%s_n.png" % id))
		m.set_shader_parameter("repeticion", 7.0 if id == "encaje" else 4.0)
		m.set_shader_parameter("rugosidad", {"seda": 0.32, "lentejuelas": 0.26, "saten": 0.44, "terciopelo": 0.95, "encaje": 0.7}.get(id, 0.88))
		m.set_shader_parameter("lentejuelas", id == "lentejuelas")
		m.set_shader_parameter("abriga", prenda == "capa")
		m.set_shader_parameter("brillo_borde", {"seda": 0.9, "lana": 0.7, "saten": 0.35, "terciopelo": 1.1}.get(id, 0.25))
		var base := DIR + "%s_%s" % [COSTURAS.get(prenda, prenda), Aspecto.GENEROS[genero]]
		for par: Array in [["costura", "_s.png"], ["relieve", "_n.png"]]:
			if ResourceLoader.exists(base + par[1]):
				m.set_shader_parameter(par[0], load(base + par[1]))
				m.set_shader_parameter("con_" + par[0], true)
		m.set_shader_parameter("delante", 0.10 if prenda == "capa" else 0.0)
		_telas[clave] = m
	return _telas[clave]


func _poner_tela(prenda: String, id_tela: String) -> void:
	var m: MeshInstance3D = _mallas[prenda]
	for s in m.mesh.get_surface_count():
		if m.mesh.surface_get_material(s).resource_name == "tela":
			m.set_surface_override_material(s, tela(prenda, id_tela, aspecto.genero))


func vestir(parte: int, prenda := "", id_tela := "retazo") -> void:
	puesto[parte] = prenda
	_tela_puesta[parte] = id_tela
	if prenda != "":
		_poner_tela(prenda, id_tela)
	_mostrar()


func vestir_todo(piezas: Array) -> void:
	for i in 3:
		vestir(i, piezas[i][0], piezas[i][1])


## Decide qué mallas se ven. Lo que queda bajo la ropa se esconde para que no la atraviese.
func _mostrar() -> void:
	# El cuerpo va siempre entero: bajo la ropa se adelgaza, no se borra.
	var ver := ["cabeza", "malla", "brazos", "piernas", "ojos", "pestana%d" % aspecto.pestanas, "zapato%d" % aspecto.zapatos]
	ver.append_array(puesto)
	ver.append_array(["guantes"] if aspecto.guantes else ["manos", "unas"])
	_medir_ancho()
	if puesto[1] == "":
		ver.append("malla_pierna")
	if aspecto.zapatos == 1:
		ver.append("pies")
	if aspecto.lentes is String:
		ver.append("extra_" + aspecto.lentes)
	elif aspecto.lentes > 0:
		ver.append("lentes%d" % (1 if aspecto.lentes == 3 else aspecto.lentes))
		# Los de sol son los mismos con cristal oscuro.
		_lente.set_shader_parameter("cristal", Color(0.035, 0.022, 0.030, 0.93) if aspecto.lentes == 3 else Color(0.9, 0.95, 1.0, 0.10))
	if aspecto.aros:
		ver.append("aros" if aspecto.aros == 1 else "aros%d" % aspecto.aros)
	if aspecto.collar and puesto[2] != "bufanda" and puesto[0] not in ["blusa", "chaqueta", "blazer", "tapado", "abrigo"]:
		ver.append("collar" if aspecto.collar == 1 else "collar%d" % aspecto.collar)
	if aspecto.tiara and puesto[2] not in ["sombrero", "boina"]:
		ver.append("tiara")
	if aspecto.pulsera and puesto[0] not in TAPA_BRAZOS and not aspecto.guantes:
		ver.append("pulsera" if aspecto.pulsera == 1 else "pulsera%d" % aspecto.pulsera)
	if aspecto.cartera:
		ver.append("cartera")
	ver.append("pelo_" + aspecto.pelo)
	for n: String in _mallas:
		_mallas[n].visible = n in ver
	# Bajo una falda solo se dibuja lo que asoma por el ruedo o por el tajo.
	var tope := 9.0
	for p: String in puesto:
		if FALDONES.has(p):
			tope = FALDONES[p].tajo if FALDONES[p].has("tajo") else (_mallas[p] as MeshInstance3D).mesh.get_aabb().position.y + 0.10
			_mallas.malla_pierna.visible = false
	var tapada: bool = puesto[1] in TAPA_PIERNAS
	_piel_pierna.set_shader_parameter("tope", 0.20 if tapada else tope)
	_piel_pierna.set_shader_parameter("hunde", 0.012 if tapada else 0.0 if tope > 8.0 else 0.016)
	var atras := 0.0 if tope > 8.0 else 0.09
	_piel_pierna.set_shader_parameter("atras", atras)
	_forro.set_shader_parameter("atras", atras)
	for n: String in _mallas:
		if n.begins_with("zapato"):
			((_mallas[n] as MeshInstance3D).get_surface_override_material(0) as ShaderMaterial).set_shader_parameter("atras", atras if tope < 0.45 else 0.0)
	_piel_brazo.set_shader_parameter("tope", -9.0)
	_piel_brazo.set_shader_parameter("hunde", 0.008 if puesto[0] in TAPA_BRAZOS else 0.0)
	_forro.set_shader_parameter("desde", -9.0 if tope > 8.0 else 1.02)
	_forro.set_shader_parameter("sisa", 0.128 if puesto[0] in SIN_MANGAS else 9.0)
	var ax: Vector3 = TONO_CARA[aspecto.piel] * (_piel.get_shader_parameter("tono") as Vector3) * float(_piel.get_shader_parameter("claridad")) * 0.86
	_forro.set_shader_parameter("axila", ax)
	# El forro que asoma por el escote toma el color de la tela.
	_forro.set_shader_parameter("tono", Reglas.TELAS[_tela_puesta[0]].color.darkened(0.35) if puesto[0] != "" else Color("#26232b"))
	_taco = maxf(0.0, -(_mallas["zapato%d" % aspecto.zapatos] as MeshInstance3D).mesh.get_aabb().position.y - 0.002)
	_peinar("corte", {"sombrero": -0.075, "boina": -0.060}.get(puesto[2], 9.0))
	_peinar("caida", {"sombrero": -0.12, "boina": -0.25}.get(puesto[2], 0.0))


func _faldon() -> Dictionary:
	for p: String in puesto:
		if FALDONES.has(p):
			return FALDONES[p]
	return {}


## Pequeño rebote al estrenar una prenda.
func estrenar() -> void:
	_salto = 1.0


func _process(delta: float) -> void:
	_t += delta
	_salto = move_toward(_salto, 0.0, delta * 2.6)
	_animar(delta)
	_ojear(delta)
	var r := sin(_salto * PI) * 0.018
	_esq.scale = Vector3(1.0 + r, 1.0 - r, 1.0 + r)


## Parpadea cada tanto y mueve la mirada a saltitos, como cualquiera.
func _ojear(delta: float) -> void:
	_parpado -= delta
	var cierra := 0.0
	if _parpado < 0.0:
		var u := -_parpado / 0.19
		cierra = smoothstep(0.0, 0.38, u) * (1.0 - smoothstep(0.50, 1.0, u))
		if u >= 1.0:
			_parpado = _azar.randf_range(1.6, 5.0) if _azar.randf() > 0.15 else 0.12
	_fijo -= delta
	if _fijo < 0.0:
		_fijo = _azar.randf_range(0.7, 2.6)
		_mira_va = Vector2.ZERO if _azar.randf() < 0.5 else Vector2(_azar.randf_range(-0.016, 0.016), _azar.randf_range(-0.006, 0.006))
	_mira = _mira.lerp(_mira_va, 1.0 - exp(-30.0 * delta))
	var g: Quaternion = _esq.get_bone_global_pose(_hueso.Head).basis.get_rotation_quaternion() * _reposo("Head").basis.get_rotation_quaternion().inverse()
	for m: ShaderMaterial in [_piel, _pestana]:
		m.set_shader_parameter("parpadeo", lerpf(_caracter(aspecto.cara).parpado, 1.0, cierra))
		m.set_shader_parameter("giro", Vector4(g.x, g.y, g.z, g.w))
	_ojos.set_shader_parameter("mirada", _mira)


func _animar(delta: float) -> void:
	if pose != _pose_antes:
		_mezcla = 0.0 if _pose_antes >= 0 else 1.0
		_antes = _giros.duplicate()
		_lugar_antes = _lugar
		_pose_antes = pose
	_mezcla = minf(1.0, _mezcla + delta / (0.35 if pose == Pose.CAMINAR else 0.55))
	var g := {}
	for h: String in _giros:
		g[h] = Vector3.ZERO
	var resp := sin(_t * 1.7)
	var peso := sin(_t * 0.55)
	var lugar := Vector3(0, -0.008, 0)
	# Cada pie: dónde está el tobillo respecto al suelo bajo la cadera, inclinación, giro hacia afuera y doblez de los dedos.
	var pies := {Left = [Vector3(0.085, 0, 0), 0.0, 0.16, 0.0], Right = [Vector3(-0.085, 0, 0), 0.0, 0.16, 0.0]}
	g.Spine1 = Vector3(resp * 0.008, 0, 0)
	# Codos apenas doblados, colgando.
	for l: String in ["Left", "Right"]:
		g[l + "ForeArm"] = Vector3(_codo[l] - 0.30, 0, 0)
	if pose != Pose.CAMINAR:
		_peinar("vaiven", Vector2(peso * 0.004, 0))
	match pose:
		Pose.QUIETO:
			# Peso en una pierna, que cambia despacio; los pies no se mueven.
			lugar += Vector3(peso * 0.030, 0, 0)
			pies.Left[0].z = 0.05
			g.Hips = Vector3(0, 0, peso * 0.045)
			g.Spine1 += Vector3(0, 0, -peso * 0.05)
			g.Neck = Vector3(0, sin(_t * 0.43) * 0.10, peso * 0.02)
			g.Head = Vector3(resp * 0.008, sin(_t * 0.43) * 0.12, 0)
		Pose.CAMINAR:
			lugar = _marcha(g, pies)
		Pose.POSAR:
			# Todo el peso en la derecha, la izquierda adelante y suelta.
			lugar += Vector3(-0.045, -0.002, 0)
			pies.Left = [Vector3(0.07, 0, 0.17), 0.0, 0.30, 0.0]
			pies.Right = [Vector3(-0.07, 0, -0.02), 0.0, 0.14, 0.0]
			g.Hips = Vector3(0, 0.10, -0.085)
			g.Spine1 = Vector3(-0.02, 0.02, 0.06)
			g.Spine2 = Vector3(-0.03, 0.02, 0.05 + resp * 0.01)
			# Mano en la cadera.
			g.RightArm = Vector3(0.42, 0, -0.62)
			g.RightForeArm = Vector3(-0.35, 0, 1.30)
			g.LeftArm = Vector3(0.05, 0, 0.05)
			g.Neck = Vector3(0, -0.07, -0.02)
			g.Head = Vector3(-0.03, -0.09 + sin(_t * 0.5) * 0.06, -0.02)
		Pose.JARRA:
			# Las dos manos en la cintura, bien plantada, y el peso va de una cadera a la otra.
			lugar += Vector3(0.035 + peso * 0.006, -0.004, 0)
			pies.Left = [Vector3(0.095, 0, -0.02), 0.0, 0.16, 0.0]
			pies.Right = [Vector3(-0.085, 0, 0.10), 0.0, 0.34, 0.0]
			g.Hips = Vector3(0, -0.12, 0.080)
			g.Spine1 = Vector3(-0.03, 0.05, -0.055)
			g.Spine2 = Vector3(-0.04, 0.05, -0.045 + resp * 0.01)
			g.RightArm = Vector3(0.42, 0, -0.62)
			g.RightForeArm = Vector3(-0.35, 0, 1.30)
			g.LeftArm = Vector3(0.42, 0, 0.62)
			g.LeftForeArm = Vector3(-0.35, 0, -1.30)
			g.Neck = Vector3(-0.02, 0.05, 0.02)
			g.Head = Vector3(-0.04, 0.05, 0.05)
		Pose.PERFIL:
			# Tres cuartos: cadera de lado, pierna de adelante estirada y la cara a la cámara.
			lugar += Vector3(-0.035, -0.006, -0.02)
			pies.Left = [Vector3(0.015, 0, 0.21), 0.0, -0.20, 0.0]
			pies.Right = [Vector3(-0.050, 0, -0.05), 0.0, -0.55, 0.0]
			g.Hips = Vector3(0, -0.52, -0.070)
			g.Spine1 = Vector3(-0.03, 0.07, 0.05)
			g.Spine2 = Vector3(-0.05, 0.10, 0.04 + resp * 0.01)
			g.RightArm = Vector3(0.42, 0, -0.62)
			g.RightForeArm = Vector3(-0.35, 0, 1.30)
			g.LeftArm = Vector3(-0.10, 0, 0.12)
			g.Neck = Vector3(0, 0.14, 0)
			g.Head = Vector3(-0.03, 0.20, -0.04)
		Pose.HOMBRO:
			# De espalda al público, mira por encima del hombro.
			lugar += Vector3(-0.040, -0.002, 0)
			pies.Left = [Vector3(0.07, 0, 0.13), 0.0, 0.26, 0.0]
			pies.Right = [Vector3(-0.07, 0, -0.02), 0.0, 0.12, 0.0]
			g.Hips = Vector3(0, 0.10, -0.085)
			g.Spine1 = Vector3(-0.02, 0.22, 0.05)
			g.Spine2 = Vector3(-0.03, 0.26, 0.05 + resp * 0.01)
			g.RightArm = Vector3(0.42, 0, -0.62)
			g.RightForeArm = Vector3(-0.35, 0, 1.30)
			g.LeftArm = Vector3(0.05, 0, 0.05)
			g.Neck = Vector3(0, 0.42, 0)
			g.Head = Vector3(-0.05, 0.62, -0.03)
		Pose.CELEBRAR:
			var b := sin(_t * 5.0)
			# Saluda al público con la derecha.
			g.RightArm = Vector3(-0.45, 0, -0.55)
			g.RightForeArm = Vector3(_codo.Right - 2.35, -1.25, b * 0.16)
			lugar += Vector3(0.03, 0, 0)
			pies.Right[0].z = 0.06
			g.Hips = Vector3(0, 0, 0.05)
			g.Spine1 = Vector3(-0.02, 0, -0.04)
			g.Spine2 = Vector3(-0.03, 0, -0.02 + b * 0.01)
			g.Head = Vector3(-0.04, 0, 0.05 + b * 0.015)
		Pose.PENA:
			g.Spine = Vector3(0.05, 0, 0)
			g.Spine1 = Vector3(0.07 + resp * 0.01, 0, 0)
			g.Spine2 = Vector3(0.08, 0, 0)
			g.Neck = Vector3(0.18, 0, 0)
			g.Head = Vector3(0.20, sin(_t * 1.3) * 0.12, 0)
			g.LeftArm = Vector3(-0.10, 0, 0)
			g.RightArm = Vector3(-0.10, 0, 0)
	# Las palmas miran hacia el cuerpo; el giro se reparte para no retorcer la manga.
	for l: String in ["Left", "Right"]:
		var lado := -1.0 if l == "Left" else 1.0
		g[l + "Arm"] += Vector3(0, lado * 0.16, 0)
		g[l + "ForeArm"] += Vector3(0, lado * 0.05, 0)
		g[l + "Hand"] += Vector3(0, lado * 0.20, 0)
	_abrir_brazos(g)
	for h: String in g:
		g[h] = Quaternion.from_euler(g[h])
	for l: String in ["Left", "Right"]:
		_pierna(g, l, lugar + Vector3(0, _taco, 0), pies[l])
	lugar.y += _taco
	var k := smoothstep(0.0, 1.0, _mezcla)
	_lugar = _lugar_antes.lerp(lugar, k)
	for h: String in _giros:
		_giros[h] = (_antes[h] as Quaternion).slerp(g[h], k) if k < 1.0 else g[h]
		var i: int = _hueso[h]
		# Los dedos no cambian: se ponen una vez.
		if _dedos.has(h):
			if not _dedos_puestos:
				_esq.set_bone_pose_rotation(i, ((_base[h] as Basis) * _dedos[h] * _rep[h]).get_rotation_quaternion())
			continue
		var giro := Basis(_giros[h] as Quaternion)
		for l: String in _caido:
			var q := Basis(_caido[l] as Quaternion)
			if h == l + "Arm":
				giro = giro * q
			elif h == l + "ForeArm" or h == l + "Hand":
				giro = q.inverse() * giro * q
		_esq.set_bone_pose_rotation(i, ((_base[h] as Basis) * giro * _rep[h]).get_rotation_quaternion())
	_dedos_puestos = true
	_esq.position = _lugar
	_volar(pies)


var _esmalte := StandardMaterial3D.new()
var _ancho_ropa := 0.19  ## Medio ancho de la ropa a la altura de las manos.
var _abre := {Left = 0.0, Right = 0.0}
static var _anchos := {}


## Medio ancho de lo que lleva puesto donde cuelgan las manos. Las mangas no cuentan.
func _medir_ancho() -> void:
	_ancho_ropa = 0.0
	var alto := _reposo("Hips").origin.y
	for n: String in puesto + ["piernas"]:
		if n == "" or n == "capa":
			continue
		if not _anchos.has(n):
			var m: MeshInstance3D = _mallas[n]
			var mayor := 0.0
			for s in m.mesh.get_surface_count():
				var a: Array = m.mesh.surface_get_arrays(s)
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var hs: PackedInt32Array = a[Mesh.ARRAY_BONES]
				var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
				var c := hs.size() / v.size()
				for i in v.size():
					if v[i].y > alto - 0.22 and v[i].y < alto + 0.02 and absf(v[i].x) > mayor:
						var manga := 0.0
						for k in c:
							var h := _nombre_hueso(m, hs[i * c + k])
							if h.contains("Arm") or h.contains("Hand"):
								manga += ws[i * c + k]
						if manga < 0.2:
							mayor = absf(v[i].x)
			_anchos[n] = mayor
		_ancho_ropa = maxf(_ancho_ropa, _anchos[n])


func _nombre_hueso(m: MeshInstance3D, i: int) -> String:
	var h := String(m.skin.get_bind_name(i))
	return h if h != "" else _esq.get_bone_name(m.skin.get_bind_bone(i))


## Abre los brazos que cuelgan lo justo para que los dedos rocen la ropa sin meterse en ella.
func _abrir_brazos(g: Dictionary) -> void:
	var cadera := _esq.get_bone_global_pose(_hueso.Hips).origin.x
	for l: String in ["Left", "Right"]:
		var signo := 1.0 if l == "Left" else -1.0
		var cuelga: bool = absf(g[l + "Arm"].z) < 0.2 and absf(g[l + "ForeArm"].z) < 0.2 and pose != Pose.CELEBRAR
		if cuelga:
			var dentro := 9.0
			for d: String in ["Thumb3", "Index3", "Middle3", "Ring3"]:
				dentro = minf(dentro, (_esq.get_bone_global_pose(_hueso[l + "Hand" + d]).origin.x - cadera) * signo)
			var falta := (_ancho_ropa + 0.012 - dentro) / 0.58
			# Se abre rápido y se cierra lento: así no tirita al caminar.
			_abre[l] = clampf(_abre[l] + (falta if falta > 0.0 else falta * 0.12), 0.0, 0.44)
		else:
			_abre[l] = 0.0
		# El hombro abre y el antebrazo cae un poco de vuelta: el brazo queda relajado, no como aspa.
		g[l + "Arm"].z += signo * _abre[l] * 1.12
		g[l + "ForeArm"].z -= signo * _abre[l] * 0.22


## Uñas de verdad, una lámina curva sobre cada dedo.
func _poner_unas(manos: MeshInstance3D) -> MeshInstance3D:
	_esmalte.roughness = 0.16
	_esmalte.metallic_specular = 0.7
	_esmalte.cull_mode = BaseMaterial3D.CULL_DISABLED
	var m := MeshInstance3D.new()
	m.name = "unas"
	m.mesh = load(DIR + "unas.res") if ResourceLoader.exists(DIR + "unas.res") else null  # La hace tools/unas.gd.
	m.skin = manos.skin
	m.skeleton = manos.skeleton
	m.extra_cull_margin = 1.0
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.material_override = _esmalte
	manos.get_parent().add_child(m)
	return m


## Un ciclo de caminata. Los ángulos parten de tablas de marcha humana; de la pasarela actual toma los pies
## casi en línea, los brazos quietos y la mirada fija. Devuelve cuánto se corre la cadera.
func _marcha(g: Dictionary, pies: Dictionary) -> Vector3:
	var metros := avance if avance >= 0.0 else _t * 1.1
	# Mientras más larga la falda, más cortos los pasos.
	var largo: float = _faldon().get("paso", 1.0)
	var f := metros / (ZANCADA * largo) + 0.30
	# Nadie da dos pasos iguales.
	var viva := 1.0 + 0.05 * sin(metros * 1.9) + 0.03 * sin(metros * 4.3 + 1.0)
	for l: String in ["Left", "Right"]:
		var signo := 1.0 if l == "Left" else -1.0
		var c := fposmod(f + (0.0 if l == "Left" else 0.5), 1.0)
		var z := CONTACTO - ZANCADA * c
		var alto := 0.0
		var dedos := 0.8
		if c > APOYO:
			var u := (c - APOYO) / (1.0 - APOYO)
			var fin := CONTACTO - ZANCADA * APOYO
			z = fin * (2 * u * u * u - 3 * u * u + 1) + CONTACTO * (3 * u * u - 2 * u * u * u) - 0.30 * ((u * u * u - 2 * u * u + u) + (u * u * u - u * u))
			alto = 0.035 * pow(sin(PI * u), 2.0)
			dedos = 0.8 * (1.0 - smoothstep(0.0, 0.4, u))
		# Un pie cae delante del otro; al pasar, el que va en el aire rodea al apoyado.
		var rodeo := 0.0 if c <= APOYO else sin(PI * (c - APOYO) / (1.0 - APOYO))
		pies[l] = [Vector3(signo * (0.022 + 0.035 * rodeo), alto, z * largo), _inclinacion(c) * largo, 0.10, dedos]
		# El brazo cuelga y se mece desde el hombro, más hacia atrás que hacia adelante. Codo y mano llegan después.
		var brazo := lerpf(0.55, 1.0, largo) * viva * (0.55 if "capa" in puesto else 1.0)  # Bajo una capa los brazos se mecen poco.
		g[l + "Arm"] = Vector3(0.12 + 0.24 * cos(TAU * (c - 0.02)) * brazo, 0, signo * 0.095)
		g[l + "ForeArm"] = Vector3(_codo[l] - 0.17 + 0.13 * cos(TAU * (c - 0.11)) * brazo, 0, 0)
		g[l + "Hand"] = Vector3(0.12 * cos(TAU * (c - 0.20)) * brazo, 0, 0)
	var giro := -cos(TAU * f) * largo * viva      # Hacia adelante el lado de la pierna que avanza.
	var carga := sin(TAU * (f - 0.05))            # 1 con el peso en la izquierda, -1 en la derecha.
	var tarde := -cos(TAU * (f - 0.06)) * largo * viva  # Los hombros responden un poco después.
	var ladeo := 0.080 * viva  # Unos 5°, como al andar de verdad: más que eso se ve actuado.
	# Cadera adelante y hombros atrás, como en la pasarela.
	g.Hips = Vector3(-0.030, giro * 0.11, carga * ladeo)
	g.Spine = Vector3(-0.010, -giro * 0.03, -carga * ladeo * 0.30)
	g.Spine1 = Vector3(-0.030, -giro * 0.04 - tarde * 0.02, -carga * ladeo * 0.42)
	g.Spine2 = Vector3(-0.045, -tarde * 0.09, -carga * ladeo * 0.34)
	# La cabeza deshace lo que gira el tronco: la mirada queda al frente.
	var resto := Vector3(-0.110, giro * 0.04 - tarde * 0.11, -carga * ladeo * 0.06)
	g.Neck = -resto * 0.55
	g.Head = -resto * 0.42
	# El pelo se queda atrás y llega tarde a cada paso.
	_peinar("vaiven", Vector2(-0.014 * sin(TAU * (f - 0.17)), -0.010 - 0.006 * cos(2.0 * TAU * (f - 0.15))) * largo)
	var baja := lerpf(0.008, 0.0165, largo)
	return Vector3(carga * 0.020, -baja - 0.0125 * largo * cos(2.0 * TAU * (f - 0.02)), 0)


static func _inclinacion(c: float) -> float:
	for i in range(1, PIE.size() - 2):
		if c <= PIE[i + 1][0] and c >= PIE[i][0]:
			if PIE[i][1] == PIE[i + 1][1]:
				return deg_to_rad(PIE[i][1])
			return deg_to_rad(cubic_interpolate_in_time(PIE[i][1], PIE[i + 1][1], PIE[i - 1][1], PIE[i + 2][1], (c - PIE[i][0]) / (PIE[i + 1][0] - PIE[i][0]), PIE[i + 1][0] - PIE[i][0], PIE[i - 1][0] - PIE[i][0], PIE[i + 2][0] - PIE[i][0]))
	return 0.0


## Lleva el pie a su lugar: dobla cadera y rodilla lo que haga falta (cinemática inversa de dos huesos).
func _pierna(g: Dictionary, l: String, lugar: Vector3, pie: Array) -> void:
	var cadera := _reposo("Hips").origin
	var muslo := _reposo(l + "UpLeg").origin
	var rodilla := _reposo(l + "Leg").origin
	var tobillo := _reposo(l + "Foot").origin
	var signo := 1.0 if l == "Left" else -1.0
	var tronco := Basis(g.Hips as Quaternion)
	var planta := Basis.from_euler(Vector3(pie[1], signo * pie[2], 0))
	# El pie pivota en el talón si cae y en la bola si despega.
	var pivote := _reposo(l + "ToeBase").origin - tobillo
	var alto := tobillo.y + _taco
	pivote.y = -alto
	if pie[1] < 0.0:
		pivote = Vector3(0, -alto, ATRAS)
	var recto := Basis(Vector3.UP, signo * pie[2])
	var meta: Vector3 = Vector3(pie[0].x, pie[0].y + alto, pie[0].z + muslo.z) + recto * pivote - planta * pivote
	var desde := cadera + tronco * (muslo - cadera)
	var a := rodilla - muslo
	var b := tobillo - rodilla
	var d := meta - lugar - desde
	var n := clampf(d.length(), absf(a.length() - b.length()) + 0.01, (a.length() + b.length()) * 0.9995)
	var eje := d.normalized()
	var frente := recto * Vector3(signo * 0.04, 0, 1)
	frente = (frente - eje * frente.dot(eje)).normalized()
	var x := (a.length_squared() - b.length_squared() + n * n) / (2.0 * n)
	var va := eje * x + frente * sqrt(maxf(0.0, a.length_squared() - x * x))
	var vb := eje * n - va
	var lateral := eje.cross(frente).normalized()
	var m := _marco(va, lateral) * _marco(a, Vector3.LEFT).inverse()
	var c := _marco(vb, lateral) * _marco(b, Vector3.LEFT).inverse()
	g[l + "UpLeg"] = (tronco.inverse() * m).get_rotation_quaternion()
	g[l + "Leg"] = (m.inverse() * c).get_rotation_quaternion()
	g[l + "Foot"] = (c.inverse() * planta).get_rotation_quaternion()
	g[l + "ToeBase"] = Quaternion.from_euler(Vector3(-maxf(0.0, pie[1]) * pie[3], 0, 0))


static func _marco(eje: Vector3, lado: Vector3) -> Basis:
	var y := eje.normalized()
	var z := lado.cross(y).normalized()
	return Basis(y.cross(z), y, z)


## La falda y la capa no tienen física: el ruedo acompaña a cada pierna para que no las atraviese.
func _volar(pies: Dictionary) -> void:
	for n: String in puesto:
		if n == "capa" or FALDONES.has(n):
			var z := []
			var k := _mezcla if pose == Pose.CAMINAR else 1.0 - _mezcla
			for l: String in ["Left", "Right"]:
				_ruedo[l] = pies[l][0].z if pose == Pose.CAMINAR else _ruedo.get(l, 0.0)
				z.append(_ruedo[l] * k)
			if n == "capa":
				(_mallas[n] as MeshInstance3D).get_surface_override_material(0).set_shader_parameter("holgura", 0.0 if _faldon().is_empty() else 0.10)
				z = [minf(z[0], z[1]) * 0.35, minf(z[0], z[1]) * 0.35]
			var tinta: ShaderMaterial = _telas["%s/%s/%d" % [n, _tela_puesta[puesto.find(n)], aspecto.genero]]
			tinta.set_shader_parameter("vuelo", Vector2(z[0], z[1]))
			if n == "capa":
				var puntos := PackedVector3Array()
				for l: String in ["Left", "Right"]:
					var mano := _esq.get_bone_global_pose(_hueso[l + "Hand"]).origin
					var nudillo := _esq.get_bone_global_pose(_hueso[l + "HandMiddle1"]).origin
					puntos.append_array([_esq.get_bone_global_pose(_hueso[l + "Arm"]).origin, _esq.get_bone_global_pose(_hueso[l + "ForeArm"]).origin, nudillo + (nudillo - mano) * 0.9])
				tinta.set_shader_parameter("brazos", puntos)
				tinta.set_shader_parameter("eje", _esq.get_bone_global_pose(_hueso.Spine2).origin.z)


## Alto de los ojos, para encuadrar la cara.
func alto_cara() -> float:
	return _reposo("Head").origin.y + 0.075 * CABEZA + _taco


## Los dos materiales del pelo comparten todos los valores.
func _peinar(que: String, valor: Variant) -> void:
	for m: ShaderMaterial in [_pelo, _sueltos] + _rulos:
		m.set_shader_parameter(que, valor)
