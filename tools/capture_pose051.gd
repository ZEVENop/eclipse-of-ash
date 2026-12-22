extends SceneTree
func _initialize() -> void: _run()
func _run() -> void:
	var world := Node3D.new(); root.add_child(world)
	var env := WorldEnvironment.new(); var e := Environment.new()
	e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.16,0.17,0.22)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.8,0.82,0.9); e.ambient_light_energy = 1.1
	env.environment = e; world.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45,-30,0); sun.light_energy = 1.6; world.add_child(sun)
	var ground := MeshInstance3D.new(); var plane := PlaneMesh.new(); plane.size = Vector2(40,40)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.28,0.26,0.22); plane.material = gm
	ground.mesh = plane; world.add_child(ground)
	# Knight no rotation, props scaled 0.01 in bone space
	var holder := Node3D.new(); holder.position = Vector3(-1.2,0,0); world.add_child(holder)
	var knight = (load("res://assets/models/adult_heroes/KnightCharacter.glb") as PackedScene).instantiate() as Node3D
	knight.scale = Vector3.ONE * 0.325
	holder.add_child(knight)
	var skel := knight.find_child("Skeleton3D", true, false) as Skeleton3D
	for def in [["Head","Knight_Helmet1",0.01],["Torso","Knight_ShoulderPads",0.01],["Palm.R","Knight_Sword",0.0075]]:
		var att := BoneAttachment3D.new(); att.bone_name = def[0]; skel.add_child(att)
		var prop = (load("res://assets/models/adult_heroes/"+def[1]+".glb") as PackedScene).instantiate() as Node3D
		prop.scale = Vector3.ONE * float(def[2]); att.add_child(prop)
	var ap := knight.find_child("AnimationPlayer", true, false) as AnimationPlayer
	ap.play("HumanArmature|Idle_swordRight")
	# King arm pose test: rotate UpperArm bones
	var holder2 := Node3D.new(); holder2.position = Vector3(1.2,0,0); world.add_child(holder2)
	var king = (load("res://assets/models/adult_heroes/NPC_King.glb") as PackedScene).instantiate() as Node3D
	king.rotation.y = PI
	holder2.add_child(king)
	var kskel := king.find_child("Skeleton3D", true, false) as Skeleton3D
	for side in ["L","R"]:
		var i := kskel.find_bone("UpperArm."+side)
		print(side, " rest rot=", kskel.get_bone_rest(i).basis.get_euler())
		var q := Quaternion(Vector3(0,0,1), deg_to_rad(70.0 if side=="L" else -70.0))
		kskel.set_bone_pose_rotation(i, q * kskel.get_bone_rest(i).basis.get_rotation_quaternion())
	var cam := Camera3D.new(); cam.fov = 40; world.add_child(cam)
	cam.look_at_from_position(Vector3(0,1.3,-4.6), Vector3(0,0.95,0))
	for i in 20: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(ProjectSettings.globalize_path("res://")+"../shots051/pose_test.png")
	print("POSE051_DONE")
	quit(0)
