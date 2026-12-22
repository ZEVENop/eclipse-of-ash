extends SceneTree
## v0.5.9 gameplay: Emberford High Street TPP walk (day), night
## walk + slash under blood moon, night horse ride. Real input
## movement so locomotion/skeletal clips actually play.
var _dir: String
var _frame := 0

func _initialize() -> void:
	_run()

func _shot(name: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir + "/" + name + ".png")
	print("saved ", name)

func _record(frames: int) -> void:
	for f in frames:
		await physics_frame
		await physics_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(
			_dir + "/seq_%04d.png" % _frame)
		_frame += 1

func _run() -> void:
	_dir = ProjectSettings.globalize_path("res://") + "../shots059"
	DirAccess.make_dir_recursive_absolute(_dir)
	root.get_node("Settings").set_value("quality", 0) # Low phone tier
	var main_scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	await process_frame
	var gs: Node = root.get_node("GameState")
	gs.player_name = "Kael"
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
	player.set_camera_mode_by_name("tpp")
	# --- Day: walk the High Street north ---
	cycle.set_time_hours(10.0)
	player.global_position = Vector3(0, 1.2, 168)
	player.rotation.y = 0.0
	player.set("_cam_yaw", 0.0)
	player.set("_cam_yaw_target", 0.0)
	player.set("_cam_pitch", 0.03)
	player.set("_cam_pitch_target", 0.03)
	for i in 20:
		await physics_frame
	await _shot("day_street")
	Input.action_press("move_forward")
	await _record(20)
	Input.action_release("move_forward")
	# --- Night: blood moon street, walk + slash ---
	cycle.set_time_hours(22.6)
	player.global_position = Vector3(0, 1.2, 166)
	player.rotation.y = 0.0
	player.set("_cam_yaw", 0.0)
	player.set("_cam_yaw_target", 0.0)
	player.set("_cam_pitch", -0.02)
	player.set("_cam_pitch_target", -0.02)
	for i in 20:
		await physics_frame
	await _shot("night_street")
	Input.action_press("move_forward")
	await _record(8)
	player.combat.try_attack()
	await _record(6)
	player.combat.try_attack() # buffered chain
	await _record(10)
	Input.action_release("move_forward")
	await _shot("night_slash")
	# --- Night horse ride down the street ---
	var horse: Node3D = get_first_node_in_group("horse")
	if horse != null:
		horse.global_position = Vector3(0, 1.0, 164)
		horse.rotation.y = 0.0
		player.global_position = Vector3(1.6, 1.2, 164)
		for i in 10:
			await physics_frame
		horse.mount(player)
		for i in 10:
			await physics_frame
		await _shot("night_horse")
		Input.action_press("move_forward")
		await _record(24)
		Input.action_release("move_forward")
	print("CAPTURE059_DONE frames=", _frame)
	quit(0)
