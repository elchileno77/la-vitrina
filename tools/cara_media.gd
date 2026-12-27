extends SceneTree
## Promedia las 50 caras tal como las arma el juego y las deja en build/cara_media.json para tools/rostro.py.
## Uso: godot --headless --path . -s tools/cara_media.gd
const Caras := preload("res://src/nucleo/caras.gd")


func _initialize() -> void:
	load("res://src/nucleo/progreso.gd").ruta = "user://media.json"
	var j: Node = load("res://principal.tscn").instantiate()
	root.add_child(j)
	await process_frame
	j.ir_camarin()
	var p: Node3D = j.escena.persona
	var r := {}
	for n: String in ["cabeza", "ceja0"]:
		var suma: PackedVector3Array = []
		var a: Array = []
		var total: int = Caras.RECETAS.size()
		for c in total:
			var asp: Dictionary = p.aspecto.duplicate()
			for k: String in p.Aspecto.FORMAS:
				asp[k] = 0
			asp.cara = c
			asp.volumen = 0
			a = p._rostro(n, asp).surface_get_arrays(0)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			if suma.is_empty():
				suma.resize(v.size())
			for i in v.size():
				suma[i] += v[i] / total
		var pos: Array = []
		var uv: Array = []
		for i in suma.size():
			pos.append([suma[i].x, suma[i].y, suma[i].z])
			uv.append([a[Mesh.ARRAY_TEX_UV][i].x, a[Mesh.ARRAY_TEX_UV][i].y])
		r[n] = {pos = pos, uv = uv, tri = Array(a[Mesh.ARRAY_INDEX])}
	var f := FileAccess.open("res://build/cara_media.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(r, "", false, true))
	f.close()
	quit()
