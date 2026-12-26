extends SceneTree
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,text:String)->void:
 print(("ABYSSAL_PASS " if ok else "ABYSSAL_FAIL ")+text)
 if not ok:failures+=1
func run()->void:
 var doc:=GLTFDocument.new();var state:=GLTFState.new()
 var status:=doc.append_from_file("res://assets/actors/pilot_abyssal_demon_grunt.glb",state)
 ck(status==OK,"Godot native GLTFDocument imported exported GLB")
 if status!=OK:quit(1);return
 var model:Node3D=doc.generate_scene(state)
 root.add_child(model);await process_frame
 var meshes:Array[Node]=model.find_children("*","MeshInstance3D",true,false)
 var rigs:Array[Node]=model.find_children("*","Skeleton3D",true,false)
 var players:Array[Node]=model.find_children("*","AnimationPlayer",true,false)
 ck(meshes.size()==1,"One imported skinned MeshInstance3D")
 ck(rigs.size()==1 and rigs[0].get_bone_count()==18,"18 actual imported armature bones")
 ck(players.size()==1,"Animation player exists")
 if meshes.is_empty() or rigs.is_empty() or players.is_empty():quit(1);return
 var mi:MeshInstance3D=meshes[0]
 var bounds:=mi.global_transform*mi.get_aabb()
 print("ABYSSAL_BOUNDS ",bounds.position," ",bounds.size)
 ck(absf(bounds.position.y)<.0001,"Actual Godot world-space ground origin Y=0")
 ck(absf(bounds.size.y-2.68739)<.001,"Actual character height 2.687m")
 var tri:=0
 for surface in range(mi.mesh.get_surface_count()):
  var arrays:Array=mi.mesh.surface_get_arrays(surface)
  tri+=arrays[Mesh.ARRAY_INDEX].size()/3 if arrays[Mesh.ARRAY_INDEX]!=null else arrays[Mesh.ARRAY_VERTEX].size()/3
 ck(tri==2494,"Exact Godot imported triangles 2494")
 var sk:Skeleton3D=rigs[0];var player:AnimationPlayer=players[0]
 var names:=player.get_animation_list()
 print("ABYSSAL_ANIMATIONS ",names)
 for name in ["idle","move","attack","hit","death"]:
  ck(player.has_animation(name),name+" named animation")
  if not player.has_animation(name):continue
  var clip:=player.get_animation(name)
  player.play(name);player.seek(0.0,true);sk.force_update_all_bone_transforms()
  var pose0:Array[Transform3D]=[]
  for i in range(sk.get_bone_count()):pose0.append(sk.get_bone_global_pose(i))
  player.seek(clip.length*.42,true);sk.force_update_all_bone_transforms()
  var changed:=0
  for i in range(sk.get_bone_count()):
   if not sk.get_bone_global_pose(i).is_equal_approx(pose0[i]):changed+=1
  ck(changed>=2,name+" actual moving skeletal pose, "+str(changed)+" bones")
  print("ABYSSAL_CLIP ",name," length=",clip.length," tracks=",clip.get_track_count())
 player.stop();model.queue_free();await process_frame
 print("ABYSSAL_RESULT ",failures);quit(failures)
