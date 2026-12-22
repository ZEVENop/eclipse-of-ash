extends SceneTree
func _initialize() -> void:
	for f in ["NPC_Villager_Farmer","Hero_Men_Adventurer","Guard_Women_Soldier","Witch_Animated"]:
		var inst: Node = (load("res://assets/models/adult_heroes/%s.glb" % f) as PackedScene).instantiate()
		root.add_child(inst)
		var skel := inst.find_child("Skeleton3D", true, false) as Skeleton3D
		var names: Array = []
		if skel:
			for i in skel.get_bone_count(): names.append(skel.get_bone_name(i))
		print(f, " bones=", names)
		var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		print(f, " anims=", ap.get_animation_list() if ap else [])
	quit(0)
