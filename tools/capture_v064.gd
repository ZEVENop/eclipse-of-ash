extends SceneTree
## v0.6.4 revert preview: original four Godot procedural heroes
## (Knight/Mage/Elf/Dwarf) jointed walk, Graphics Light bright.
const LocomotionScript := preload("res://scripts/characters/locomotion.gd")
var _dir: String
var _frame := 0

func _initialize() -> void:
	_run()

func _run() -> void:
	_dir = ProjectSettings.globalize_path("res://") + "../shots064"
	DirAccess.make_dir_recursive_absolute(_dir)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.35, 0.62, 0.95)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 0.97, 0.9)
	e.ambient_light_energy = 1.15
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.35
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(90, 40)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.34, 0.52, 0.28)
	plane.material = gm
	ground.mesh = plane
	world.add_child(ground)
	for i in range(-14, 15):
		var mark := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.07, 0.02, 9.0)
		var mm := StandardMaterial3D.new()
		mm.albedo_color = Color(0.85, 0.78, 0.58)
		bm.material = mm
		mark.mesh = bm
		mark.position = Vector3(float(i), 0.01, 0)
		world.add_child(mark)
	var classes := ["knight", "mage", "elf", "dwarf"]
	var holders: Array = []
	var locos: Array = []
	for i in classes.size():
		var h := Node3D.new()
		h.position = Vector3(-5.0, 0, -2.7 + float(i) * 1.8)
		h.rotation.y = -PI / 2.0
		world.add_child(h)
		holders.append(h)
		var model := ClassVisuals.build_class_model(classes[i], h,
			{"weapon_tier": 1, "armor_tier": 1})
		var loco = LocomotionScript.new()
		loco.setup(model, {"amplitude_scale": 1.0})
		locos.append(loco)
	var cam := Camera3D.new()
	cam.fov = 40
	world.add_child(cam)
	cam.current = true
	var speed := 2.6
	for step in 96:
		for i in holders.size():
			locos[i].update(1.0 / 24.0, speed, true, 0.0, {})
			holders[i].position.x += speed / 24.0
		cam.look_at_from_position(
			Vector3(holders[0].position.x - 2.2, 1.75, -5.6),
			Vector3(holders[0].position.x, 0.92, 0))
		for j in 2:
			await process_frame
		if step >= 12:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(
				_dir + "/seq_%04d.png" % _frame)
			_frame += 1
	cam.look_at_from_position(holders[0].position + Vector3(-4.2, 1.7, -4.5),
		holders[0].position + Vector3(0, 0.95, 1.2))
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_dir + "/heroes.png")
	print("CAPTURE064_DONE frames=", _frame)
	quit(0)
