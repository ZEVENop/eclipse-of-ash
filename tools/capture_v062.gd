extends SceneTree
## v0.6.2 verification: English-only intro subtitles.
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
	_dir = ProjectSettings.globalize_path("res://") + "../shots062"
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
	# Animated 3D cutscene: all ten English subtitle shots.
	var intro_seq: Node = main_scene.get_node_or_null("IntroSequence")
	if intro_seq == null:
		intro_seq = load("res://scripts/ui/intro_sequence.gd").new()
		main_scene.add_child(intro_seq)
	intro_seq._play_shots(null)
	for shot in 10:
		intro_seq.set("_time", float(shot) * 5.5 + 1.2)
		intro_seq.set("_shot_index", -1)
		await _record(6)
		await _shot("intro_english_%d" % (shot + 1))
	intro_seq.skip_intro()
	paused = false
	# English intro title card with SKIP.
	var intro_video: Node = load("res://scripts/ui/intro_video_player.gd").new()
	root.add_child(intro_video)
	await _record(10)
	await _shot("intro_skip_english")
	intro_video.queue_free()
	print("CAPTURE062_DONE frames=", _frame)
	quit(0)
