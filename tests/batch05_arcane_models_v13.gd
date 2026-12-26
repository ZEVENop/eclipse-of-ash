extends SceneTree
func _initialize():call_deferred("run")
func run():
 var bad=0
 for id in ["b05_25_coven_witch","b05_26_dark_warlock","b05_27_necromancer","b05_28_hollow_winged_knight"]:
  var doc=GLTFDocument.new();var state=GLTFState.new()
  if doc.append_from_file("res://assets/actors/"+id+".glb",state)!=OK:bad+=1;continue
  var n=doc.generate_scene(state);root.add_child(n)
  var rigs=n.find_children("*","Skeleton3D",true,false);var players=n.find_children("*","AnimationPlayer",true,false)
  if rigs.is_empty() or players.is_empty():bad+=1;continue
  var ap:AnimationPlayer=players[0];var sk:Skeleton3D=rigs[0]
  for clip in ["Idle","Walk","Run","Attack","Heavy","Hit","Death"]:
   if not ap.has_animation(clip):bad+=1;print("MISSING ",id," ",clip);continue
   var len=ap.get_animation(clip).length
   ap.play(clip);ap.seek(0,true);sk.force_update_all_bone_transforms()
   var poses=[]
   for j in range(sk.get_bone_count()):poses.append(sk.get_bone_global_pose(j))
   var motion=0.0;var extra_motion=0.0
   for fraction in [.20,.40,.60,.85]:
    ap.seek(len*fraction,true);sk.force_update_all_bone_transforms()
    for j in range(sk.get_bone_count()):
     var p:Transform3D=poses[j];var q=sk.get_bone_global_pose(j)
     var d=p.origin.distance_to(q.origin)+p.basis.get_rotation_quaternion().angle_to(q.basis.get_rotation_quaternion())
     motion=maxf(motion,d)
     var bone=sk.get_bone_name(j)
     if bone.contains("Wing") or bone.contains("FloatingBook") or bone.contains("Cloth"):extra_motion=maxf(extra_motion,d)
   print("B05 CLIP ",id," ",clip," skeleton=",motion," extra=",extra_motion)
   if motion<.006 or extra_motion<.003:bad+=1
  var special="WingFinger0.L" if id.contains("winged") else "FloatingBook" if id.contains("warlock") else "Cloth0"
  var si=sk.find_bone(special)
  if si<0:bad+=1;print("MISSING SPECIAL ",id," ",special)
  else:
   ap.play("Idle");ap.seek(0,true);sk.force_update_all_bone_transforms()
   var p=sk.get_bone_pose_position(si);var q=sk.get_bone_pose_rotation(si)
   var local_move=0.0
   for fraction in [.22,.48,.70]:
    ap.seek(ap.get_animation("Idle").length*fraction,true);sk.force_update_all_bone_transforms()
    local_move=maxf(local_move,p.distance_to(sk.get_bone_pose_position(si))+q.angle_to(sk.get_bone_pose_rotation(si)))
   print("B05 LOCAL EXTRA ",id," ",special," motion=",local_move)
   if local_move<.003:bad+=1
  print("B05 ASSET ",id," bones=",sk.get_bone_count())
  n.queue_free();await process_frame
 print("BATCH05_ARCANE_RESULT failures=",bad)
 quit(bad)
