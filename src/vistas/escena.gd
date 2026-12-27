extends Node3D
## Sala 3D: vitrina, pasarela, público y cámara.

const Persona = preload("persona.gd")
var camara := Camera3D.new()
var persona: Persona
var _extras: Array[Persona] = []
var _mira := Vector3(0, 0.4, 0)
var _lente := 35.0  ## Apertura de la cámara, en grados.
var _lugar := Vector3(0, 1.0, 7.9)
var _papel := CPUParticles3D.new()
var _foco := SpotLight3D.new()
var _sol := DirectionalLight3D.new()
var _suave := OmniLight3D.new()  ## Luz de espejo del camarín.
var _sala: Node3D
var _telon := MeshInstance3D.new()  ## Fondo propio de la portada.
var _contornos: Array[OmniLight3D] = []


func _init() -> void:
	var sala: Node3D = (load("res://assets/modelos/escenario.glb") as PackedScene).instantiate()
	_sala = sala
	add_child(sala)
	# Solo las personas dan sombra: la sala se la daría a sí misma, con rayas.
	for m: MeshInstance3D in sala.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var amb := Environment.new()
	amb.background_mode = Environment.BG_COLOR
	amb.background_color = Color("#0c0612")
	amb.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	amb.ambient_light_color = Color("#d3c8da")
	amb.ambient_light_energy = 0.42
	amb.tonemap_mode = Environment.TONE_MAPPER_AGX
	# Color de cine: más contraste, y las ampolletas y los brillos de las telas resplandecen.
	amb.adjustment_enabled = true
	amb.adjustment_contrast = 1.05
	amb.adjustment_saturation = 1.16
	amb.tonemap_exposure = 0.86
	amb.glow_enabled = true
	amb.glow_intensity = 0.55
	amb.glow_bloom = 0.02
	amb.glow_hdr_threshold = 0.95
	amb.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var mundo := WorldEnvironment.new()
	mundo.environment = amb
	add_child(mundo)
	var sol := _sol
	sol.rotation = Vector3(-0.80, 0.50, 0)
	sol.light_color = Color("#fff0dc")
	sol.light_energy = 0.37
	sol.shadow_enabled = true
	sol.shadow_normal_bias = 3.0
	sol.shadow_bias = 0.14
	sol.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sol.directional_shadow_max_distance = 14.0
	add_child(sol)
	_foco.spot_range = 9.0
	_foco.spot_angle = 24.0
	_foco.light_energy = 0.20
	_foco.light_color = Color("#ffd9e6")
	_foco.rotation.x = -1.15
	add_child(_foco)
	_suave.light_color = Color("#fff1e4")
	_suave.light_energy = 0.0
	_suave.omni_range = 5.0
	_suave.omni_attenuation = 0.6
	add_child(_suave)
	_destello.light_energy = 0.0
	_destello.omni_range = 7.0
	_destello.light_color = Color("#eef3ff")
	add_child(_destello)
	camara.fov = 35.0
	add_child(camara)
	_lustrar(amb)
	_ambientar()
	var pano := QuadMesh.new()
	pano.size = Vector2(5.0, 4.6)
	var tinte := ShaderMaterial.new()
	tinte.shader = preload("res://src/sombras/telon.gdshader")
	_telon.mesh = pano
	_telon.material_override = tinte
	_telon.position = Vector3(0, 1.55, -1.7)
	_telon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_telon.visible = false
	add_child(_telon)
	for x: float in [-1.5, 1.5]:  # Desde atrás: dibujan el borde del pelo y los hombros.
		var c := OmniLight3D.new()
		c.position = Vector3(x, 2.5, -1.2)
		c.light_color = Color("#ffc98f")
		c.light_energy = 1.5
		c.omni_range = 3.4
		c.visible = false
		_contornos.append(c)
		add_child(c)
	_papel.emitting = false
	_papel.one_shot = true
	_papel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_papel.amount = 110
	_papel.lifetime = 3.2
	_papel.explosiveness = 0.75
	_papel.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_papel.emission_box_extents = Vector3(1.1, 0.1, 0.8)
	_papel.direction = Vector3.DOWN
	_papel.gravity = Vector3(0, -0.9, 0)
	_papel.initial_velocity_max = 0.6
	_papel.angular_velocity_max = 260.0
	_papel.angle_max = 360.0
	var hoja := QuadMesh.new()
	hoja.size = Vector2(0.05, 0.03)
	var tinta := StandardMaterial3D.new()
	tinta.vertex_color_use_as_albedo = true
	tinta.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	tinta.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hoja.material = tinta
	_papel.mesh = hoja
	var tonos := Gradient.new()
	tonos.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	tonos.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75])
	tonos.colors = PackedColorArray([Color("#ffcf4a"), Color("#ff5f8f"), Color("#6fd6c5"), Color("#ffffff")])
	_papel.color_initial_ramp = tonos
	add_child(_papel)


