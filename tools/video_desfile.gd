extends SceneTree
## Graba un desfile. Uso: godot --path . --resolution 450x800 --fixed-fps 30 --write-movie build/desfile.avi -s tools/video_desfile.gd -- <encargo>


func _initialize() -> void:
	load("res://src/nucleo/progreso.gd").ruta = "user://video_desfile.json"
	var a := OS.get_cmdline_user_args()
	var j: Node = load("res://principal.tscn").instantiate()
	root.add_child(j)
	await process_frame
	j.abrir(int(a[0]) - 1)
	var sol: Array = j.niveles[int(a[0]) - 1].solucion
	for p: Array in sol:
		if p[0] != "":
			j.partida.coser(p[0], p[1], 60)
	j.escena.persona.vestir_todo(sol)
	j.desfilar()
	await create_timer(9.5).timeout
	DirAccess.remove_absolute("user://video_desfile.json")
	quit()
