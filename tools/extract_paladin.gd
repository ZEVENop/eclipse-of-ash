extends SceneTree
func _initialize() -> void:
	var names := {"idle":"anim_idle","walk":"anim_walk","run":"anim_run","slash":"anim_attack_slash","cast":"anim_cast","jump":"anim_jump","death":"anim_death"}
	var lib := AnimationLibrary.new()
	for key in names:
		var path := "res://assets/models/paladin_src/%s.glb" % names[key]
		var inst: Node = (load(path) as PackedScene).instantiate()
		root.add_child(inst)
		var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		print(key, " anims=", ap.get_animation_list() if ap else [])
		if ap:
			for a in ap.get_animation_list():
				var anim := ap.get_animation(a).duplicate(true) as Animation
				print("  ", a, " len=", anim.length, " tracks=", anim.get_track_count(), " path0=", anim.track_get_path(0) if anim.get_track_count() else "")
				if key in ["idle","walk","run"]:
					anim.loop_mode = Animation.LOOP_LINEAR
				lib.add_animation(key, anim)
		# AABB
		var meshes := inst.find_children("*", "MeshInstance3D", true, false)
		var box := AABB()
		var first := true
		for m in meshes:
			var mi := m as MeshInstance3D
			var b: AABB = mi.global_transform * mi.get_aabb()
			box = b if first else box.merge(b)
			first = false
		print(key, " aabb=", box, " meshes=", meshes.size())
		var skel := inst.find_child("Skeleton3D", true, false) as Skeleton3D
		print(key, " bones=", skel.get_bone_count() if skel else 0, " skel_path=", inst.get_path_to(skel) if skel else "")
		inst.queue_free()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/models/paladin"))
	var err := ResourceSaver.save(lib, "res://assets/models/paladin/paladin_anims.res")
	print("save lib err=", err)
	quit(0)
