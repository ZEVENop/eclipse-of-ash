extends SceneTree
## v0.5.3 charselect front/large/warm + gameplay knight front.
var _dir: String

func _initialize() -> void:
	_run()

func _save(name: String) -> void:
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir + "/" + name + ".png")
	print("saved ", name)

func _run() -> void:
	_dir = ProjectSettings.globalize_path("res://") + "../shots053"
	DirAccess.make_dir_recursive_absolute(_dir)
	root.get_node("Settings").set_value("quality", 0)
	var main_scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	await process_frame
	var gs: Node = root.get_node("GameState")
	gs.session_started = false
	main_scene.show_title_for_capture()
	var title: Node = main_scene.get_node("TitleScreen")
	title.set_name_text("Kael")
	title._begin_journey()
	var select: Node = title.character_select()
	for cls_id in ["knight", "mage", "elf", "dwarf"]:
		select.select_class(cls_id)
		# Wait long enough that old auto-spin would show the back.
		for i in 240:
			await process_frame
		await _save("charselect_" + cls_id)
	# Gameplay knight front check: same model, world lighting,
	# camera in front of the -Z-facing knight.
	select.close()
	title.visible = false
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.18, 0.26)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1.0, 0.92, 0.82)
	e.ambient_light_energy = 0.95
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 28, 0)
	sun.light_color = Color(1.0, 0.84, 0.62)
	sun.light_energy = 1.7
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30, 30)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.30, 0.28, 0.22)
	plane.material = gm
	ground.mesh = plane
	world.add_child(ground)
	var holder := Node3D.new()
	world.add_child(holder)
	ClassVisuals.build_class_model("knight", holder,
		{"weapon_tier": 1, "armor_tier": 3})
	var cam := Camera3D.new()
	cam.fov = 40
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0.7, 1.25, -3.1),
		Vector3(0, 0.95, 0))
	await _save("gameplay_knight_front")
	print("CAPTURE053_DONE")
	quit(0)