var _espejo := SubViewport.new()
var _bajo := Camera3D.new()  ## Mira desde debajo del piso: lo que ve es el reflejo.
var _haces := Node3D.new()
var _gente := MultiMeshInstance3D.new()
var _pared: Array = []  ## La sala, su cara de muro y el material que la esconde.
const PISO := -0.008


## Pasarela con reflejo. Se dibuja a menos de la mitad del tamaño: basta para un piso encerado.
func _lustrar(amb: Environment) -> void:
	_espejo.size = Vector2i(288, 512)
	_espejo.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_espejo.positional_shadow_atlas_size = 0
	add_child(_espejo)
	_espejo.add_child(_bajo)
	var sin := amb.duplicate() as Environment
	sin.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	sin.glow_enabled = false
	sin.adjustment_enabled = false
	_bajo.environment = sin
	_bajo.cull_mask = 1
	for m: MeshInstance3D in _sala.find_children("sala*", "MeshInstance3D", true, false):
		m.layers = 2
		for s in m.mesh.get_surface_count():
			var era := m.mesh.surface_get_material(s) as BaseMaterial3D
			if era.resource_name in ["pasarela", "piso"]:
				var tinta := ShaderMaterial.new()
				tinta.shader = preload("res://src/sombras/piso.gdshader")
				tinta.set_shader_parameter("color", era.albedo_color)
				tinta.set_shader_parameter("espejo", _espejo.get_texture())
				tinta.set_shader_parameter("refleja", 1.0 if era.resource_name == "pasarela" else 0.6)
				m.set_surface_override_material(s, tinta)
			elif era.resource_name == "pared":
				var nada := StandardMaterial3D.new()
				nada.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				nada.albedo_color = Color(0, 0, 0, 0)
				_pared = [m, s, nada]


