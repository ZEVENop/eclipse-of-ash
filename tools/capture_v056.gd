extends SceneTree
## v0.5.6: side-view walk sequence — Mage/Elf/Dwarf smooth
## procedural gait + Witch bone-swing walk, heroes actually
## travelling across frame at walk speed (3.6 m/s).
var _dir: String
var _frame := 0

func _run() -> void:
	_dir = ProjectSettings.globalize_path("res://") + "../shots056"
	DirAccess.make_dir_recursive_absolute(_dir)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.18, 0.26)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.87, 0.95)
	e.ambient_light_energy = 1.3
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.1
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 40)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.32, 0.30, 0.26)
	plane.material = gm
	ground.mesh = plane
	world.add_child(ground)
	# Lane markers every 1 m so stride vs ground speed reads.
	for i in range(-12, 13):
		var mark := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.06, 0.02, 9.0)
		var mm := StandardMaterial3D.new()
		mm.albedo_color = Color(0.55, 0.5, 0.4)
		bm.material = mm
		mark.mesh = bm
		mark.position = Vector3(float(i), 0.01, 0)
		world.add_child(mark)
	var classes := ["knight", "mage", "elf", "dwarf", "witch"]
	var heroes: Array = []
	var holders: Array = []
	for i in classes.size():
		var holder := Node3D.new()
		holder.position = Vector3(-4.5 + (i - 2) * 1.15, 0, (i - 2) * 1.15)
		holder.rotation.y = -PI / 2.0 # face +X, walk right
		world.add_child(holder)
		holders.append(holder)
		heroes.append(ClassVisuals.build_class_model(
			classes[i], holder,
			{"weapon_tier": 1, "armor_tier": 2}))
	var cam := Camera3D.new()
	cam.fov = 40
	world.add_child(cam)
	cam.look_at_from_position(Vector3(-4.5, 1.45, -6.2),
		Vector3(-4.5, 0.92, 0))
	cam.current = true
	# Warm up locomotion blend, then capture 48 frames while
	# travelling at real walk speed.
	var speed := 3.6
	for step in 72:
		for i in heroes.size():
			var anim = heroes[i].get_node_or_null("RiggedAnimator")
			if anim != null:
				anim.set_locomotion(speed, true, {})
			holders[i].position.x += speed / 24.0
		var hx: float = holders[0].position.x
		cam.look_at_from_position(Vector3(hx, 1.45, -6.2),
			Vector3(hx, 0.92, 0))
		for j in 2:
			await process_frame
		if step >= 24:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(
				_dir + "/seq_%04d.png" % _frame)
			_frame += 1
	# Front view lineup still.
	for i in holders.size():
		holders[i].position = Vector3((i - 2) * 1.5, 0, 0)
		holders[i].rotation.y = PI
	for step in 20:
		for h in heroes:
			var anim = h.get_node_or_null("RiggedAnimator")
			if anim != null:
				anim.set_locomotion(3.6, true, {})
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir + "/front.png")
	print("CAPTURE056_DONE frames=", _frame)
	quit(0)

func _initialize() -> void:
	_run()
