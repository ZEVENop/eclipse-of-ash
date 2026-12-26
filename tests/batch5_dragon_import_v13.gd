extends SceneTree
# Direct GLTFDocument native Godot 4.3 verification of authored dragon models.
# Run: godot --headless --path . --script tests/batch5_dragon_import_v13.gd
const MODELS=["b05_29_frost_wyvern_ice_dragon","b05_30_ember_dragon_fire_dragon","b05_31_black_onyx_dragon"]
const REQUIRED=["base","neck1","neck2","jaw_upper","jaw_lower","tail1","tail2","leg_front_foot.L","leg_front_foot.R","leg_front_lower.L","leg_front_lower.R","leg_back_foot.L","leg_back_foot.R","wing_upper.L","wing_upper.R"]
const CLIPS=["idle","walk","move","run","fly","dragon_flying","attack","hit","death"]
func _initialize():call_deferred("_run")
func _run():
	for model in MODELS:
		var doc:=GLTFDocument.new()
		var state:=GLTFState.new()
		var err:=doc.append_from_file("res://assets/actors/"+model+".glb",state)
		assert(err==OK,model)
		var n:Node3D=doc.generate_scene(state)
		root.add_child(n)
		var p:AnimationPlayer=n.find_children("*","AnimationPlayer",true,false)[0]
		var sk:Skeleton3D=n.find_children("*","Skeleton3D",true,false)[0]
		for bone in REQUIRED:assert(sk.find_bone(bone)>=0,model+" missing "+bone)
		for clip in CLIPS:
			assert(p.has_animation(clip),model+" missing "+clip)
			p.play(clip);p.seek(.24,true);p.advance(.05)
		var jaw_idx:=sk.find_bone("jaw_lower")
		var wing_idx:=sk.find_bone("wing_upper.L")
		var foot_idx:=sk.find_bone("leg_back_upper.L")
		p.stop();sk.reset_bone_poses();p.play("idle",0.0);p.seek(0.,true);p.advance(0.)
		await process_frame
		var jaw0:=sk.get_bone_pose_rotation(jaw_idx)
		var wing0:=sk.get_bone_pose_rotation(wing_idx)
		var foot0:=sk.get_bone_pose_rotation(foot_idx)
		p.stop();sk.reset_bone_poses();p.play("attack",0.0);p.seek(p.get_animation("attack").length*.5,true);p.advance(0.)
		await process_frame
		var jaw1:=sk.get_bone_pose_rotation(jaw_idx)
		p.stop();sk.reset_bone_poses();p.play("fly",0.0);p.seek(p.get_animation("fly").length*.25,true);p.advance(0.)
		await process_frame
		var wing1:=sk.get_bone_pose_rotation(wing_idx)
		var foot1:=sk.get_bone_pose_rotation(foot_idx)
		assert(jaw0.angle_to(jaw1)>.20,model+" jaw should open")
		assert(wing0.angle_to(wing1)>.20,model+" wing should flap")
		assert(foot0.angle_to(foot1)>.20,model+" foot should tuck in flight")
		print("DRAGON ACTION PASS ",model," bones ",sk.get_bone_count()," jaw rad ",jaw0.angle_to(jaw1)," wing rad ",wing0.angle_to(wing1)," foot rad ",foot0.angle_to(foot1))
		n.queue_free();await process_frame
	print("PASS 3 native authored dragons, 27 clips, active jaw/wing/foot motion")
	quit()
