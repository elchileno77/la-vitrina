extends Node3D
## Modelo humano hecho en Blender (tools/blender/). Se viste mostrando mallas y se anima por código.
## Mira a +Z y pisa en Y = 0.

const Aspecto = preload("res://src/nucleo/aspecto.gd")
const Biblioteca = preload("res://src/biblioteca.gd")
const MODELOS := ["res://assets/modelos/mujer.glb", "res://assets/modelos/hombre.glb"]
const DIR := "res://assets/personas/"
enum Pose { QUIETO, CAMINAR, POSAR, CELEBRAR, PENA }
const TAPA_BRAZOS := ["blusa", "chaqueta", "abrigo"]
const TAPA_PIERNAS := ["pantalon", "campana"]
## Qué dibujo de costuras usa cada prenda (algunas comparten molde).
const COSTURAS := {"blusa": "camisa", "abrigo": "sueter", "campana": "pantalon"}
const BRAZO_CAIDO := Vector3(0.13, -1.0, 0.03)

static var _hechos := {}  ## Materiales compartidos entre personas.
var pose := Pose.QUIETO
var puesto: Array = ["", "", ""]
var aspecto := {}
var _esq: Skeleton3D
var _raiz: Node3D
var _mallas := {}
var _hueso := {}
var _giros := {}  ## Gesto actual por hueso, en ejes del cuerpo (euler).
var _caido := {}  ## Giro que baja cada brazo desde la pose en que se hizo la ropa.
var _dedos := {}  ## Dedos relajados y juntos, calculados una vez por cuerpo.
var _t := 0.0
var _salto := 0.0
var _tela_puesta: Array = ["", "", ""]
var _piel := ShaderMaterial.new()
var _pelo := ShaderMaterial.new()


func _init(como: Dictionary, desfase := 0.0) -> void:
	_t = desfase
	_piel.shader = preload("res://src/sombras/piel.gdshader")
	_pelo.shader = preload("res://src/sombras/pelo.gdshader")
	arreglar(como)


## Aplica un aspecto completo. Solo vuelve a cargar el cuerpo si cambió de mujer a hombre.
func arreglar(como: Dictionary) -> void:
	var otro: bool = aspecto.is_empty() or aspecto.genero != como.genero
	aspecto = como.duplicate()
	if otro:
		_cargar()
	var g: String = Aspecto.GENEROS[aspecto.genero]
	_piel.set_shader_parameter("piel", load(DIR + "piel_%s_%d.jpg" % [g, aspecto.piel]))
	_piel.set_shader_parameter("claridad", [0.88, 0.95, 0.95, 1.3][aspecto.piel])
	_piel.set_shader_parameter("maquillaje", load(DIR + "maquillaje_%s.png" % g))
	_piel.set_shader_parameter("detalle", load(DIR + "detalle_%s.png" % g))
	_piel.set_shader_parameter("labios", Aspecto.color("labios", aspecto.labios))
	_piel.set_shader_parameter("acabado", 0.5 * aspecto.acabado)
	_piel.set_shader_parameter("sombra", Aspecto.color("sombra", aspecto.sombra))
	_piel.set_shader_parameter("rubor", Aspecto.color("rubor", aspecto.rubor))
	_piel.set_shader_parameter("unas", Aspecto.color("unas", aspecto.unas))
	_piel.set_shader_parameter("delineado", 0.9 * aspecto.delineado)
	var tinte: Color = Aspecto.color("color_pelo", aspecto.color_pelo)
	_piel.set_shader_parameter("cabello", Color(tinte.darkened(0.25), 0.75))
	_pelo.set_shader_parameter("color", tinte)
	_pelo.set_shader_parameter("color2", Aspecto.color("color_mechas", aspecto.color_mechas))
	_pelo.set_shader_parameter("mechas", aspecto.mechas)
	_poner_paquete("pelo_", aspecto.pelo)
	_poner_paquete("extra_", aspecto.lentes if aspecto.lentes is String else "")
	if _mallas.has("pelo_" + aspecto.pelo):
		_pelo.set_shader_parameter("largo", _mallas.cabeza.mesh.get_aabb().end.y - _mallas["pelo_" + aspecto.pelo].mesh.get_aabb().position.y)
		_pelo.set_shader_parameter("hebras", Biblioteca.textura(aspecto.pelo))
	for n: String in _mallas:
		var m: MeshInstance3D = _mallas[n]
		if n.begins_with("ceja"):
			m.set_surface_override_material(0, _vello(DIR + "%s_%s.png" % [n, g], tinte.darkened(0.45)))
		for c in m.get_blend_shape_count():
			var clave := String((m.mesh as ArrayMesh).get_blend_shape_name(c))
			m.set_blend_shape_value(c, 0.15 * aspecto.volumen if clave == "labios" else float(clave == "cara%d" % aspecto.cara))
	(_mallas.ojos as MeshInstance3D).set_surface_override_material(0, _liso(DIR + "ojos_%d.png" % aspecto.ojos, 0.10))
	_mostrar()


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
	_esq.add_child(m)
	m.skeleton = NodePath("..")
	m.extra_cull_margin = 1.0
	_mallas[prefijo + id] = m
	var mat: Material = _pelo if prefijo == "pelo_" else Biblioteca.material(id)
	for s in m.mesh.get_surface_count():
		m.set_surface_override_material(s, mat)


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
		_vestir_malla(String(m.name), m)
	for i in _esq.get_bone_count():
		_hueso[_esq.get_bone_name(i)] = i
		_giros[_esq.get_bone_name(i)] = Vector3.ZERO
	for l: String in ["Left", "Right"]:
		var d := _reposo(l + "ForeArm").origin - _reposo(l + "Arm").origin
		var meta := BRAZO_CAIDO * Vector3(signf(d.x), 1, 1)
		_caido[l] = Quaternion(d.normalized(), meta.normalized())
	_relajar_manos()
	for p in 3:
		if puesto[p] != "":
			_poner_tela(puesto[p], _tela_puesta[p])
	_animar(1.0)


