extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func test(ok:bool,msg:String)->void:
 print(("WANDERER_PASS " if ok else "WANDERER_FAIL ")+msg)
 if not ok:failures+=1
func assets(path:String)->Node3D:
 var p:=load(path) as PackedScene
 if not is_instance_valid(p):return null
 var n:=p.instantiate() as Node3D
 root.add_child(n)
 return n
func run():
 var preview_panel:Control=load("res://ui/class_preview.gd").new()
 for c in ["mage","elf"]:
  var src:=assets("res://assets/actors/"+c+".glb")
  var hero:=assets("res://assets/actors/player_v22/"+c+".glb")
  test(is_instance_valid(src) and is_instance_valid(hero),"source and hero-only mesh load "+c)
  if not is_instance_valid(src) or not is_instance_valid(hero):continue
  var orig_sk:=src.find_children("*","Skeleton3D",true,false).front() as Skeleton3D
  var hero_sk:=hero.find_children("*","Skeleton3D",true,false).front() as Skeleton3D
  var orig_anim:=src.find_children("*","AnimationPlayer",true,false).front() as AnimationPlayer
  var hero_anim:=hero.find_children("*","AnimationPlayer",true,false).front() as AnimationPlayer
  test(orig_sk.get_bone_count()==hero_sk.get_bone_count(),"bone count unchanged "+c)
  var identical:=true
  for i in range(orig_sk.get_bone_count()):
   identical=identical and orig_sk.get_bone_name(i)==hero_sk.get_bone_name(i) and orig_sk.get_bone_rest(i).is_equal_approx(hero_sk.get_bone_rest(i))
  test(identical,"all actual rest transforms identical "+c)
  test(orig_anim.get_animation_list()==hero_anim.get_animation_list() and hero_anim.get_animation_list().size()==26,"all 26 original action names preserved "+c)
  var equipment:="V22PilgrimShoulderMantle" if c=="mage" else "V22RangerCarryHarness"
  var item:="ArcaneStaff" if c=="mage" else "KaelLongbow"
  var mesh:=hero.find_child(equipment,true,false) as MeshInstance3D
  test(is_instance_valid(mesh) and is_instance_valid(mesh.skin) and mesh.mesh.get_surface_count()<=11,"full redesigned tailoring rig-weighted within 11 material surfaces "+c)
  test(src.find_child(equipment,true,false)==null and is_instance_valid(hero.find_child(item,true,false)),"shared original unaffected; weapon preserved "+c)
  var old_item:=src.find_child(item,true,false) as Node3D
  var new_item:=hero.find_child(item,true,false) as Node3D
  test(old_item.transform.is_equal_approx(new_item.transform),"weapon node transform preserved despite corrected palm geometry "+c)
  if c=="elf":
   var string_mesh:=hero.find_child("KaelBowString",true,false) as MeshInstance3D
   test(is_instance_valid(string_mesh) and is_instance_valid(string_mesh.skin),"independent real bow string on same skeleton")
  var surfaces:=0
  var triangle_count:=0
  for node in hero.find_children("*","MeshInstance3D",true,false):
   var draw:=node as MeshInstance3D
   if not draw.mesh:continue
   surfaces+=draw.mesh.get_surface_count()
   for i in draw.mesh.get_surface_count():
    var a:=draw.mesh.surface_get_arrays(i)
    if a.size()>Mesh.ARRAY_INDEX and a[Mesh.ARRAY_INDEX]!=null:triangle_count+=a[Mesh.ARRAY_INDEX].size()/3
  test(surfaces<=36 and triangle_count<=27000,"bounded mobile geometry %s: %d surfaces %d triangles"%[c,surfaces,triangle_count])
  var found:=false
  for m in hero.find_children("*","MeshInstance3D",true,false):
   if m.name=="V22AdultHeroPortrait":
    for surface in m.mesh.get_surface_count():
     var mat:=m.mesh.surface_get_material(surface) as StandardMaterial3D
     if mat and mat.resource_name.contains("weathered natural skin"):found=mat.metallic==0.0 and mat.roughness>.7 and mat.normal_enabled
  test(found,"skin is matte non-metallic "+c)
  var path:String="res://assets/actors/player_v22/previews/"+c+".glb"
  test(preview_panel._asset_path(c)==path,"selector resolves hero-only asset "+c)
  var preview:=assets(path)
  test(is_instance_valid(preview) and is_instance_valid(preview.find_child(equipment,true,false)),"selector-specific actual costume asset "+c)
  if is_instance_valid(preview):
   var pa:=preview.find_children("*","AnimationPlayer",true,false).front() as AnimationPlayer
   test(pa.get_animation_list().size()==1,"selector retains single idle clip "+c)
   preview.free()
  src.free();hero.free()
 preview_panel.free()
 print("WANDERER_RESULT ",failures)
 quit(failures)