## Haces de los focos y público en penumbra, en filas a cada lado de la pasarela.
func _ambientar() -> void:
	for q: Array in [[-1.9, 0.30, "#ffb7a0"], [1.9, -0.30, "#d7a8ff"], [-0.75, 0.10, "#ffe2bd"], [0.75, -0.10, "#ffe2bd"]]:
		var cono := CylinderMesh.new()
		cono.top_radius = 0.05
		cono.bottom_radius = 0.80
		cono.height = 5.0
		cono.cap_top = false
		cono.cap_bottom = false
		cono.radial_segments = 32
		var luz := ShaderMaterial.new()
		luz.shader = preload("res://src/sombras/haz.gdshader")
		luz.set_shader_parameter("color", Color(q[2]))
		cono.material = luz
		var haz := MeshInstance3D.new()
		haz.mesh = cono
		haz.layers = 2
		haz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		haz.position = Vector3(q[0], 2.35, -1.3)
		haz.rotation = Vector3(-0.12, 0, q[1])
		_haces.add_child(haz)
	add_child(_haces)
	var figura := SurfaceTool.new()
	# Silueta torneada: caderas, cintura, hombros, cuello y cabeza con pelo.
	figura.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corte := [[0.0, 0.17, 0.15], [0.25, 0.15, 0.11], [0.45, 0.175, 0.115], [0.62, 0.205, 0.10], [0.70, 0.185, 0.085], [0.745, 0.10, 0.065], [0.77, 0.050, 0.050], [0.83, 0.045, 0.048], [0.865, 0.068, 0.078], [0.93, 0.088, 0.105], [1.00, 0.086, 0.105], [1.05, 0.060, 0.075], [1.075, 0.0, 0.0]]
	const LADOS := 12
	for q: Array in corte:
		for k in LADOS:
			var w := TAU * k / LADOS
			figura.add_vertex(Vector3(cos(w) * q[1], q[0], sin(w) * q[2]))
	for f in corte.size() - 1:
		for k in LADOS:
			var a0 := f * LADOS + k
			var b0 := f * LADOS + (k + 1) % LADOS
			for x: int in [a0, b0, a0 + LADOS, b0, b0 + LADOS, a0 + LADOS]:
				figura.add_index(x)
	figura.generate_normals()
	var ropa := ShaderMaterial.new()
	ropa.shader = preload("res://src/sombras/publico.gdshader")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = figura.commit()
	mm.instance_count = 84
	var az := RandomNumberGenerator.new()
	az.seed = 21
	for i in mm.instance_count:
		var lado := -1.0 if i % 2 else 1.0
		var fila := i / 2 % 3
		var x := lado * (2.05 + 0.55 * fila + az.randf_range(-0.05, 0.05))
		var z := -0.6 + (i / 6) * 0.60 + az.randf_range(-0.08, 0.08) + 0.25 * fila
		var talla := az.randf_range(0.92, 1.08)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, az.randf_range(-0.4, 0.4) - lado * PI / 2).scaled(Vector3(talla * az.randf_range(0.9, 1.1), talla, talla)), Vector3(x, -0.27 + 0.14 * fila, z)))
		mm.set_instance_color(i, Color.from_hsv(az.randf(), 0.6, 0.9))
	_gente.multimesh = mm
	_gente.material_override = ropa
	_gente.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gente.layers = 2
	add_child(_gente)
	for m: MeshInstance3D in _sala.find_children("publico*", "MeshInstance3D", true, false):
		m.visible = false  # Los bustos de costura dejan su lugar a la gente.


## Pone la cámara del reflejo y saca del medio lo que taparía a la modelo.
func _reflejar() -> void:
	var va := _sala.visible and _suave_camarin == false
	_haces.visible = va
	_gente.visible = va
	_espejo.render_target_update_mode = SubViewport.UPDATE_ALWAYS if va else SubViewport.UPDATE_DISABLED
	if not va:
		return
	var b := camara.global_basis
	var voltea := func(d: Vector3) -> Vector3: return Vector3(d.x, -d.y, d.z)
	var o := camara.global_position
	_bajo.global_transform = Transform3D(Basis(voltea.call(b.x), -voltea.call(b.y), voltea.call(b.z)), Vector3(o.x, 2.0 * PISO - o.y, o.z))
	_bajo.fov = camara.fov
	_bajo.near = camara.near
	_bajo.keep_aspect = camara.keep_aspect
	var t := get_viewport().get_visible_rect().size
	var quiere := Vector2i((t * 512.0 / maxf(t.y, 1.0)).round())
	if _espejo.size != quiere:
		_espejo.size = quiere
	if persona:
		(_gente.material_override as ShaderMaterial).set_shader_parameter("modelo", persona.position)
	var detras := libre and o.z < -1.5
	for n: String in ["cortinas*", "marco*", "rollos*"]:
		for m: MeshInstance3D in _sala.find_children(n, "MeshInstance3D", true, false):
			m.visible = not detras
	if _pared:
		(_pared[0] as MeshInstance3D).set_surface_override_material(_pared[1], _pared[2] if detras else null)


var _suave_camarin := false


func _de_gala(si: bool) -> void:
	_sala.visible = not si
	_telon.visible = si
	for c in _contornos:
		c.visible = si
		c.light_energy = 1.5


func poner(aspecto: Dictionary, piezas: Array = []) -> void:
	soltar_camara()
	_de_gala(false)
	_iluminar(false)
	for m in _extras:
		m.queue_free()
	_extras.clear()
	if persona:
		persona.queue_free()
	persona = Persona.new(aspecto)
	add_child(persona)
	if not piezas.is_empty():
		persona.vestir_todo(piezas)


