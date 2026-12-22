extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.get_node("Settings").set_value("quality",0)
	var world: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	await process_frame
	world.get_node("TitleScreen").hide_title()
	world._begin_gameplay()
	var player := get_first_node_in_group("player") as Node3D
	player.set_camera_mode_by_name("tpp")
	var horse := get_first_node_in_group("horse") as Node3D
	var encounter: Node
	for child in world.get_children():
		if child.get_script() == load("res://scripts/world/eclipse_encounter.gd"):
			encounter = child
	for i in 120:
		if i==0:
			Input.action_press("move_forward")
		if i==36:
			Input.action_release("move_forward")
			player.global_position = Vector3(0,0.25,79)
			player.set("_cam_yaw",0.0)
			player.set("_cam_yaw_target",0.0)
		if i>=36 and i<84 and encounter != null and encounter.ball.visible and encounter.ball.position.distance_to(player.global_position)<4.2:
			player.get("combat").try_attack()
		if i==84:
			player.global_position = Vector3(1548,0.35,-1498)
			player.set("_cam_yaw",-PI/4)
			player.set("_cam_yaw_target",-PI/4)
			if horse:
				horse.global_position = player.global_position
				horse.mount(player)
			Input.action_press("move_forward")
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/sample/frame%03d.png"%i)
	quit()
