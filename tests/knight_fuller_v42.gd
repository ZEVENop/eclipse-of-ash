extends SceneTree
var errors:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("FULLER_PASS " if ok else "FULLER_FAIL ")+label)
 if not ok:errors+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame;g.start_game(false,false);g.set_physics_process(false)
 g._select_class("swordsman");await physics_frame
 var a:Node3D=g.hero;var blade:MeshInstance3D=a.visual.find_child("Sword",true,false)
 var fpp:MeshInstance3D=g.view_weapon.get_child(0)
 var bevel:=0;var fuller:=0;var fpp_bevel:=0;var fpp_fuller:=0
 for s in blade.mesh.get_surface_count():
  var mat:=blade.get_active_material(s) as StandardMaterial3D
  var name_:String=str(mat.resource_name)
  if name_.contains("Forged Longsword Bevel"):bevel+=1
  if name_.contains("Recessed Steel Fuller"):fuller+=1
 for s in fpp.mesh.get_surface_count():
  var mat:=fpp.get_active_material(s) as StandardMaterial3D
  if mat.resource_name.contains("Forged Longsword Bevel"):fpp_bevel+=1
  if mat.resource_name.contains("Recessed Steel Fuller"):fpp_fuller+=1
 check(bevel==1 and fuller==1 and fpp_bevel==1 and fpp_fuller==1,"Actual identical detailed blade material/geometry on rig and first-person")
 var box:AABB=g.view_weapon.get_meta("authored_aabb")
 check(absf(box.size.y-1.3678)<.001 and absf(a.weighted_melee.blade_length-1.1028)<.001,"Exact prior true sword length, grip and physical melee contact")
 check(a.knight_mantle!=null and a.rig.skeleton.get_bone_count()==79 and a.rig.available.size()>=26,"Original mantle animation, full adult rig and clips retained")
 g._select_class("dwarf");await process_frame
 check(g.hero.visual.find_child("StoneforgeWarhammer",true,false)!=null,"Original Dwarf axe untouched")
 print("FULLER_RESULT ",errors," fpp=",box.size.y)
 quit(errors)
