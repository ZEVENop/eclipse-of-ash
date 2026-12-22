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
	var files := ["Knight_Helmet1","Knight_Helmet2","Knight_Helmet3","Knight_ShoulderPads","Knight_Sword"]
	for i in files.size():
		var prop = (load("res://assets/models/adult_heroes/"+files[i]+".glb") as PackedScene).instantiate() as Node3D
		prop.position = Vector3((i-2)*0.9, 1.0, 0)
		prop.scale = Vector3.ONE * 0.28
		world.add_child(prop)
	var cam := Camera3D.new(); cam.fov = 40; world.add_child(cam)
	cam.look_at_from_position(Vector3(0,1.1,-4.2), Vector3(0,1.0,0))
	for i in 15: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://")+"../shots051/props_front.png")
	cam.look_at_from_position(Vector3(0,1.1,4.2), Vector3(0,1.0,0))
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://")+"../shots051/props_back.png")
	print("PROPS051_DONE"); quit(0)
