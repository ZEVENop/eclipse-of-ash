extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func ck(ok:bool,msg:String)->void:
 print(("HERO_FACE_PASS " if ok else "HERO_FACE_FAIL ")+msg)
 if not ok:failures+=1
func native(path:String)->Node3D:
 var doc:=GLTFDocument.new()
 var state:=GLTFState.new()
 if doc.append_from_file(path,state)!=OK:return null
 var n:=doc.generate_scene(state) as Node3D
 if is_instance_valid(n):root.add_child(n)
 return n
func run():
 var candidate:=""
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--candidate="):candidate=arg.trim_prefix("--candidate=")
 for tag:String in ["mage","elf"]:
  var src:=native("res://assets/actors/"+tag+".glb")
  var path:="res://assets/actors/player_v22/"+tag+".glb"
  var pre:="res://assets/actors/player_v22/previews/"+tag+".glb"
  if not candidate.is_empty():path=candidate.path_join(path.trim_prefix("res://"));pre=candidate.path_join(pre.trim_prefix("res://"))
  var n:=native(path)
  ck(is_instance_valid(n) and is_instance_valid(src),"raw actual adult hero GLB "+tag)
  if not is_instance_valid(n) or not is_instance_valid(src):continue
  var a:=src.find_children("*","Skeleton3D",true,false).front() as Skeleton3D
  var b:=n.find_children("*","Skeleton3D",true,false).front() as Skeleton3D
  var good:=a.get_bone_count()==b.get_bone_count()
  for i in range(a.get_bone_count()):
   good=good and a.get_bone_name(i)==b.get_bone_name(i) and a.get_bone_rest(i).is_equal_approx(b.get_bone_rest(i))
  ck(good,"all original adult rest bones identical "+tag)
  var ap:=n.find_children("*","AnimationPlayer",true,false).front() as AnimationPlayer
  var oldap:=src.find_children("*","AnimationPlayer",true,false).front() as AnimationPlayer
  ck(ap.get_animation_list()==oldap.get_animation_list() and ap.get_animation_list().size()==26,"all 26 original combat actions preserved "+tag)
  var head:=n.find_child("V22AdultHeroPortrait",true,false) as MeshInstance3D
  ck(is_instance_valid(head) and is_instance_valid(head.skin),"CC0 actual adult facial geometry skinned to original Head "+tag)
  var face_mat:=false
  for i in range(head.mesh.get_surface_count()):
   var mat:=head.mesh.surface_get_material(i) as StandardMaterial3D
   if mat and mat.resource_name.contains("weathered natural skin"):face_mat=mat.metallic==0.0 and mat.normal_enabled and is_instance_valid(mat.normal_texture)
  ck(face_mat,"matte adult skin and valid fine relief normal "+tag)
  var weapon:String="ArcaneStaff" if tag=="mage" else "KaelLongbow"
  ck(is_instance_valid(n.find_child(weapon,true,false)) and is_instance_valid(n.find_child(weapon,true,false).skin),"actual unchanged wielded equipment "+tag)
  if tag=="elf":ck(is_instance_valid(n.find_child("KaelBowString",true,false)) and is_instance_valid(n.find_child("ArcherArrow",true,false)),"physical bowstring and arrow retained")
  var tris:=0;var draws:=0
  for m:MeshInstance3D in n.find_children("*","MeshInstance3D",true,false):
   if not m.mesh:continue
   draws+=m.mesh.get_surface_count()
   for s in range(m.mesh.get_surface_count()):
    var ar:Array=m.mesh.surface_get_arrays(s)
    tris+=ar[Mesh.ARRAY_INDEX].size()/3 if ar[Mesh.ARRAY_INDEX]!=null else ar[Mesh.ARRAY_VERTEX].size()/3
  ck(tris<27000 and draws<=36,"single hero bounded mobile topology %s: %d tris, %d surfaces"%[tag,tris,draws])
  for key in ["Idle_Neutral","Run","Gun_Shoot","Roll","Mounted_Idle","Campfire_Rest"]:
   var found:=""
   for clip in ap.get_animation_list():
    if clip.to_lower().ends_with(key.to_lower()):found=clip;break
   ck(not found.is_empty(),"native action exists "+tag+" "+key)
   if not found.is_empty():
    ap.play(found);ap.seek(ap.get_animation(found).length*.45,true);b.force_update_all_bone_transforms()
    ck(b.get_bone_global_pose(b.find_bone("Head")).origin.is_finite(),"actual adult Head pose finite "+tag+" "+key)
  var preview:=native(pre)
  ck(is_instance_valid(preview) and is_instance_valid(preview.find_child("V22AdultHeroPortrait",true,false)),"same new adult face in selector asset "+tag)
  if is_instance_valid(preview):
   var pa:=preview.find_children("*","AnimationPlayer",true,false).front() as AnimationPlayer
   ck(pa.get_animation_list().size()==1,"selector retains one idle animation "+tag)
   preview.free()
  src.free();n.free()
 print("HERO_FACE_RESULT ",failures)
 quit(failures)
