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
	amb.background_color = Color("#25152f")
	amb.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	amb.ambient_light_color = Color("#d3c8da")
	amb.ambient_light_energy = 0.55
	amb.tonemap_mode = Environment.TONE_MAPPER_AGX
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


func _de_gala(si: bool) -> void:
	_sala.visible = not si
	_telon.visible = si
	for c in _contornos:
		c.visible = si


func poner(aspecto: Dictionary, piezas: Array = []) -> void:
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
	_suave.position = Vector3(0.95, 2.15, 1.9)  # De lado y desde arriba, como en un estudio: le da volumen a la cara.
	_suave.light_energy = 0.76 if espejo else 0.0
	_sol.light_energy = 0.22 if espejo else 0.37
	_foco.light_energy = 0.12 if espejo else 0.20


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


func encuadrar(lugar: Vector3, mira: Vector3, ya := false, lente := 35.0) -> void:
	_lente = lente
	_lugar = lugar
	_mira = mira
	if ya:
		# Sin esto la cámara sigue mirando a la pantalla anterior y corta la cabeza.
		_mira_actual = mira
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
var _mira_actual := Vector3(0, 0.4, 0)
func _process(delta: float) -> void:
	var k := 1.0 - exp(-3.2 * delta)
	_mira_actual = _mira_actual.lerp(_mira, k)
	camara.position = camara.position.lerp(_lugar, k)
	camara.fov = lerpf(camara.fov, _lente, 1.0 - exp(-5.0 * delta))
	if not camara.position.is_equal_approx(_mira_actual):
		camara.look_at(_mira_actual)
	if persona:
		_foco.position = persona.position + Vector3(0, 4.6, 2.1)
