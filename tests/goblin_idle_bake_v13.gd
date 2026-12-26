extends SceneTree
func _initialize(): call_deferred("run")
func run():
 var bad=0
 for id in ["pilot_goblin_scout","pilot_giant_goblin_chief"]:
  var doc=GLTFDocument.new()
  var state=GLTFState.new()
  var err=doc.append_from_file("res://assets/actors/"+id+".glb",state)
  if err!=OK:print("IMPORT FAILED ",err);bad+=1;continue
  var n=doc.generate_scene(state)
  root.add_child(n)
  var sk:Skeleton3D=n.find_child("Skeleton3D",true,false)
  if not sk:
   sk=n.find_children("*","Skeleton3D",true,false)[0]
  var ap:AnimationPlayer=n.find_children("*","AnimationPlayer",true,false)[0]
  ap.play("Idle");ap.seek(0.24,true);sk.force_update_all_bone_transforms()
  for side in ["L","R"]:
   var hi=sk.find_bone("UpperArm_"+side)
   if hi<0: hi=sk.find_bone("UpperArm."+side)
   if hi<0: hi=sk.find_bone(("Left" if side=="L" else "Right")+"UpperArm")
   var li=sk.find_bone("LowerArm_"+side)
   if li<0: li=sk.find_bone("LowerArm."+side)
   if li<0: li=sk.find_bone(("Left" if side=="L" else "Right")+"LowerArm")
   if hi<0 or li<0:
    print("MISSING ",side);bad+=1;continue
   var high:Vector3=n.to_local(sk.global_transform*sk.get_bone_global_pose(hi).origin)
   var low:Vector3=n.to_local(sk.global_transform*sk.get_bone_global_pose(li).origin)
   var drop=high.y-low.y
   print("GODOT_IDLE_ARM ",id," ",side," upper=",high," lower=",low," drop=",drop)
   if drop<0.16:bad+=1
  var foot_i=sk.find_bone("Foot_L")
  if foot_i<0:foot_i=sk.find_bone("Foot.L")
  if foot_i<0:foot_i=sk.find_bone("LeftFoot")
  if foot_i<0:
   bad+=1
  else:
   ap.play("Walk");ap.seek(0.0,true);sk.force_update_all_bone_transforms()
   var start:Vector3=n.to_local(sk.global_transform*sk.get_bone_global_pose(foot_i).origin)
   ap.seek(ap.get_animation("Walk").length*0.35,true);sk.force_update_all_bone_transforms()
   var moving:Vector3=n.to_local(sk.global_transform*sk.get_bone_global_pose(foot_i).origin)
   print("GODOT_WALK_FOOT ",id," displacement=",start.distance_to(moving))
   if start.distance_to(moving)<0.06:bad+=1
  n.queue_free();await process_frame
 print("GODOT_GOBLIN_IDLE_RESULT failures=",bad)
 quit(bad)
