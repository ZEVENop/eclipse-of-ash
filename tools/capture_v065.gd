extends SceneTree
## v0.6.5 cliffside castle preview: vista from path foot, walk
## up the narrow mountainside path (river/waterfall + hellfire),
## summit gate + castle. Graphics Light daylight, TPP.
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

func _path_point(t: float) -> Vector3:
	var a := Vector3(1548, 0, -1498)
	var g := Vector3(1674, 26, -1624)
	var dir := (Vector3(g.x, 0, g.z) - Vector3(a.x, 0, a.z)).normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	var p := a.lerp(g, t)
	p += side * sin(t * PI * 2.3) * 8.0 * (1.0 - t * 0.55)
	p.y = 26.0 * t * t * (3.0 - 2.0 * t)
	return p

func _run() -> void:
	_dir = ProjectSettings.globalize_path("res://") + "../shots065"
	DirAccess.make_dir_recursive_absolute(_dir)
	root.get_node("Settings").set_value("quality", 0)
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
	if cycle != null and cycle.has_method("set_time_hours"):
		cycle.set_time_hours(10.0)
	var player: Node3D = get_first_node_in_group("player")
	player.set_camera_mode_by_name("tpp")
	# Face SE up the cliff toward the summit castle.
	var yaw := atan2(-0.7071, 0.7071)
	# 1) Vista from path foot.
	player.global_position = Vector3(1538, 1.2, -1488)
	player.rotation.y = yaw
	player.set("_cam_yaw", yaw)
	player.set("_cam_yaw_target", yaw)
	player.set("_cam_pitch", -0.12)
	player.set("_cam_pitch_target", -0.12)
	await _record(30)
	await _shot("vista_foot")
	# Preview only: don't let fall-death kill the camera walk.
	for kill in main_scene.find_children("CliffFallKill", "Area3D", true, false):
		kill.queue_free()
	# 2) Walk up the narrow path.
	for step in 44:
		var t := float(step) / 43.0
		var p := _path_point(t)
		player.global_position = p + Vector3(0, 1.1, 0)
		player.rotation.y = yaw
		player.set("_cam_yaw", yaw)
		player.set("_cam_yaw_target", yaw)
		player.set("_cam_pitch", 0.05)
		player.set("_cam_pitch_target", 0.05)
		await _record(2)
		if step == 22:
			await _shot("mid_path")
	# 3) Summit gate + castle.
	player.global_position = Vector3(1650, 24.5, -1600)
	player.rotation.y = yaw
	player.set("_cam_yaw", yaw)
	player.set("_cam_yaw_target", yaw)
	player.set("_cam_pitch", -0.08)
	player.set("_cam_pitch_target", -0.08)
	await _record(16)
	await _shot("summit_gate")
	print("CAPTURE065_DONE frames=", _frame)
	quit(0)