## La mano viene abierta, como la necesita el modelado. Aquí se juntan los dedos y se curvan, más hacia el meñique.
func _relajar_manos() -> void:
	_dedos.clear()
	for l: String in ["Left", "Right"]:
		var mano := _reposo(l + "Hand").origin
		var palma := (_reposo(l + "HandIndex1").origin - mano).cross(_reposo(l + "HandPinky1").origin - mano).normalized()
		palma *= signf((_reposo(l + "HandThumb3").origin - mano).dot(palma))
		var medio := (_reposo(l + "HandMiddle2").origin - _reposo(l + "HandMiddle1").origin).normalized()
		var curva := {Index = [0.12, 0.26, 0.16], Middle = [0.22, 0.34, 0.20], Ring = [0.30, 0.40, 0.24], Pinky = [0.34, 0.42, 0.26], Thumb = [0.10, 0.12, 0.16]}
		for d: String in curva:
			var eje := (_reposo(l + "Hand%s2" % d).origin - _reposo(l + "Hand%s1" % d).origin).normalized()
			var juntar := eje.signed_angle_to(medio, palma) * (0.38 if d == "Thumb" else 0.85)
			for k in 3:
				var giro := Basis(eje.cross(palma).normalized(), curva[d][k])
				if k == 0:
					giro = Basis(palma, juntar) * giro
				_dedos[l + "Hand%s%d" % [d, k + 1]] = giro
		# Mano más chica en ella; los dedos heredan la escala.
		_esq.set_bone_pose_scale(_hueso[l + "Hand"], Vector3.ONE * (0.92 if aspecto.genero == Aspecto.MUJER else 0.97))


func _reposo(hueso: String) -> Transform3D:
	return _esq.get_bone_global_rest(_hueso[hueso])


## Materiales que no son tela elegida por el jugador.
func _vestir_malla(n: String, m: MeshInstance3D) -> void:
	var g: String = Aspecto.GENEROS[aspecto.genero]
	for s in m.mesh.get_surface_count():
		var mat: Material
		match String(m.mesh.surface_get_material(s).resource_name):
			"piel":
				mat = _piel
			"pelo":
				mat = _pelo
			"pestana":
				mat = _vello(DIR + n + ".png", Color("#0b0808"))
			"malla":
				mat = _plano("malla", Color("#26232b"), 0.9)
			"camisa_int":
				mat = _plano("camisa_int", Color("#ece7df"), 0.8)
			"corbata":
				mat = _plano("corbata", Color("#2b2440"), 0.45)
			"boton":
				mat = _plano("boton", Color("#1c1716"), 0.3)
			"oro":
				mat = _plano("oro", Color("#e0ac4e"), 0.22, 0.9)
			"cuero":
				mat = _liso(DIR + (n + ".png" if n == "guantes" else "%s_%s.png" % [n, g]), 0.38)
			"lente":
				mat = _liso(DIR + n + ".png", 0.15, true)
		if mat:
			m.set_surface_override_material(s, mat)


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


