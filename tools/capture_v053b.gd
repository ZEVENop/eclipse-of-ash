extends SceneTree
## v0.5.2 locked knight: lineup + charselect + walk/slash seq.
var _dir: String
var _frame := 0

func _initialize() -> void:
	_run()

func _save(name: String) -> void:
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir + "/" + name + ".png")

func _run() -> void:
	_dir = ProjectSettings.globalize_path("res://") + "../shots053"
	DirAccess.make_dir_recursive_absolute(_dir)
	# --- Lineup scene ---
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.13, 0.14, 0.20)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.77, 0.85)
	e.ambient_light_energy = 1.0
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, -30, 0)
	sun.light_energy = 1.5
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.28, 0.26, 0.22)
	plane.material = gm
	ground.mesh = plane
	world.add_child(ground)
	var classes := ["knight", "mage", "elf", "dwarf"]
	var heroes: Array = []
	for i in classes.size():
		var holder := Node3D.new()
		holder.position = Vector3((i - 1.5) * 1.35, 0, 0)
		world.add_child(holder)
		heroes.append(ClassVisuals.build_class_model(classes[i], holder,
			{"weapon_tier": 1, "armor_tier": 2}))
	var npcs := ["witch", "guard_woman", "king", "princess", "villager"]
	for i in npcs.size():
		var holder := Node3D.new()
		holder.position = Vector3((i - 2.0) * 1.35, 0, -2.2)
		world.add_child(holder)
		CharacterVisuals.build_adult(holder, npcs[i])
	var cam := Camera3D.new()
	cam.fov = 42
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.35, -5.4), Vector3(0, 0.95, -0.6))
	await _save("lineup_front")
	cam.look_at_from_position(Vector3(-3.6, 1.5, -4.2), Vector3(0, 0.95, -0.6))
	await _save("lineup_threeq")
	# Walk + slash sequence (knight skeletal, others procedural).
	for step in 26:
		for h in heroes:
			var anim = h.get_node_or_null("RiggedAnimator")
			if anim != null:
				anim.set_locomotion(3.4 if step < 14 else 0.0, true, {})
				if step == 16:
					anim.play_action("melee")
		if step == 16:
			ClassProjectile.launch(world, "bolt", Vector3(-0.7, 1.4, 0), Vector3(0, 0.05, -1).normalized(), 7.0, 10.0)
			ClassProjectile.launch(world, "arrow", Vector3(0.7, 1.4, 0), Vector3(0, 0.05, -1).normalized(), 8.0, 10.0)
		cam.look_at_from_position(Vector3(0, 1.35, -5.4), Vector3(0, 0.95, 0))
		for j in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(
			_dir + "/seq_%04d.png" % _frame)
		_frame += 1
	world.queue_free()
	await process_frame
	# --- Character select, all 4 classes ---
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
	for cls_id in classes:
		select.select_class(cls_id)
		select.set("_dragging", true)
		select.set("_yaw", PI + deg_to_rad(20.0))
		await _save("charselect_" + cls_id)
	print("CAPTURE053_DONE frames=", _frame)
	quit(0)
