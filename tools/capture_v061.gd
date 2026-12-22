extends SceneTree
## v0.6.1 playtest: intro SKIP card, title (no class select),
## Black Swordsman TPP walk, 3 greatsword attacks, night bridge,
## kingdom map GPS, Eclipse boss arena + crimson HP bar.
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
		root.get_texture().get_image().save_png(_dir + "/seq_%04d.png" % _frame)
		_frame += 1

func _run() -> void:
	_dir = ProjectSettings.globalize_path("res://") + "../shots061"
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
	# 0) Animated 3D cutscene: demon lords + Burmese subtitles.
	var intro_seq: Node = main_scene.get_node_or_null("IntroSequence")
	if intro_seq == null:
		intro_seq = load("res://scripts/ui/intro_sequence.gd").new()
		main_scene.add_child(intro_seq)
	intro_seq._play_shots(null)
	intro_seq.set("_time", 13.0)
	await _record(12)
	await _shot("intro_cutscene_demons")
	intro_seq.set("_time", 31.0)
	await _record(8)
	intro_seq.skip_intro()
	paused = false
	# 1) Intro card with SKIP, then title (no class selector).
	var intro_video: Node = load("res://scripts/ui/intro_video_player.gd").new()
	root.add_child(intro_video)
	await _record(10)
	await _shot("intro_skip")
	intro_video.queue_free()
	if title != null:
		title.visible = true
		title.show_title()
	await _record(8)
	await _shot("title_no_class_select")
	if title != null:
		title.visible = false
	paused = false
	var cycle: Node = get_first_node_in_group("day_night")
	var player: Node3D = get_first_node_in_group("player")
	player.set_camera_mode_by_name("tpp")
	# 2) Slow TPP walk, Emberford High Street (houses/moon kept).
	cycle.set_time_hours(17.8)
	player.global_position = Vector3(0, 1.2, 168)
	player.rotation.y = 0.0
	player.set("_cam_yaw", 0.0)
	player.set("_cam_yaw_target", 0.0)
	player.set("_cam_pitch", 0.02)
	player.set("_cam_pitch_target", 0.02)
	for i in 24:
		await physics_frame
	await _shot("black_swordsman_walk")
	Input.action_press("move_forward")
	await _record(22)
	Input.action_release("move_forward")
	# 3) Three greatsword attacks, return to shoulder carry.
	for a in 3:
		player.combat.try_attack()
		await _record(9)
	await _record(8)
	await _shot("greatsword_carry_return")
	# 4) Night bridge + map GPS.
	cycle.set_time_hours(22.6)
	player.global_position = Vector3(0, 1.2, 66)
	player.rotation.y = 0.0
	player.set("_cam_yaw", 0.0)
	player.set("_cam_yaw_target", 0.0)
	for i in 24:
		await physics_frame
	await _shot("night_bridge")
	Input.action_press("move_forward")
	await _record(14)
	Input.action_release("move_forward")
	var pm: Node = root.get_node("ProgressManager")
	pm.set_gps_target_pos("boss_hollow_sage", Vector3(1300, 2, -2272), "☠ Hollow Sage")
	var world_map: Node = main_scene.find_child("WorldMap", true, false)
	if world_map != null:
		world_map.open()
		await _record(10)
		await _shot("map_gps_labels")
		world_map.close()
	paused = false
	# 5) Boss arena: Hollow Sage at Ashen Chapel, crimson HP bar.
	cycle.set_time_hours(22.8)
	player.global_position = Vector3(1294, 1.2, -2258)
	player.rotation.y = 0.0
	player.set("_cam_yaw", 0.0)
	player.set("_cam_yaw_target", 0.0)
	player.set("_cam_pitch", 0.0)
	player.set("_cam_pitch_target", 0.0)
	for i in 30:
		await physics_frame
	var boss: Node = main_scene.get_node_or_null("Boss_hollow_sage")
	if boss != null:
		boss.start_boss(player)
		boss.take_damage(60.0, 0.0, false)
	await _record(14)
	await _shot("boss_arena_hp_bar")
	Input.action_press("move_forward")
	await _record(10)
	Input.action_release("move_forward")
	print("CAPTURE061_DONE frames=", _frame)
	quit(0)
