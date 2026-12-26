extends SceneTree
func _initialize():call_deferred("run")
func run():
 var bad=0
 for id in ["b02_10_goblin_archer","b02_11_goblin_shaman","b02_12_goblin_wolf_rider","b02_13_armored_hobgoblin"]:
  var doc=GLTFDocument.new()
  var state=GLTFState.new()
  if doc.append_from_file("res://assets/actors/"+id+".glb",state)!=OK:
   print("B02 LOAD FAILED ",id);bad+=1;continue
  var n=doc.generate_scene(state);root.add_child(n)
  var rigs=n.find_children("*","Skeleton3D",true,false)
  var players=n.find_children("*","AnimationPlayer",true,false)
  if rigs.size()<(2 if id.contains("rider") else 1) or players.is_empty():
   print("B02 RIG FAILED ",id);bad+=1;continue
  var ap:AnimationPlayer=players[0]
  for clip in ["Idle","Walk","Run","Attack","Heavy","Hit","Death"]:
   if not ap.has_animation(clip):bad+=1;print("B02 CLIP MISSING ",id," ",clip)
  for sk:Skeleton3D in rigs:
   var is_wolf=false
   for i in range(sk.get_bone_count()):
    if sk.get_bone_name(i).contains("Wolf"):is_wolf=true;break
   for clip in ["Walk","Attack"]:
    var bone=-1
    for i in range(sk.get_bone_count()):
     var bn=sk.get_bone_name(i)
     if (is_wolf and ((clip=="Walk" and bn.contains("LowerFL")) or (clip=="Attack" and bn.contains("Neck")))) or (not is_wolf and bn.contains("LowerArm")):
      bone=i;break
    if bone<0:bone=sk.get_bone_count()-1
    ap.play(clip);ap.seek(0,true);sk.force_update_all_bone_transforms()
    var a=sk.get_bone_global_pose(bone)
    var moved=0.0
    for fraction in [.20,.35,.48,.70]:
     ap.seek(ap.get_animation(clip).length*fraction,true);sk.force_update_all_bone_transforms()
     var b=sk.get_bone_global_pose(bone)
     moved=maxf(moved,a.origin.distance_to(b.origin)+a.basis.get_rotation_quaternion().angle_to(b.basis.get_rotation_quaternion()))
    print("B02 MOTION ",id," ",sk.get_bone_name(bone)," ",clip," ",moved)
    if moved<.008:bad+=1
   ap.play("Idle");ap.seek(.22,true);sk.force_update_all_bone_transforms()
  print("B02 ASSET ",id," skins=",rigs.size()," clips=",ap.get_animation_list())
  n.queue_free();await process_frame
 print("BATCH02_GOBLIN_RESULT failures=",bad)
 quit(bad)
