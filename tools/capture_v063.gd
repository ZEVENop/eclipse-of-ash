extends SceneTree
## v0.6.3 Graphics Light self-playtest: intro English -> bright
## daylight village walk/attack -> clean street vista.
var _dir: String
var _frame := 0
func _initialize() -> void: _run()
func _shot(n: String) -> void:
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir + "/" + n + ".png")
	print("saved ", n)
func _record(frames: int) -> void:
	for f in frames:
		await physics_frame
		await physics_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(_dir + "/seq_%04d.png" % _frame)
		_frame += 1
func _run() -> void:
	_dir = ProjectSettings.globalize_path("res://") + "../shots063"
	DirAccess.make_dir_recursive_absolute(_dir)
	root.get_node("Settings").set_value("quality", 0)
	var main_scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame; await process_frame
	var gs: Node = root.get_node("GameState")
	gs.player_name = "Kael"; gs.session_started = true; gs.controls_locked = false
	if main_scene.has_method("_begin_gameplay"): main_scene._begin_gameplay()
	var title: Node = main_scene.get_node_or_null("TitleScreen")
	if title != null: title.visible = false
	var intro_seq: Node = main_scene.get_node_or_null("IntroSequence")
	if intro_seq == null:
		intro_seq = load("res://scripts/ui/intro_sequence.gd").new(); main_scene.add_child(intro_seq)
	intro_seq._play_shots(null)
	for shot in [0, 4, 9]:
		intro_seq.set("_time", float(shot) * 5.5 + 1.2); intro_seq.set("_shot_index", -1)
		await _record(5); await _shot("intro_%d" % (shot + 1))
	intro_seq.skip_intro(); paused = false
	var player: Node = get_first_node_in_group("player")
	if player != null and player.has_method("set_camera_mode_by_name"): player.set_camera_mode_by_name("tpp")
	await _record(8); await _shot("daylight_spawn")
	# Walk forward with real input, TPP.
	Input.action_press("move_forward")
	await _record(45); await _shot("daylight_walk")
	Input.action_release("move_forward")
	Input.action_press("attack"); await _record(3); Input.action_release("attack")
	await _record(8); await _shot("daylight_attack")
	await _record(10)
	print("CAPTURE063_DONE frames=", _frame)
	quit(0)