static func tela(prenda: String, id: String, genero: int) -> ShaderMaterial:
	var clave := "%s/%s/%d" % [prenda, id, genero]
	if not _hechos.has(clave):
		var m := ShaderMaterial.new()
		m.shader = preload("res://src/sombras/tela.gdshader")
		m.set_shader_parameter("tela", load("res://assets/telas/%s.png" % id))
		m.set_shader_parameter("trama", load("res://assets/telas/%s_n.png" % id))
		m.set_shader_parameter("rugosidad", {"seda": 0.32, "lentejuelas": 0.26}.get(id, 0.88))
		m.set_shader_parameter("metal", 0.35 if id == "lentejuelas" else 0.0)
		m.set_shader_parameter("chispa", 1.2 if id == "lentejuelas" else 0.0)
		m.set_shader_parameter("brillo_borde", {"seda": 0.9, "lana": 0.7}.get(id, 0.25))
		var base := DIR + "%s_%s" % [COSTURAS.get(prenda, prenda), Aspecto.GENEROS[genero]]
		for par: Array in [["costura", "_s.png"], ["relieve", "_n.png"]]:
			if ResourceLoader.exists(base + par[1]):
				m.set_shader_parameter(par[0], load(base + par[1]))
				m.set_shader_parameter("con_" + par[0], true)
		_hechos[clave] = m
	return _hechos[clave]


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
	var ver := ["cabeza", "malla", "ojos", "pestana%d" % aspecto.pestanas, "ceja%d" % aspecto.cejas, "zapato%d" % aspecto.zapatos]
	ver.append_array(puesto)
	ver.append("guantes" if aspecto.guantes else "manos")
	if puesto[0] not in TAPA_BRAZOS:
		ver.append("brazos")
	if puesto[1] == "":
		ver.append("malla_pierna")
	if puesto[1] not in TAPA_PIERNAS:
		ver.append("piernas")
	if aspecto.zapatos == 1 and aspecto.genero == Aspecto.MUJER:
		ver.append("pies")
	if aspecto.lentes is String:
		ver.append("extra_" + aspecto.lentes)
	elif aspecto.lentes > 0:
		ver.append("lentes%d" % aspecto.lentes)
	if aspecto.aros:
		ver.append("aros")
	if aspecto.collar and puesto[2] != "bufanda":
		ver.append("collar")
	ver.append("pelo_" + aspecto.pelo)
	for n: String in _mallas:
		_mallas[n].visible = n in ver
	_pelo.set_shader_parameter("corte", {"sombrero": -0.075, "boina": -0.060}.get(puesto[2], 9.0))
	_pelo.set_shader_parameter("caida", {"sombrero": -0.12, "boina": -0.25}.get(puesto[2], 0.0))


## Pequeño rebote al estrenar una prenda.
func estrenar() -> void:
	_salto = 1.0


func _process(delta: float) -> void:
	_t += delta
	_salto = move_toward(_salto, 0.0, delta * 2.6)
	_animar(1.0 - exp(-8.0 * delta))
	var r := sin(_salto * PI) * 0.018
	_esq.scale = Vector3(1.0 + r, 1.0 - r, 1.0 + r)


