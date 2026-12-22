extends SceneTree
func _initialize() -> void:
	var dir := "res://assets/models/heroes/"
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".glb"): continue
		var sc = load(dir + f) as PackedScene
		if sc == null:
			print(f, " LOAD_FAIL"); continue
		var inst = sc.instantiate() as Node3D
		root.add_child(inst)
		await process_frame
		var aabb := AABB()
		var first := true
		var meshes := 0
		var stack: Array = [inst]
		while not stack.is_empty():
			var n = stack.pop_back()
			for c in n.get_children(): stack.append(c)
			if n is MeshInstance3D:
				meshes += 1
				var mi := n as MeshInstance3D
				var b: AABB = mi.global_transform * mi.get_aabb()
				if first: aabb = b; first = false
				else: aabb = aabb.merge(b)
		var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var sk := inst.find_child("Skeleton3D", true, false) as Skeleton3D
		var bones: Array = []
		if sk != null:
			for i in sk.get_bone_count(): bones.append(sk.get_bone_name(i))
		print(f, " aabb_pos=", aabb.position, " size=", aabb.size, " meshes=", meshes,
			" anims=", ap.get_animation_list() if ap else [], " bones=", bones.slice(0, 24))
		inst.queue_free()
		await process_frame
	quit(0)
