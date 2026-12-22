extends SceneTree
func _initialize() -> void:
	_run()
func _run() -> void:
	var dir := ProjectSettings.globalize_path("res://") + "../shots056"
	DirAccess.make_dir_recursive_absolute(dir)
	var main_scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_scene)
	await process_frame
	await process_frame
	root.get_node("GameState").session_started = false
	main_scene.show_title_for_capture()
	for i in 12:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir + "/title_20x9.png")
	print("TITLE056_DONE")
	quit(0)
