extends SceneTree
var errors:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print("BH_PLATE_","PASS" if ok else "FAIL"," ",msg)
 if not ok:errors+=1
func width(mesh:MeshInstance3D)->float:
 var lo:=INF;var hi:=-INF
 for i in mesh.mesh.get_surface_count():
  if not str(mesh.get_active_material(i).resource_name).contains("Forged Longsword Bevel"):continue
  var a:PackedVector3Array=mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
  for v in a:lo=minf(lo,v.x);hi=maxf(hi,v.x)
 return hi-lo
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 var credit:=false;var source:=false
 for l:Label in g.ui.menu.find_children("*","Label",true,false):
  if l.text.contains("Horse anatomy: b2przemo") and l.text.contains("CC BY 3.0"):credit=true
  if l.text.contains("blendswap.com/blends/view/76528") and l.text.contains("creativecommons.org/licenses/by/3.0"):source=true
 check(credit and source and FileAccess.file_exists("res://assets/credits/horse_b2przemo.txt"),"In-menu original artist/license/source and included export credit")
 g.start_game(false,false);g.set_physics_process(false);g._select_class("swordsman");await physics_frame
 var hero:Node3D=g.hero;var body:MeshInstance3D=hero.visual.find_child("ForgedHeroBody",true,false)
 var valid_steel:=false;var valid_edge:=false
 for i in body.mesh.get_surface_count():
  var m:=body.get_active_material(i) as StandardMaterial3D
  if m.resource_name=="Knight steel":valid_steel=m.albedo_texture!=null and m.albedo_texture.resource_path.contains("CobaltKnight_BH") and m.metallic>.5
  if m.resource_name=="Knight edge":valid_edge=m.albedo_texture!=null and m.albedo_texture.resource_path.contains("CobaltKnight_BH")
 check(valid_steel and valid_edge,"Native readable original steel/edge PBR assets loaded")
 var fpp:MeshInstance3D=g.view_weapon.get_child(0)
 var wide:=width(fpp);var box:AABB=g.view_weapon.get_meta("authored_aabb")
 check(wide>.106 and wide<.116,"Actual 11 cm broad blade, real FPP fullered geometry")
 check(absf(box.size.y-1.3678)<.001 and absf(hero.weighted_melee.blade_length-1.1028)<.001,"Exact original physical grip/reach/longitudinal length/contact")
 check(hero.rig.skeleton.get_bone_count()==79 and hero.rig.available.size()>=26 and hero.knight_mantle!=null,"Same native adult Knight rig/26 source actions and cloak")
 print("BH_PLATE_RESULT ",errors," measured_width=",wide," FPP=",box.size.y," reach=",hero.weighted_melee.blade_length)
 g.queue_free();await process_frame;quit(errors)
