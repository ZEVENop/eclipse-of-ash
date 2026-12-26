extends SceneTree
const Main=preload("res://world/monster_main_visual_v13.gd")
const Roster=preload("res://world/monster_roster_v13.gd")
const Actor=preload("res://combat/actor.gd")
var fail:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
	print(("MAIN_VISUAL_PASS " if ok else "MAIN_VISUAL_FAIL ")+msg)
	if not ok:fail+=1
func run():
	var signatures:Dictionary={}
	for i in range(Main.IDS.size()):
		var id:String=Main.IDS[i];var record:Dictionary=Roster.get_record(id)
		var a:=Actor.new();root.add_child(a);a.configure(record.model,record.legacy_kind,record.hp,Vector3(float(i)*4,0,0),record.scale)
		if id in ["flying_witch","void_warlock"]:
			var broom:=MeshInstance3D.new();var rod:=CylinderMesh.new();rod.height=1.7*record.scale;rod.top_radius=.04;rod.bottom_radius=.07;broom.mesh=rod;a.add_child(broom);broom.rotation.x=PI*.5;a.set_meta("broom",broom);a.set_meta("broom_scale",record.scale)
		Main.apply(a,record)
		a.anim(.15,false);await process_frame
		var valid:=a.has_skeleton() and str(a.get_meta("main_visual_v13",""))==id
		var gear_count:=0;var has_bone_attachment:=false;var sane:=true
		for m in a.find_children("*","MeshInstance3D",true,false):
			if not m.name.begins_with("RoleMesh_") and not m.name.begins_with("V13Gear_"):continue
			gear_count+=1
			sane=sane and is_instance_valid(m.mesh) and m.mesh.get_surface_count()>0 and m.global_position.distance_to(a.global_position)<8.0
		for b in a.find_children("*","BoneAttachment3D",true,false):
			if b.name.begins_with("V13Bone_"):has_bone_attachment=true
		var signature:String=a.get_meta("appearance_profile","")
		signatures[signature]=true
		check(valid and gear_count>=2 and has_bone_attachment and sane,id+" actual skeletal model + "+str(gear_count)+" bounded role meshes")
		if id=="undead_knight":
			check(is_instance_valid(a.visual.find_child("King_Head",true,false)) and not a.visual.find_child("King_Head",true,false).visible and ResourceLoader.exists("res://assets/actors/monster_skull_v13.glb"),"Undead knight retains armor but actual skull replaces human head")
		if id=="goblin_archer" or id=="skeleton_archer":check(a.rig.has("ranged"),id+" actual ranged animation alias")
		a.queue_free();await process_frame
	check(signatures.size()==Main.IDS.size(),"All 16 stable unique documented appearance profiles")
	print("MAIN_VISUAL_RESULT ",fail)
	quit(fail)
