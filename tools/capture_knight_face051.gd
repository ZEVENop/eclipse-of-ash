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
	for i in 4:
		var holder := Node3D.new(); holder.position = Vector3((i-1.5)*1.3,0,0); world.add_child(holder)
		var k = ClassVisuals.build_class_model("knight", holder, {"helmet": i if i>0 else 1})
		var ap := k.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if i == 0: ap.stop()
		elif i == 2: ap.play("HumanArmature|Walking")
		elif i == 3: ap.play("HumanArmature|Run_swordAttack")
	var cam := Camera3D.new(); cam.fov = 40; world.add_child(cam)
	cam.look_at_from_position(Vector3(0,1.3,-4.8), Vector3(0,0.95,0))
	for i in 25: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://")+"../shots051/knight_face.png")
	print("FACE051_DONE"); quit(0)