## Portada: tres modelos de gala. Los atuendos ganados toman su lugar, del centro hacia los lados.
func portada(modelos: Array, guardados: Array) -> void:
	var muestra: Array = [[0, [["alfombra", "saten"], ["", ""], ["", ""]]], [1, [["sirena", "terciopelo"], ["", ""], ["", ""]]], [2, [["gala", "lentejuelas"], ["", ""], ["", ""]]]]
	for i in guardados.size():
		var libre: int = muestra[i][0]
		for k in range(i + 1, 3):
			if muestra[k][0] == int(guardados[i][0]):
				muestra[k][0] = libre  # Que no salga dos veces la misma modelo.
		muestra[i] = guardados[i]
	poner(modelos[int(muestra[0][0])], muestra[0][1])
	_de_gala(true)
	persona.position = Vector3(0, 0, 0.55)
	persona.rotation.y = 0.10
	persona.pose = Persona.Pose.POSAR
	for i in [1, 2]:
		var lado := -1.0 if i == 1 else 1.0
		var otra := Persona.new(modelos[int(muestra[i][0])], 1.7 * i)
		add_child(otra)
		otra.vestir_todo(muestra[i][1])
		otra.position = Vector3(0.46 * lado, 0, -0.05)
		otra.rotation.y = -0.30 * lado
		otra.pose = Persona.Pose.POSAR
		_extras.append(otra)
	_suave.position = Vector3(1.3, 2.5, 3.0)
	_suave.light_energy = 0.62
	_sol.light_energy = 0.26
	encuadrar(Vector3(0, 1.50, 6.7), Vector3(0, 1.36, 0.3), true, 22.5)


func taller(ya := true) -> void:
	persona.position = Vector3.ZERO
	persona.rotation.y = 0.0
	encuadrar(Vector3(0, 1.0, 7.9), Vector3(0, 0.20, 0), ya)


## Encargo: de la cadera a la cabeza, en la mitad de arriba que deja libre el panel.
func encargo() -> void:
	persona.position = Vector3.ZERO
	persona.rotation.y = 0.12
	persona.pose = Persona.Pose.POSAR
	encuadrar(Vector3(0, 1.30, 6.6), Vector3(0.02, 0.98, 0), true, 23.5)


func _iluminar(espejo: bool) -> void:
	_suave_camarin = espejo
	# Retrato: luz principal de lado y desde arriba, relleno del ambiente y dos luces atrás que separan el pelo del fondo.
	_suave.position = Vector3(1.05, 2.35, 1.75)
	_suave.light_energy = 0.98 if espejo else 0.0
	_sol.light_energy = 0.16 if espejo else 0.40
	_foco.light_energy = 0.10 if espejo else 0.26
	if espejo:
		for c in _contornos:
			c.visible = true
			c.light_energy = 0.8


## Camarín: zona 0 cara, 1 zapatos, 3 cuerpo entero, 2 manos. El rostro siempre queda en el cuadro.
func camarin(zona: int) -> void:
	var y := persona.alto_cara()
	persona.position = Vector3.ZERO
	_iluminar(true)
	match zona:
		0:
			# Como en un retrato de verdad: lejos y con zoom. De cerca el lente agranda la nariz.
			encuadrar(Vector3(0, y - 0.02, 2.65), Vector3(0, y - 0.155, 0), false, 19.6)
		3:
			encuadrar(Vector3(0, 1.0, 7.9), Vector3(0, 0.20, 0))
		1:
			encuadrar(Vector3(0.9, 0.95, 6.2), Vector3(0, 0.34, 0))
		2:
			encuadrar(Vector3(0.3, y - 0.78, 4.3), Vector3(0, y - 0.90, 0))


## Lupa para vestirla: agranda la zona que el jugador elija sin mover la cámara de su lugar.
var lupa := 1.0
var _corrido := Vector2.ZERO  ## Cuánto se corre el encuadre, en metros sobre el plano de la modelo.
var _lupa_va := 1.0
var _corrido_va := Vector2.ZERO


