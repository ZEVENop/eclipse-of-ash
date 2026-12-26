extends SceneTree
func _initialize():call_deferred("run")
func run():
 var bad=0
 for id in ["b03_14_risen_skeleton_warrior","b03_15_skeleton_crossbowman","b03_16_crypt_zombie","b03_17_cursed_wraith_banshee","b03_18_bone_knight"]:
  var doc=GLTFDocument.new();var state=GLTFState.new()
  if doc.append_from_file("res://assets/actors/"+id+".glb",state)!=OK:bad+=1;print("B03 LOAD ERROR ",id);continue
  var n=doc.generate_scene(state);root.add_child(n)
  var rigs=n.find_children("*","Skeleton3D",true,false);var players=n.find_children("*","AnimationPlayer",true,false)
  if rigs.is_empty() or players.is_empty():bad+=1;print("B03 RIG ERROR ",id);continue
  var ap:AnimationPlayer=players[0];var sk:Skeleton3D=rigs[0]
  for clip in ["Idle","Walk","Run","Attack","Heavy","Hit","Death"]:
   if not ap.has_animation(clip):bad+=1;print("B03 MISSING ",id," ",clip);continue
   var len=ap.get_animation(clip).length
   var poses=[]
   ap.play(clip);ap.seek(0,true);sk.force_update_all_bone_transforms()
   for j in range(sk.get_bone_count()):poses.append(sk.get_bone_global_pose(j))
   var motion=0.0
   for fraction in [.20,.40,.60,.85]:
    ap.seek(len*fraction,true);sk.force_update_all_bone_transforms()
    for j in range(sk.get_bone_count()):
     var p:Transform3D=poses[j];var q=sk.get_bone_global_pose(j)
     motion=maxf(motion,p.origin.distance_to(q.origin)+p.basis.get_rotation_quaternion().angle_to(q.basis.get_rotation_quaternion()))
   print("B03 CLIP ",id," ",clip," motion=",motion)
   if motion<0.004:bad+=1
  n.queue_free();await process_frame
 print("BATCH03_UNDEAD_RESULT failures=",bad)
 quit(bad)
