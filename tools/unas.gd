extends SceneTree
## Hace la malla de las uñas: una lámina curva con punta almendrada sobre cada dedo, donde la piel trae la suya dibujada.
## Se corre de nuevo solo si cambia el modelo: godot --headless --path . -s tools/unas.gd


const Persona := preload("res://src/vistas/persona.gd")


func _initialize() -> void:
	_hacer.call_deferred()


func _hacer() -> void:
	var quien := Persona.new(load("res://src/nucleo/aspecto.gd").iniciales()[0])
	root.add_child(quien)
	await process_frame
	var manos: MeshInstance3D = quien._mallas.manos
	var foto := (load(quien.DIR + "detalle_mujer.png") as Texture2D).get_image()
	if foto.is_compressed():
		foto.decompress()
	var tam := Vector2(foto.get_size())
	var dedos := {}
	for s in manos.mesh.get_surface_count():
		var a: Array = manos.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var tri: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var hs: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var c := hs.size() / v.size()
		for t in range(0, tri.size(), 3):
			var i := tri[t]
			var mejor := 0
			for k in c:
				if ws[i * c + k] > ws[i * c + mejor]:
					mejor = k
			var h := quien._nombre_hueso(manos, hs[i * c + mejor])
			if not (h.ends_with("3") or h.ends_with("2")):
				continue
			var dedo := h.left(-1) + "3"
			if not dedos.has(dedo):
				dedos[dedo] = [[], Vector3.ZERO, 0, [], []]
			for k in 3:
				dedos[dedo][4].append(v[tri[t + k]])
			if h != dedo:
				continue
			dedos[h][2] = hs[i * c + mejor]
			for k in 3:
				dedos[h][3].append(v[tri[t + k]])
			for q: Vector3 in [Vector3(0.34, 0.33, 0.33), Vector3(0.7, 0.15, 0.15), Vector3(0.15, 0.7, 0.15), Vector3(0.15, 0.15, 0.7), Vector3(0.45, 0.45, 0.1), Vector3(0.1, 0.45, 0.45), Vector3(0.45, 0.1, 0.45)]:
				var u := (uv[i] * q.x + uv[tri[t + 1]] * q.y + uv[tri[t + 2]] * q.z) * tam
				if foto.get_pixel(clampi(int(u.x), 0, int(tam.x) - 1), clampi(int(u.y), 0, int(tam.y) - 1)).r > 0.35:
					dedos[h][0].append(v[i] * q.x + v[tri[t + 1]] * q.y + v[tri[t + 2]] * q.z)
					dedos[h][1] += nor[i] * q.x + nor[tri[t + 1]] * q.y + nor[tri[t + 2]] * q.z
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	for h: String in dedos:
		var puntos: Array = dedos[h][0]
		if puntos.is_empty():
			continue
		var nudo := quien._esq.get_bone_global_rest(quien._esq.find_bone(h)).origin
		var yema := nudo
		for p: Vector3 in dedos[h][3]:
			if p.distance_to(nudo) > yema.distance_to(nudo):
				yema = p
		var largo := (yema - nudo).normalized()
		var arriba: Vector3 = (dedos[h][1] as Vector3).normalized()
		arriba = (arriba - largo * arriba.dot(largo)).normalized()
		var lado := largo.cross(arriba)
		var centro := Vector3.ZERO
		for p: Vector3 in puntos:
			centro += p / puntos.size()
		var punta := -9.0
		var raiz := 9.0
		var ancho := 0.0
		for p: Vector3 in puntos:
			punta = maxf(punta, (p - centro).dot(largo))
			raiz = minf(raiz, (p - centro).dot(largo))
			ancho = maxf(ancho, absf((p - centro).dot(lado)))
		var medio := minf(ancho, 0.0042 if h.contains("Pinky") else 0.0062 if h.contains("Thumb") else 0.0051)
		var mide := punta - raiz + 0.0035
		const N := 6
		const M := 10
		# En milímetros: Godot descarta por chicos los triángulos de la uña si van en metros.
		# Cada punto se apoya en la piel que tiene debajo; pasada la yema, la uña sigue derecha.
		var alto_en := func(p: Vector3) -> float:
			var alto := -9.0
			for t in range(0, dedos[h][4].size(), 3):
				var toca: Variant = Geometry3D.ray_intersects_triangle((p + arriba * 0.03) * 1000.0, -arriba, dedos[h][4][t] * 1000.0, dedos[h][4][t + 1] * 1000.0, dedos[h][4][t + 2] * 1000.0)
				if toca != null:
					alto = maxf(alto, ((toca as Vector3) * 0.001 - centro).dot(arriba))
			return alto
		var altos: Array[float] = []
		for y in M + 1:
			altos.append(alto_en.call(centro + largo * (punta + 0.0035 - mide * (1.0 - float(y) / M))))
		for y in range(1, M + 1):
			altos[y] = maxf(altos[y], altos[y - 1] - 0.0004)
		for y in M + 1:
			var b := float(y) / M
			# Redonda en la cutícula, pareja al medio y almendrada en la punta.
			var w := medio * minf(sqrt(clampf(b / 0.16, 0.0, 1.0)) * 0.35 + 0.65, 1.0) * sqrt(clampf((1.0 - b) / 0.42, 0.03, 1.0))
			for x in N + 1:
				var k := 2.0 * x / N - 1.0
				st.set_bones(PackedInt32Array([dedos[h][2], 0, 0, 0]))
				st.set_weights(PackedFloat32Array([1, 0, 0, 0]))
				var p := centro + largo * (punta + 0.0035 - mide * (1.0 - b) + 0.45 * medio * k * k * (1.0 - b) * (1.0 - b)) + lado * k * w
				var sube := maxf(altos[y] + 0.0003 * sin(PI * b) - w * 0.33 * k * k, alto_en.call(p) if b < 0.8 else -9.0)
				st.add_vertex(p + arriba * (sube + 0.0007))
		for y in M:
			for x in N:
				var i := base + y * (N + 1) + x
				for q: int in [i, i + N + 1, i + 1, i + 1, i + N + 1, i + N + 2]:
					st.add_index(q)
		base += (N + 1) * (M + 1)
	st.generate_normals()
	var error := ResourceSaver.save(st.commit(), quien.DIR + "unas.res", ResourceSaver.FLAG_COMPRESS)
	print("Uñas: %d dedos, %s" % [dedos.size(), error_string(error)])
	quit(0 if error == OK and dedos.size() == 10 else 1)
