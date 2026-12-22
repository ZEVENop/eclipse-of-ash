extends SceneTree
## v0.5.8 graphics: day/dusk/night village street, Knight walking.
var _dir: String
var _frame := 0

func _initialize() -> void:
	_run()

func _shot(name: String) -> void:
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir + "/" + name + ".png")
	print("saved ", name)

func _run() -> void:
	_dir = ProjectSettings.globalize_path("res://") + "../shots058"
	DirAccess.make_dir_recursive_absolute(_dir)
	root.get_node("Settings").set_value("quality", 0) # Low phone tier
	var main_scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	await process_frame
	var gs: Node = root.get_node("GameState")
	gs.player_name = "Kael"
	if main_scene.has_method("show_title_for_capture"):
		main_scene.show_title_for_capture()
		await _shot("title_loading")
	gs.session_started = true
	gs.controls_locked = false
	if main_scene.has_method("_begin_gameplay"):
		main_scene._begin_gameplay()
	var title: Node = main_scene.get_node_or_null("TitleScreen")
	if title != null:
		title.visible = false
	paused = false
	var cycle: Node = get_first_node_in_group("day_night")
	var player: Node3D = get_first_node_in_group("player")
	for seg in [[10.0, "day"], [18.35, "dusk"], [22.6, "night"]]:
		cycle.set_time_hours(seg[0])
		if player != null:
			player.global_position = Vector3(0, 1.2, 164)
			player.rotation.y = 0.0
		for step in 16:
			if player != null:
				player.global_position.z -= 3.4 / 24.0
			for j in 2:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(
				_dir + "/seq_%04d.png" % _frame)
			_frame += 1
		await _shot(seg[1] + "_street")
	print("CAPTURE058_DONE frames=", _frame)
	quit(0)
