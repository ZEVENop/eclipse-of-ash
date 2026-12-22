extends SceneTree
func _initialize() -> void: _run()
func _run() -> void:
	var world := Node3D.new(); root.add_child(world)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.16,0.17,0.22)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8,0.82,0.9); e.ambient_light_energy = 1.1
	env.environment = e; world.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45,-30,0); sun.light_energy = 1.6; world.add_child(sun)
	var ground := MeshInstance3D.new(); var plane := PlaneMesh.new(); plane.size = Vector2(40,40)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.28,0.26,0.22); plane.material = gm
	ground.mesh = plane; world.add_child(ground)
	var inst = (load("res://assets/models/adult_heroes/KnightCharacter.glb") as PackedScene).instantiate() as Node3D
	inst.scale = Vector3.ONE * 0.325; inst.rotation.y = PI; world.add_child(inst)
	var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var sk := inst.find_child("Skeleton3D", true, false) as Skeleton3D
	print("skeleton parent=", sk.get_parent().name, " global scale=", sk.global_transform.basis.get_scale())
	for b in ["Head","Hips","Palm.R","Palm.L","UpperLeg.L","LowerLeg.L"]:
		var i := sk.find_bone(b)
		print("bone ", b, " rest origin=", sk.get_bone_rest(i).origin, " global=", (sk.global_transform * sk.get_bone_global_pose(i)).origin)
	var cam := Camera3D.new(); cam.fov = 40; world.add_child(cam)
	var dir := ProjectSettings.globalize_path("res://") + "../shots051"
	for anim in ["HumanArmature|Idle_swordRight","HumanArmature|Walking","HumanArmature|Run_swordAttack"]:
		ap.play(anim)
		ap.seek(0.4, true)
		cam.look_at_from_position(Vector3(2.2,1.6,4.6), Vector3(0,0.9,0))
		for i in 12: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(dir+"/knight_"+anim.split("|")[1]+".png")
		print(anim, " len=", ap.get_animation(anim).length)
	quit(0)
