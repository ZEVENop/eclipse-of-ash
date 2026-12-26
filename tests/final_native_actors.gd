extends SceneTree
var failures:=0
func _initialize()->void:call_deferred("run")
func test(ok:bool,msg:String)->void:
 print("NATIVE23_","PASS" if ok else "FAIL"," ",msg)
 if not ok:failures+=1
func run()->void:
 var data:PackedStringArray=OS.get_environment("NATIVE23_FILES").split("|")
 for f in data:
  var doc:=GLTFDocument.new();var state:=GLTFState.new();var e:=doc.append_from_file(f,state)
  test(e==OK,"raw native Godot import "+f.get_file())
  if e!=OK:continue
  var n:=doc.generate_scene(state) as Node3D;root.add_child(n)
  var sks:=n.find_children("*","Skeleton3D",true,false);var players:=n.find_children("*","AnimationPlayer",true,false);var count:=0
  for m:MeshInstance3D in n.find_children("*","MeshInstance3D",true,false):
   if m.mesh==null:continue
   test(is_instance_valid(m.skin),"actual skinned drawable "+str(m.name))
   for s in m.mesh.get_surface_count():
    var a:Array=m.mesh.surface_get_arrays(s);count+=a[Mesh.ARRAY_INDEX].size()/3
  test(sks.size()>0 and players.size()>0,"actual skeleton and animation player")
  var expected:int=5 if f.get_file().begins_with("b07") else 8
  if expected==5:test(count<16501,"mobile geometry budget "+str(count))
  var p:AnimationPlayer=players[0];test(p.get_animation_list().size()==expected,"exact animation count "+str(expected))
  for name in p.get_animation_list():
   p.play(name);p.seek(p.get_animation(name).length*.3,true)
   for sk:Skeleton3D in sks:sk.force_update_all_bone_transforms()
   for sk:Skeleton3D in sks:
    for i in range(sk.get_bone_count()):test(sk.get_bone_global_pose(i).origin.is_finite(),"bone pose finite") if not sk.get_bone_global_pose(i).origin.is_finite() else 0
  p.stop();n.free();await process_frame
 print("NATIVE23_RESULT ",failures);quit(failures)
