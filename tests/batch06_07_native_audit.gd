extends SceneTree
## Exact Godot 4.3 importer verification of generated Batch6/7 GLBs without
## importing editable Blender scenes or needing a live battle/renderer.
var failures:=0
func _initialize()->void:call_deferred("run")
func ck(ok:bool,text:String)->void:
 print(("BATCH_NATIVE_PASS " if ok else "BATCH_NATIVE_FAIL ")+text)
 if not ok:failures+=1
func run()->void:
 var names:=["b06_32_ash_imp","b06_33_hellhound","b06_34_blood_fiend","b06_35_obsidian_gargoyle","b06_36_shadow_stalker"]
 if "--batch7" in OS.get_cmdline_user_args():
  names=["b07_37_abyssal_knight","b07_38_brimstone_brute","b07_39_hellfire_warlock","b07_40_soul_reaper","b07_41_crimson_banshee","b07_42_void_eye_beholder","b07_43_cerberus"]
 for name in names:
  var qa_folder:="batch07" if name.begins_with("b07") else "batch06"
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
  var elite:bool=name.contains("abyssal_knight") or name.contains("brimstone_brute") or name.contains("soul_reaper") or name.contains("crimson_banshee") or name.contains("cerberus")
  ck(tri==int(stats.exported_triangles) and (tri>=3000 and tri<=5500 if elite else tri>=800 and tri<=2500),name+" exact native tris / tier budget "+str(tri))
  var sk:Skeleton3D=rigs[0];var player:AnimationPlayer=players[0]
  ck(sk.get_bone_count()==int(stats.bones),name+" exact "+str(sk.get_bone_count())+" joints")
  var names_actual:=player.get_animation_list()
  ck(names_actual.size()==5,name+" exactly five native clips")
  for clip_name in ["idle","move","attack","hit","death"]:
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
  if name.contains("ash_imp") or name.contains("gargoyle"):
   ck(sk.find_bone("wing.L")>=0 and sk.find_bone("wingtip.R")>=0,name+" independent animated wing joints")
  if name.contains("hellhound"):
   ck(sk.find_bone("front.L.upper")>=0 and sk.find_bone("hind.R.paw")>=0 and sk.find_bone("jaw")>=0,name+" true quadruped limbs and jaw")
  if name.contains("cerberus"):
   ck(sk.find_bone("head")>=0 and sk.find_bone("head.L")>=0 and sk.find_bone("head.R")>=0 and sk.find_bone("jaw")>=0 and sk.find_bone("jaw.L")>=0 and sk.find_bone("jaw.R")>=0,name+" three independent head and jaw rigs")
  if name.contains("void_eye"):
   ck(sk.find_bone("stalk.0")>=0 and sk.find_bone("stalk.5")>=0 and sk.find_bone("eye.5")>=0 and sk.find_bone("iris")>=0,name+" independent central iris and six eye stalk rigs")
  print("BATCH_NATIVE_METRIC ",name," tris=",tri," bones=",sk.get_bone_count()," height=",bounds.size.y)
  player.stop();model.queue_free();await process_frame
 print("BATCH_NATIVE_RESULT ",failures)
 quit(failures)
