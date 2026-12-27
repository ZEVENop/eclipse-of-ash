extends SceneTree
const FINISH=preload("res://combat/fallen_finish_v101.gd")
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,detail:String):
 print(("FORGE115_PASS " if ok else "FORGE115_FAIL ")+detail)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func check_actor(actor:Node3D,label:String):
 var mats={}
 var source_mats={}
 var marks:=0
 var preserved:=true
 for n in actor.visual.find_children("*","MeshInstance3D",true,false):
  for i in range(n.mesh.get_surface_count()):
   var active:StandardMaterial3D=n.get_active_material(i)
   var source:StandardMaterial3D=n.mesh.surface_get_material(i)
   if not is_instance_valid(active) or not active.has_meta("fallen_ash_finish"):continue
   marks+=1;mats[active.resource_name]=active;source_mats[source.resource_name]=source
   if source==active or source.has_meta("fallen_ash_finish"):preserved=false
 check(mats.size()==11 and preserved,label+" original 11 private shared variants; no original material changed")
 var map_names=["Knight steel","Knight edge","Knight trim","Fallen Knight · CC0 plate armor","Fallen Knight · tempered scanned steel"]
 var exact:=true
 for key in map_names:
  var m:StandardMaterial3D=mats.get(key);var source:StandardMaterial3D=source_mats.get(key)
  if not is_instance_valid(m) or not is_instance_valid(source) or not is_instance_valid(m.roughness_texture):
   print("FORGE115_DEBUG missing ",label," ",key," ",m," ",source);exact=false;continue
  var im:Image=m.roughness_texture.get_image().duplicate();var original:Image=source.roughness_texture.get_image().duplicate()
  if not m.roughness_texture.resource_path.contains("fallen_forged_") or im.get_width()!=512 or im.get_mipmap_count()!=9:
   print("FORGE115_DEBUG image ",label," ",key," ",m.roughness_texture.resource_path," ",im.get_width()," ",im.get_mipmap_count());exact=false
  if m.roughness_texture_channel!=BaseMaterial3D.TEXTURE_CHANNEL_RED or m.metallic_texture!=source.metallic_texture or m.normal_texture!=source.normal_texture or m.albedo_texture!=source.albedo_texture:
   print("FORGE115_DEBUG map ",label," ",key," channel ",m.roughness_texture_channel," metallic ",m.metallic_texture==source.metallic_texture," normal ",m.normal_texture==source.normal_texture," color ",m.albedo_texture==source.albedo_texture," active ",m.albedo_texture," source ",source.albedo_texture);exact=false
  im.resize(16,16);original.resize(16,16)
  var newer:=0.;var older:=0.
  for x in range(16):
   for y in range(16):newer+=im.get_pixel(x,y).r;older+=original.get_pixel(x,y).g
  if newer<=older+15.:
   print("FORGE115_DEBUG rough ",label," ",key," new ",newer," old ",older);exact=false
 check(exact,label+" five actual compact roughness maps broaden existing scan variation; original metal/normal/color unchanged")
 var wool:StandardMaterial3D=mats.get("Fallen Knight · muted oxblood wool")
 check(is_instance_valid(wool) and wool.albedo_texture.resource_path.ends_with("fallen_forged_oxblood.png") and wool.albedo_texture.get_image().get_mipmap_count()==9 and wool.metallic==0. and wool.roughness>.97,label+" actual woven oxblood tabard is non-metallic")
 var sword:StandardMaterial3D=mats.get("Knight Forged Longsword Bevel")
 check(is_instance_valid(sword) and sword.roughness_texture==source_mats[sword.resource_name].roughness_texture,label+" blade keeps original sharp metal maps")
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 var original_bones:int=g.hero.rig.skeleton.get_bone_count()
 check(not g.hero.has_meta("fallen_ash_finish_materials"),"Original legacy Cobalt unchanged")
 var start:Button
 for n in g.ui.menu.find_children("*","Button",true,false):
  if n.text=="NEW GAME  ·  STORY MISSION":start=n
 start.pressed.emit();g.ui.preview_selected_class("swordsman");await frames(2)
 check_actor(g.ui.class_preview.actor,"Actual class preview")
 g.ui.confirm_class();await frames(5)
 check_actor(g.hero,"Actual guided player")
 check(g.hero.visual.scene_file_path.ends_with("/fallen_knight.glb") and g.hero.rig.skeleton.get_bone_count()==original_bones and g.hero.weighted_melee.valid and g.hero.foot_plant!=null,"Original guided mesh, skeleton, combat and foot rig unchanged")
 g._save_checkpoint(true);g._load_checkpoint();await frames(3);check_actor(g.hero,"Actual Continue")
 g._select_class("elf");await frames(3);check(not g.hero.has_meta("fallen_ash_finish_materials"),"Other classes unaffected")
 print("FORGE115_RESULT ",failures);g.queue_free();await process_frame;quit(failures)
