extends SceneTree
const BASE="res://assets/actors/"
func _initialize():call_deferred("_run")
func _run():
	for model in ["pilot_water_slime","pilot_golden_slime","pilot_giant_slime_king"]:
		var doc:=GLTFDocument.new()
		var state:=GLTFState.new()
		var error:=doc.append_from_file(BASE+model+".glb",state)
		if error!=OK:
			push_error("IMPORT FAILED "+model);quit(1);return
		var n:Node3D=doc.generate_scene(state)
		root.add_child(n)
		var skeletons:Array=n.find_children("*","Skeleton3D",true,false)
		var anims:Array=n.find_children("*","AnimationPlayer",true,false)
		if skeletons.is_empty() or anims.is_empty():
			push_error("MISSING ANIMS OR RIG "+model);quit(1);return
		var skel:Skeleton3D=skeletons[0]
		var player:AnimationPlayer=anims[0]
		var list:PackedStringArray=player.get_animation_list()
		for clip in ["idle","walk","run","attack","hit","death"]:
			if not player.has_animation(clip):
				push_error("MISSING CLIP "+model+" "+clip);quit(1);return
			player.play(clip);player.seek(.15,true);player.advance(.05)
		player.play("idle");player.seek(0,true);player.advance(.1)
		print("GODOT PILOT PASS ",model," skeleton bones=",skel.get_bone_count()," animations=",list)
		n.queue_free()
		await process_frame
	print("3/3 Blender pilot imports and 18 animation clips played")
	quit()
