extends SceneTree
func _initialize() -> void:
	var inst: Node = (load("res://assets/models/heroes/elf_archer__elf-archer-character.glb") as PackedScene).instantiate()
	root.add_child(inst)
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		print(mi.name, " aabb=", mi.get_aabb(), " surfaces=", mi.mesh.get_surface_count())
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var box := AABB(verts[0], Vector3.ZERO)
			for v in verts: box = box.expand(v)
			print(" surf", s, " verts=", verts.size(), " box=", box)
	quit(0)
