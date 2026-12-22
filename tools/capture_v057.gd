extends SceneTree
## v0.5.7: 4-hero walk — Knight Paladin sheathed (slim hip
## scabbard + hilt, shield Spine2 back) then drawn (sword
## RightHand, shield LeftForeArm) + slash; Mage/Elf/Dwarf
## jointed procedural locomotion (no static GLB glide).
const LocomotionScript := preload("res://scripts/characters/locomotion.gd")
var _dir: String
var _frame := 0

func _run() -> void:
	_dir = ProjectSettings.globalize_path("res://") + "../shots057"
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
	# Knight as fake player so real SheatheController drives it.
	var player := Node3D.new()
	player.name = "Player"
	player.add_to_group("player")
	player.position = Vector3(-4.5, 0, -2.7)
	player.rotation.y = -PI / 2.0
	world.add_child(player)
	var holder := Node3D.new()
	player.add_child(holder)
	var knight := ClassVisuals.build_class_model("knight", holder,
		{"weapon_tier": 1, "armor_tier": 2})
	knight.name = "KnightModel"
	holder.remove_child(knight)
	player.add_child(knight)
	holder.queue_free()
	# Dynamic load: autoload identifiers only resolve after
	# the main loop has registered them.
	await process_frame
	await process_frame
	var sheathe = load("res://scripts/player/sheathe_controller.gd").new()
	world.add_child(sheathe)
	# Procedural heroes in lanes behind.
	var classes := ["mage", "elf", "dwarf"]
	var heroes: Array = []
	var holders: Array = []
	var locos: Array = []
	for i in classes.size():
		var h := Node3D.new()
		h.position = Vector3(-4.5, 0, -0.9 + i * 1.8)
		h.rotation.y = -PI / 2.0
		world.add_child(h)
		holders.append(h)
		var model := ClassVisuals.build_class_model(classes[i], h,
			{"weapon_tier": 1, "armor_tier": 1})
		heroes.append(model)
		var loco = LocomotionScript.new()
		loco.setup(model, {"amplitude_scale": 1.0})
		locos.append(loco)
	await process_frame
	sheathe.set_auto_sheathe(false)
	sheathe.set_sheathed(true, true, true)
	var anim = knight.get_node_or_null("RiggedAnimator")
	var cam := Camera3D.new()
	cam.fov = 40
	world.add_child(cam)
	cam.current = true
	var speed := 3.6
	for step in 84:
		if step == 42:
			sheathe.set_sheathed(false, true, true)
		if step == 54 and anim != null:
			anim.play_action("slash")
		if anim != null:
			anim.set_locomotion(speed, true, {})
		player.position.x += speed / 24.0
		for i in heroes.size():
			locos[i].update(1.0 / 24.0, speed, true, 0.0, {})
			holders[i].position.x += speed / 24.0
		cam.look_at_from_position(
			Vector3(player.position.x - 3.2, 1.9, -7.6),
			Vector3(player.position.x, 0.92, 0))
		for j in 2:
			await process_frame
		if step in [12, 24, 36]:
			var dbg_staff = heroes[0].find_child("Staff", true, false)
			print("DBG step=", step, " staff_gpos=", dbg_staff.global_position, " grot=", dbg_staff.global_rotation, " mage=", holders[0].global_position)
		if step >= 12:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(
				_dir + "/seq_%04d.png" % _frame)
			_frame += 1
	var scab = knight.find_child("Scabbard", true, false)
	sheathe.set_sheathed(true, true, true)
	for step in 12:
		if anim != null:
			anim.set_locomotion(0.0, true, {})
		await process_frame
	cam.look_at_from_position(player.position + Vector3(-3.4, 1.6, 0),
		player.position + Vector3(0, 0.95, 0))
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir + "/back_sheathed.png")
	print("DEBUG player=", player.global_position, " scabbard=", scab.global_position if scab else null)
	for i in heroes.size():
		var st = heroes[i].find_child("Staff", true, false)
		print("DEBUG hero", i, " pos=", holders[i].global_position, " staff=", st.global_position if st else null, " parent=", st.get_parent().name if st else "-", " grot=", st.global_rotation if st else Vector3.ZERO)
	print("CAPTURE057_DONE frames=", _frame)
	quit(0)

func _initialize() -> void:
	_run()
