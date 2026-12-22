extends SceneTree
## v0.5.5: title full-bleed, charselect Begin visible, night
## visibility, GPS world map, Elf stride sequence.
var _dir: String
var _frame := 0

func _initialize() -> void:
	_run()

func _save(name: String) -> void:
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir + "/" + name + ".png")
	print("saved ", name)

func _run() -> void:
	_dir = ProjectSettings.globalize_path("res://") + "../shots055"
	DirAccess.make_dir_recursive_absolute(_dir)
	root.get_node("Settings").set_value("quality", 0)
	var main_scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	await process_frame
	var gs: Node = root.get_node("GameState")
	gs.player_name = "Kael"
	gs.session_started = false
	main_scene.show_title_for_capture()
	await _save("title")
	var title: Node = main_scene.get_node("TitleScreen")
	title.set_name_text("Kael")
	title._begin_journey()
	var select: Node = title.character_select()
	for cls_id in ["knight", "elf"]:
		select.select_class(cls_id)
		await _save("charselect_" + cls_id)
	select.close()
	title.visible = false
	gs.session_started = true
	gs.controls_locked = false
	main_scene._begin_gameplay()
	paused = false
	var cycle: Node = get_first_node_in_group("day_night")
	var player: Node = get_first_node_in_group("player")
	if player != null:
		player.global_position = Vector3(0, 1.2, 161)
		player.rotation.y = 0.0
	cycle.set_time_hours(18.6)
	await _save("dusk_street")
	cycle.set_time_hours(22.6)
	await _save("night_street")
	# GPS world map (yellow route player -> quest).
	var wm: Node = get_first_node_in_group("world_map")
	if wm != null:
		wm.open()
		await _save("world_map_gps")
		wm.close()
		paused = false
	main_scene.queue_free()
	await process_frame
	await process_frame
	# Elf stride sequence in lineup world.
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.13, 0.14, 0.20)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.77, 0.85)
	e.ambient_light_energy = 1.35
	env.environment = e
	world.add_child(env)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.28, 0.26, 0.22)
	plane.material = gm
	ground.mesh = plane
	world.add_child(ground)
	var heroes: Array = []
	for i in 4:
		var holder := Node3D.new()
		holder.position = Vector3((i - 1.5) * 1.35, 0, 0)
		world.add_child(holder)
		heroes.append(ClassVisuals.build_class_model(
			["knight", "mage", "elf", "dwarf"][i], holder,
			{"weapon_tier": 1, "armor_tier": 2}))
	var cam := Camera3D.new()
	cam.fov = 42
	world.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.35, -5.4), Vector3(0, 0.95, 0))
	cam.current = true
	for step in 24:
		for h in heroes:
			var anim = h.get_node_or_null("RiggedAnimator")
			if anim != null:
				anim.set_locomotion(3.4 if step < 16 else 0.0, true, {})
				if step == 17:
					anim.play_action("melee")
		for j in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(
			_dir + "/seq_%04d.png" % _frame)
		_frame += 1
	print("CAPTURE055_DONE frames=", _frame)
	quit(0)
