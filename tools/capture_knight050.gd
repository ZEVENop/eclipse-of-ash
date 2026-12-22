extends SceneTree

func _initialize() -> void:
	_run()

func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.17, 0.22)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.72, 0.8)
	e.ambient_light_energy = 0.9
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -30, 0)
	sun.light_energy = 1.4
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30, 30)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.25, 0.23, 0.2)
	plane.material = gm
	ground.mesh = plane
	world.add_child(ground)
	var holder := Node3D.new()
	world.add_child(holder)
	var hero = ClassVisuals.build_class_model("knight", holder, {"weapon_tier": 1, "armor_tier": 2})
	var guard_holder := Node3D.new()
	guard_holder.position = Vector3(0.85, 0, 0.15)
	world.add_child(guard_holder)
	var outfit: Dictionary = CharacterVisuals.guard_outfit("Emberford Guard", "Guard1")
	outfit["cape"] = true
	CharacterVisuals.build_knight(guard_holder, outfit)
	var cam := Camera3D.new()
	cam.fov = 40
	world.add_child(cam)
	var dir := ProjectSettings.globalize_path("res://") + "../shots050"
	DirAccess.make_dir_recursive_absolute(dir)
	var views := {
		"front": Vector3(0, 1.1, -3.4),
		"side": Vector3(3.4, 1.1, 0),
		"back": Vector3(0, 1.1, 3.4),
		"threeq": Vector3(-2.4, 1.3, -2.4),
	}
	for name in views:
		pass
		cam.look_at_from_position(views[name], Vector3(0, 0.95, 0))
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(dir + "/knight_" + name + ".png")
	print("KNIGHT050_DONE hero=", hero != null)
	quit(0)
