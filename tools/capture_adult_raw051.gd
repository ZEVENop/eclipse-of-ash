extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	var world := Node3D.new(); root.add_child(world)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.16,0.17,0.22)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75,0.77,0.85); e.ambient_light_energy = 1.0
	env.environment = e; world.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45,-30,0); sun.light_energy = 1.5; world.add_child(sun)
	var ground := MeshInstance3D.new(); var plane := PlaneMesh.new(); plane.size = Vector2(40,40)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.28,0.26,0.22); plane.material = gm
	ground.mesh = plane; world.add_child(ground)
	var files := ["KnightCharacter","Witch_Animated","Hero_Men_Adventurer","Hero_Women_Adventurer","Guard_Women_Soldier","NPC_King","NPC_Princess_Medieval","NPC_Villager_Farmer"]
	var scales := [0.325,0.89,0.70,1.0,1.0,0.96,0.97,0.98]
	for i in files.size():
		var inst = (load("res://assets/models/adult_heroes/"+files[i]+".glb") as PackedScene).instantiate() as Node3D
		inst.position = Vector3((i-3.5)*1.15, 0, 0)
		inst.scale = Vector3.ONE * scales[i]
		world.add_child(inst)
		var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap and ap.has_animation("HumanArmature|Idle_swordRight"):
			ap.play("HumanArmature|Idle_swordRight")
	var cam := Camera3D.new(); cam.fov = 42; world.add_child(cam)
	cam.look_at_from_position(Vector3(0,1.25,-6.2), Vector3(0,0.95,0))
	for i in 30: await process_frame
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://") + "../shots051"
	DirAccess.make_dir_recursive_absolute(dir)
	root.get_texture().get_image().save_png(dir+"/raw_front.png")
	cam.look_at_from_position(Vector3(0,1.25,6.2), Vector3(0,0.95,0))
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir+"/raw_back.png")
	print("RAW051_DONE")
	quit(0)
