extends SceneTree
func _initialize():call_deferred("run")
func run():
 var bad=0
 for id in ["b08_44_eclipse_general_malakor","b08_46_plague_lord","b08_49_royal_demon_guard"]:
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
   var motion=0.0
   for fraction in [.20,.40,.60,.85]:
    ap.seek(len*fraction,true);sk.force_update_all_bone_transforms()
    for j in range(sk.get_bone_count()):
     var p:Transform3D=poses[j];var q=sk.get_bone_global_pose(j)
     motion=maxf(motion,p.origin.distance_to(q.origin)+p.basis.get_rotation_quaternion().angle_to(q.basis.get_rotation_quaternion()))
   print("B08 CLIP ",id," ",clip," motion=",motion)
   if motion<.006:bad+=1
  var extra=[]
  if not id.contains("guard"):extra.append("CapeTail.C")
  if id.contains("plague"):extra.append("CenserSwing")
  for b in extra:
   var si=sk.find_bone(b)
   if si<0:bad+=1;continue
   ap.play("Idle");ap.seek(0,true);sk.force_update_all_bone_transforms()
   var p=sk.get_bone_pose_position(si);var q=sk.get_bone_pose_rotation(si);var moved=0.0
   for fraction in [.20,.40,.60,.80]:
    ap.seek(ap.get_animation("Idle").length*fraction,true);sk.force_update_all_bone_transforms()
    moved=maxf(moved,p.distance_to(sk.get_bone_pose_position(si))+q.angle_to(sk.get_bone_pose_rotation(si)))
   print("B08 LOCAL EXTRA ",id," ",b," motion=",moved)
   if moved<.003:bad+=1
  print("B08 ASSET ",id," bones=",sk.get_bone_count())
  n.queue_free();await process_frame
 print("BATCH08_GENERALS_RESULT failures=",bad)
 quit(bad)