func _media_altura(aumento: float) -> float:
	return camara.position.distance_to(Vector3(0, camara.position.y, 0)) * tan(deg_to_rad(_lente * 0.5)) / aumento


## Acerca `k` veces dejando quieto el punto `donde` de la pantalla (de 0 a 1).
func ampliar(k: float, donde: Vector2) -> void:
	var antes := _media_altura(_lupa_va)
	_lupa_va = clampf(_lupa_va * k, 1.0, 9.0)
	_correr((antes - _media_altura(_lupa_va)) * _en_plano(donde - Vector2(0.5, 0.5)))


## Corre el encuadre: `cuanto` es la fracción de pantalla que se movieron los dedos.
func correr_lupa(cuanto: Vector2) -> void:
	_correr(-_media_altura(_lupa_va) * _en_plano(cuanto))


func _en_plano(p: Vector2) -> Vector2:
	var t := get_viewport().get_visible_rect().size
	return Vector2(p.x * t.x / maxf(t.y, 1.0), -p.y) * 2.0


func _correr(d: Vector2) -> void:
	var libre_y := _media_altura(1.0) - _media_altura(_lupa_va)
	var t := get_viewport().get_visible_rect().size
	# De lado llega hasta las manos: más allá solo hay fondo y se pierde a la modelo.
	var libre_x := minf(libre_y * t.x / maxf(t.y, 1.0), 0.34)
	_corrido_va = (_corrido_va + d).clamp(-Vector2(libre_x, libre_y), Vector2(libre_x, libre_y))


func soltar_lupa() -> void:
	_lupa_va = 1.0
	_corrido_va = Vector2.ZERO


func _mirar_con_lupa(delta: float) -> void:
	var k := 1.0 - exp(-14.0 * delta)
	lupa = lerpf(lupa, _lupa_va, k)
	_corrido = _corrido.lerp(_corrido_va, k)
	camara.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(_fov * 0.5)) / lupa))
	camara.h_offset = _corrido.x
	camara.v_offset = _corrido.y


## Cámara en manos del jugador: da la vuelta completa alrededor de la modelo y la sigue mientras camina.
var libre := false
var _rumbo := 0.0    ## Hacia dónde está la cámara; 0 = de frente.
var _alza := 0.12    ## Cuánto mira desde arriba.
var _lejos := 4.2    ## Metros hasta la modelo.
var _orbita := Vector3(0.0, 0.12, 4.2)  ## Lo mismo, ya suavizado.


func tomar_camara() -> void:
	if libre:
		return
	libre = true
	soltar_lupa()
	lupa = 1.0
	_corrido = Vector2.ZERO
	camara.h_offset = 0.0
	camara.v_offset = 0.0
	_alrededor(true)
	# Parte de donde está la cámara, para que no salte.
	var d := camara.position - persona.position
	_rumbo = atan2(d.x, d.z)
	_lejos = clampf(Vector2(d.x, d.z).length() * tan(deg_to_rad(camara.fov * 0.5)) / tan(deg_to_rad(17.5)), 1.3, 7.5)
	_alza = clampf(atan2(d.y - 1.0, _lejos), -0.12, 0.9)
	_orbita = Vector3(_rumbo, _alza, _lejos)
	_lente = 35.0
	camara.fov = 35.0
	camara.near = 0.05


func mover_camara(giro: float, alza: float) -> void:
	_rumbo -= giro
	_alza = clampf(_alza + alza, -0.12, 0.9)


func acercar(k: float) -> void:
	_lejos = clampf(_lejos * k, 1.3, 7.5)


func soltar_camara() -> void:
	libre = false
	_alrededor(false)


var _luces: MultiMeshInstance3D


