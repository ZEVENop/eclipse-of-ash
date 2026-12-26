extends SceneTree
## Exact Godot 4.3 importer verification of generated Batch6/7 GLBs without
## importing editable Blender scenes or needing a live battle/renderer.
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,text:String)->void:
 print(("BATCH_NATIVE_PASS " if ok else "BATCH_NATIVE_FAIL ")+text)
 if not ok:failures+=1
func run()->void:
 var names:Array[String]=["b08_45_magma_colossus","b08_47_fallen_archangel","b08_48_abyssal_wyrm","b08_50_demon_king"]
 for name in names:
  var qa_folder:="batch08"
  var stat_path:String="res://QA/v13/"+qa_folder+"/"+name+"_stats.json"
  var stats:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(stat_path))
  if stats.is_empty():
   ck(false,name+" exact export statistics missing");continue
  var doc:=GLTFDocument.new();var state:=GLTFState.new()
  var status:=doc.append_from_file("res://assets/actors/"+name+".glb",state)
  ck(status==OK,name+" native Godot GLTFDocument import")
  if status!=OK:continue
  var model:Node3D=doc.generate_scene(state)
  root.add_child(model);await process_frame
  var meshes:Array[Node]=model.find_children("*","MeshInstance3D",true,false)
  var rigs:Array[Node]=model.find_children("*","Skeleton3D",true,false)
  var players:Array[Node]=model.find_children("*","AnimationPlayer",true,false)
  ck(meshes.size()==1 and rigs.size()==1 and players.size()==1,name+" one skinned mesh/armature/player")
  if meshes.is_empty() or rigs.is_empty() or players.is_empty():model.queue_free();continue
  var mi:MeshInstance3D=meshes[0]
  var bounds:=mi.global_transform*mi.get_aabb()
  var tri:=0
  for surface in range(mi.mesh.get_surface_count()):
   var arrays:Array=mi.mesh.surface_get_arrays(surface)
   tri+=arrays[Mesh.ARRAY_INDEX].size()/3 if arrays[Mesh.ARRAY_INDEX]!=null else arrays[Mesh.ARRAY_VERTEX].size()/3
  ck(absf(bounds.position.y)<.0001,name+" world ground origin Y=0")
  ck(tri==int(stats.exported_triangles) and tri>=6000 and tri<=12000,name+" exact native tris / major budget "+str(tri))
  var sk:Skeleton3D=rigs[0];var player:AnimationPlayer=players[0]
  ck(sk.get_bone_count()==int(stats.bones),name+" exact "+str(sk.get_bone_count())+" joints")
  var names_actual:=player.get_animation_list()
  var clips:Array[String]=["idle","move","attack","hit","death"]
  if name.contains("demon_king"):clips.append_array(["phase2","phase2_idle","phase2_move","phase2_attack","phase2_hit"])
  ck(names_actual.size()==clips.size(),name+" exact native clip count")
  for clip_name in clips:
   ck(player.has_animation(clip_name),name+" "+clip_name+" named clip")
   if not player.has_animation(clip_name):continue
   var clip:=player.get_animation(clip_name)
   player.play(clip_name);player.seek(0.0,true);sk.force_update_all_bone_transforms()
   var pose0:Array[Transform3D]=[]
   for i in range(sk.get_bone_count()):pose0.append(sk.get_bone_global_pose(i))
   player.seek(clip.length*.42,true);sk.force_update_all_bone_transforms()
   var changed:=0
   for i in range(sk.get_bone_count()):
    if not sk.get_bone_global_pose(i).is_equal_approx(pose0[i]):changed+=1
   ck(changed>=2,name+" "+clip_name+" deforms "+str(changed)+" joints")
  if name.contains("fallen_archangel") or name.contains("demon_king") or name.contains("abyssal_wyrm"):
   ck(sk.find_bone("wing.L")>=0 and sk.find_bone("wingtip.R")>=0,name+" independent animated wing joints")
  if name.contains("demon_king") or name.contains("abyssal_wyrm"):
   ck(sk.find_bone("wingfinger.L.0")>=0 and sk.find_bone("wingfinger.R.3")>=0,name+" independently rigged wing fingers")
  if name.contains("demon_king") and player.has_animation("phase2_idle"):
   var wing_id:=sk.find_bone("wing.L")
   player.play("idle");player.seek(.20,true);sk.force_update_all_bone_transforms()
   var fold_pose:=sk.get_bone_pose_rotation(wing_id)
   player.play("phase2_idle");player.seek(.20,true);sk.force_update_all_bone_transforms()
   var open_pose:=sk.get_bone_pose_rotation(wing_id)
   ck(fold_pose.angle_to(open_pose)>.40,name+" phase2 wing stays distinctly unfolded")
  if name.contains("abyssal_wyrm"):
   ck(sk.find_bone("jaw")>=0 and sk.find_bone("body.12")>=0 and sk.find_bone("neck.0")>=0,name+" serpent spine chain and movable jaw")
  print("BATCH_NATIVE_METRIC ",name," tris=",tri," bones=",sk.get_bone_count()," height=",bounds.size.y)
  player.stop();model.queue_free();await process_frame
 print("BATCH_NATIVE_RESULT ",failures)
 quit(failures)