func _animar(k: float) -> void:
	var g := {}
	for h: String in _giros:
		g[h] = Vector3.ZERO
	var alto := 0.0
	var resp := sin(_t * 1.7)
	var peso := sin(_t * 0.55)
	g.Spine1 = Vector3(resp * 0.008, 0, 0)
	g.LeftForeArm = Vector3(-0.16, 0, 0)
	g.RightForeArm = Vector3(-0.16, 0, 0)
	match pose:
		Pose.QUIETO:
			# Peso en una pierna, que cambia despacio.
			g.Hips = Vector3(0, 0, peso * 0.035)
			g.LeftUpLeg = Vector3(-0.05 * maxf(0.0, -peso), 0, -peso * 0.035)
			g.RightUpLeg = Vector3(-0.05 * maxf(0.0, peso), 0, -peso * 0.035)
			g.LeftLeg = Vector3(0.10 * maxf(0.0, -peso), 0, 0)
			g.RightLeg = Vector3(0.10 * maxf(0.0, peso), 0, 0)
			g.Spine1 += Vector3(0, 0, -peso * 0.05)
			g.Neck = Vector3(0, sin(_t * 0.43) * 0.10, peso * 0.02)
			g.Head = Vector3(resp * 0.008, sin(_t * 0.43) * 0.12, 0)
		Pose.CAMINAR:
			var f := _t * 5.6
			for l: String in ["Left", "Right"]:
				var s := sin(f if l == "Left" else f + PI)
				var c := cos(f if l == "Left" else f + PI)
				var signo := 1.0 if l == "Left" else -1.0
				# Un pie delante del otro, como en pasarela.
				g[l + "UpLeg"] = Vector3(-s * 0.40 - 0.05, 0, -signo * 0.065)
				g[l + "Leg"] = Vector3(0.08 + maxf(0.0, c) * 0.66, 0, 0)
				g[l + "Foot"] = Vector3(-maxf(0.0, s) * 0.16 + maxf(0.0, -s) * 0.26, 0, 0)
				g[l + "Arm"] = Vector3(s * 0.30, 0, signo * 0.03)
				g[l + "ForeArm"] = Vector3(-0.22 - maxf(0.0, -s) * 0.16, 0, 0)
			g.Hips = Vector3(0, sin(f) * 0.11, cos(f) * 0.055)
			g.Spine1 = Vector3(-0.02, -sin(f) * 0.10, -cos(f) * 0.04)
			g.Spine2 = Vector3(-0.02, -sin(f) * 0.10, -cos(f) * 0.03)
			g.Head = Vector3(0.02, sin(f) * 0.07, 0)
			alto = -0.030 + absf(cos(f)) * 0.024
		Pose.POSAR:
			g.Hips = Vector3(0, 0.20, 0.06)
			g.Spine1 = Vector3(-0.02, 0.05, -0.06)
			g.Spine2 = Vector3(-0.03, 0.05, -0.06 + resp * 0.01)
			g.LeftUpLeg = Vector3(-0.20, 0, 0.02)
			g.LeftLeg = Vector3(0.26, 0, 0)
			g.LeftFoot = Vector3(-0.06, 0, 0)
			g.RightUpLeg = Vector3(0.04, 0, -0.07)
			# Mano en la cadera.
			g.RightArm = Vector3(0.42, 0, -0.62)
			g.RightForeArm = Vector3(-0.35, 0, 1.30)
			g.LeftArm = Vector3(0.05, 0, 0.05)
			g.Neck = Vector3(0, -0.13, 0.03)
			g.Head = Vector3(-0.03, -0.16, 0.03)
		Pose.CELEBRAR:
			var b := sin(_t * 6.5)
			for l: String in ["Left", "Right"]:
				var signo := 1.0 if l == "Left" else -1.0
				g[l + "Arm"] = Vector3(-0.55, 0, signo * 0.75)
				g[l + "ForeArm"] = Vector3(-1.55 + b * 0.10 * signo, 0, 0)
			g.Spine2 = Vector3(-0.04, 0, b * 0.04)
			g.Hips = Vector3(0, 0, -b * 0.035)
			g.LeftUpLeg = Vector3(0, 0, b * 0.035)
			g.RightUpLeg = Vector3(0, 0, b * 0.035)
			g.Head = Vector3(-0.06, 0, b * 0.05)
		Pose.PENA:
			g.Spine = Vector3(0.05, 0, 0)
			g.Spine1 = Vector3(0.07 + resp * 0.01, 0, 0)
			g.Spine2 = Vector3(0.08, 0, 0)
			g.Neck = Vector3(0.18, 0, 0)
			g.Head = Vector3(0.20, sin(_t * 1.3) * 0.12, 0)
			g.LeftArm = Vector3(-0.10, 0, 0)
			g.RightArm = Vector3(-0.10, 0, 0)
	# La falda no tiene física: pasos más cortos para que la pierna no la atraviese.
	if puesto[1] == "falda":
		for h: String in ["LeftUpLeg", "RightUpLeg", "LeftLeg", "RightLeg"]:
			g[h] *= 0.25
	# Las palmas miran hacia el cuerpo; el giro se reparte para no retorcer la manga.
	for l: String in ["Left", "Right"]:
		var lado := -1.0 if l == "Left" else 1.0
		g[l + "Arm"] += Vector3(0, lado * 0.16, 0)
		g[l + "ForeArm"] += Vector3(0, lado * 0.05, 0)
		g[l + "Hand"] += Vector3(0, lado * 0.20, 0)
	for h: String in _giros:
		_giros[h] = (_giros[h] as Vector3).lerp(g[h], k)
		var i: int = _hueso[h]
		var rep := _esq.get_bone_global_rest(i).basis.orthonormalized()
		var p := _esq.get_bone_parent(i)
		var base := _esq.get_bone_global_rest(p).basis.orthonormalized() if p >= 0 else Basis.IDENTITY
		var giro: Basis = _dedos.get(h, Basis.from_euler(_giros[h]))
		for l: String in _caido:
			var q := Basis(_caido[l] as Quaternion)
			if h == l + "Arm":
				giro = giro * q
			elif h == l + "ForeArm" or h == l + "Hand":
				giro = q.inverse() * giro * q
		_esq.set_bone_pose_rotation(i, (base.inverse() * giro * rep).get_rotation_quaternion())
	_esq.position.y = lerpf(_esq.position.y, alto, k)


## Alto de los ojos, para encuadrar la cara.
func alto_cara() -> float:
	return _reposo("Head").origin.y + 0.075