## Con la cámara libre se ve toda la sala, con luces de ciudad alrededor.
func _alrededor(si: bool) -> void:
	if si and _luces == null:
		var az := RandomNumberGenerator.new()
		az.seed = 7
		var punto := QuadMesh.new()
		punto.size = Vector2.ONE
		var tinta := ShaderMaterial.new()
		tinta.shader = preload("res://src/sombras/luces.gdshader")
		punto.material = tinta
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = punto
		mm.instance_count = 150
		for i in 150:
			var a := az.randf() * TAU
			var r := az.randf_range(7.5, 10.0)
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * az.randf_range(0.10, 0.42)), Vector3(sin(a) * r, az.randf_range(0.0, 4.6), 3.0 + cos(a) * r)))
			mm.set_instance_color(i, [Color("#ffc36b"), Color("#ff8fa8"), Color("#ffe6c0"), Color("#b98cff")][i % 4] * az.randf_range(0.25, 0.75))
		_luces = MultiMeshInstance3D.new()
		_luces.multimesh = mm
		_luces.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_luces)
	if _luces:
		_luces.visible = si
	_suave.light_energy = 0.0


func _orbitar(delta: float) -> void:
	_orbita = _orbita.lerp(Vector3(_rumbo, _alza, _lejos), 1.0 - exp(-14.0 * delta))
	# De cerca mira la cara; de lejos, el cuerpo entero.
	var alto := lerpf(persona.alto_cara() - 0.10, 0.98, smoothstep(1.9, 4.2, _orbita.z))
	var mira := persona.position + Vector3(0, alto, 0)
	var d := Vector3(sin(_orbita.x) * cos(_orbita.y), sin(_orbita.y), cos(_orbita.x) * cos(_orbita.y)) * _orbita.z
	camara.position = mira + d
	camara.position.y = maxf(camara.position.y, 0.22)
	camara.look_at(mira)
	# La luz de retrato va con la cámara: de espalda también se ve el vestido.
	_suave.position = camara.position + camara.basis.x * 0.9 + Vector3(0, 0.9, 0)
	_suave.light_energy = 0.42


func encuadrar(lugar: Vector3, mira: Vector3, ya := false, lente := 35.0) -> void:
	if libre:
		return
	# Un encuadre nuevo parte sin lupa; repetir el mismo, como al cambiar de prenda, la conserva.
	if not (lugar.is_equal_approx(_lugar) and mira.is_equal_approx(_mira)):
		soltar_lupa()
	_lente = lente
	_lugar = lugar
	_mira = mira
	if ya:
		# Sin esto la cámara sigue mirando a la pantalla anterior y corta la cabeza.
		_mira_actual = mira
		_fov = lente
		camara.fov = lente
		camara.position = lugar
		camara.look_at_from_position(lugar, mira)


func papelitos() -> void:
	_papel.position = persona.position + Vector3(0, 3.0, 0.3)
	_papel.restart()
	_papel.emitting = true


## Destello de los fotógrafos: suave y espaciado, para que no moleste a la vista.
func flash() -> void:
	_destello.position = persona.position + Vector3([-1.6, 1.4, 0.4][_disparos % 3], 1.7, 2.8)
	_disparos += 1
	var t := create_tween()
	t.tween_property(_destello, "light_energy", 0.35, 0.05)
	t.tween_property(_destello, "light_energy", 0.0, 0.26)


var _destello := OmniLight3D.new()
var _disparos := 0
var _fov := 35.0  ## Apertura sin lupa.
var _mira_actual := Vector3(0, 0.4, 0)
func _process(delta: float) -> void:
	_mover(delta)
	if not libre:
		_mirar_con_lupa(delta)
	_reflejar()


func _mover(delta: float) -> void:
	if libre and persona:
		_orbitar(delta)
		_foco.position = persona.position + Vector3(0, 4.6, 2.1)
		return
	var k := 1.0 - exp(-3.2 * delta)
	_mira_actual = _mira_actual.lerp(_mira, k)
	camara.position = camara.position.lerp(_lugar, k)
	_fov = lerpf(_fov, _lente, 1.0 - exp(-5.0 * delta))
	if not camara.position.is_equal_approx(_mira_actual):
		camara.look_at(_mira_actual)
	if persona:
		_foco.position = persona.position + Vector3(0, 4.6, 2.1)
