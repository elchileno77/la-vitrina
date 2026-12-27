extends SceneTree
## Mide la caminata: el pie apoyado no resbala, nada atraviesa el piso, y rodilla y cadera se mueven como en una persona.
## Uso: godot --headless --path . -s tests/test_caminata.gd

const Persona = preload("res://src/vistas/persona.gd")
const Aspecto = preload("res://src/nucleo/aspecto.gd")
var fallas := 0


func ok(v: bool, que: String) -> void:
	if not v:
		fallas += 1
		printerr("FALLA: ", que)


func _initialize() -> void:
	await process_frame  # Sin la escena activa, los huesos no se actualizan.
	load("res://src/biblioteca.gd").leer()
	for g in 1:
		for ropa: String in ["", "falda", "gala", "vestido", "sirena", "alfombra", "baile", "tacos"]:
			_medir(g, ropa)
	_gorros()
	print("Caminata: OK" if fallas == 0 else "Caminata: %d fallas" % fallas)
	quit(1 if fallas else 0)


func _medir(g: int, ropa: String) -> void:
	var a: Dictionary = Aspecto.iniciales()[0]
	a.genero = g
	a.zapatos = 2 if ropa == "tacos" else 1
	a = Aspecto.sanar(a, 0)
	var p := Persona.new(a)
	root.add_child(p)
	var falda := ropa not in ["", "tacos"]
	if falda:
		p.vestir(1 if ropa == "falda" else 0, ropa)
	var largo: float = p._faldon().get("paso", 1.0)
	p.pose = Persona.Pose.CAMINAR
	var quien := "%s%s" % [Aspecto.GENEROS[g], " con " + ropa if ropa else ""]
	var resbala := 0.0
	var hondo := 1.0
	var rodilla := [999.0, -999.0]
	var muslo := [999.0, -999.0]
	var cabeza := 0.0
	var salto := 0.0
	var antes := {}
	var donde := 0.0
	const N := 1100
	p.avance = 0.0
	p._animar(1.0)  # Termina la mezcla desde la pose quieta: se mide la marcha, no el arranque.
	for i in N:
		p.avance = 5.5 * i / N
		p._animar(1.0 / 60.0)
		var e: Skeleton3D = p._esq
		e.force_update_all_bone_transforms()
		for l: String in ["Left", "Right"]:
			# Punto de la suela bajo la bola del pie, donde se apoya.
			var dedo: Vector3 = p._reposo(l + "ToeBase").origin
			var bola: Vector3 = e.position + e.get_bone_global_pose(p._hueso[l + "Foot"]) * (p._reposo(l + "Foot").affine_inverse() * Vector3(dedo.x, -p._taco, dedo.z)) + Vector3(0, 0, p.avance)
			var cad: Vector3 = e.get_bone_global_pose(p._hueso[l + "UpLeg"]).origin
			var rod: Vector3 = e.get_bone_global_pose(p._hueso[l + "Leg"]).origin
			var tob: Vector3 = e.get_bone_global_pose(p._hueso[l + "Foot"]).origin
			var c := fposmod(p.avance / (Persona.ZANCADA * largo) + 0.30 + (0.0 if l == "Left" else 0.5), 1.0)
			hondo = minf(hondo, bola.y)
			if antes.has(l):
				salto = maxf(salto, bola.distance_to(antes[l][0]))
				if c > 0.13 and c < 0.60 and antes[l][1] > 0.13 and antes[l][1] < 0.60:
					if absf(bola.z - antes[l][0].z) / (5.5 / N) > resbala:
						donde = c
					resbala = maxf(resbala, absf(bola.z - antes[l][0].z) / (5.5 / N))
			antes[l] = [bola, c]
			var ang := rad_to_deg((rod - cad).angle_to(tob - rod))
			rodilla = [minf(rodilla[0], ang), maxf(rodilla[1], ang)]
			var flex := rad_to_deg(atan2((rod - cad).z, -(rod - cad).y))
			muslo = [minf(muslo[0], flex), maxf(muslo[1], flex)]
		var q := e.get_bone_global_pose(p._hueso.Head).basis.orthonormalized() * p._reposo("Head").basis.orthonormalized().inverse()
		cabeza = maxf(cabeza, rad_to_deg(q.get_rotation_quaternion().get_angle()))
	print("%s: resbala %.1f %% del avance (en %.2f del ciclo), suela a %.3f m como mínimo, rodilla %.0f a %.0f°, muslo %.0f a %.0f°, cabeza %.1f°, mayor salto %.3f m" % [quien, resbala * 100.0, donde, hondo, rodilla[0], rodilla[1], muslo[0], muslo[1], cabeza, salto])
	ok(resbala < 0.06, "%s: el pie apoyado resbala" % quien)
	ok(hondo > -0.008, "%s: el pie se hunde" % quien)
	ok(cabeza < 5.0, "%s: la cabeza se mueve" % quien)
	ok(salto < 0.05, "%s: el pie salta" % quien)
	if not falda:
		ok(rodilla[0] < 14.0 and rodilla[1] > 45.0 and rodilla[1] < 75.0, "%s: rodilla fuera de lo normal" % quien)
		ok(muslo[1] > 18.0 and muslo[1] < 38.0 and muslo[0] < -5.0 and muslo[0] > -25.0, "%s: cadera fuera de lo normal" % quien)
	p.free()


## Con gorro solo se esconde el pelo de arriba: por la oreja y la nuca tiene que seguir saliendo.
func _gorros() -> void:
	var p := Persona.new(Aspecto.iniciales()[0])
	root.add_child(p)
	for gorro: String in ["sombrero", "boina"]:
		p.vestir(2, gorro)
		for pelo: String in Aspecto.pelos[0]:
			var a: Dictionary = p.aspecto.duplicate()
			a.pelo = pelo
			p.arreglar(a)
			p._mostrar()
			var corte: float = p._pelo.get_shader_parameter("corte")
			var caida: float = p._pelo.get_shader_parameter("caida")
			var s: Array = p._mallas["pelo_" + pelo].mesh.surface_get_arrays(0)
			var alto := -9.0
			for uv: Vector2 in s[Mesh.ARRAY_TEX_UV2]:
				var atras := 1.0 - uv.y
				ok(absf(atras) < 0.45, "%s: el fondo del pelo está en metros" % pelo)
				if absf(atras) >= 0.45:
					break
				if uv.x <= corte + caida * atras:
					alto = maxf(alto, uv.x)
			ok(alto > -0.13, "%s con %s: el pelo empieza %.2f m bajo la coronilla" % [pelo, gorro, -alto])
	p.free()
