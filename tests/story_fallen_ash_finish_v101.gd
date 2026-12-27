extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("ASHKNIGHT101_PASS " if ok else "ASHKNIGHT101_FAIL ")+msg)
 if not ok:failures+=1
func inspect(actor:Node3D)->Dictionary:
 var result:Dictionary={};var base_unchanged:=true;var marked:=0
 for m in actor.visual.find_children("*","MeshInstance3D",true,false):
  for i in range(m.mesh.get_surface_count()):
   var source:StandardMaterial3D=m.mesh.surface_get_material(i)
   var active:StandardMaterial3D=m.get_active_material(i)
   if active.has_meta("fallen_ash_finish"):
    marked+=1
    if source==active or source.has_meta("fallen_ash_finish"):base_unchanged=false
    result[source.resource_name]=active
 return {"mats":result,"base_unchanged":base_unchanged,"marked":marked}
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 var initial_bones:int=g.hero.rig.skeleton.get_bone_count()
 check(not g.hero.has_meta("fallen_ash_finish_materials"),"Legacy Cobalt Knight has no regraded surfaces")
 var start:Button
 for n in g.ui.menu.find_children("*","Button",true,false):
  if n.text=="NEW GAME  ·  STORY MISSION":start=n
 if not is_instance_valid(start):quit(1);return
 start.pressed.emit();g.ui.preview_selected_class("swordsman");await frames(2)
 var preview:=inspect(g.ui.class_preview.actor)
 check(preview.mats.size()==11 and preview.base_unchanged,"Actual class selector uses eleven shared private guided finish materials")
 g.ui.confirm_class();await frames(5)
 var h:=inspect(g.hero)
 check(g.hero.visual.scene_file_path.ends_with("/fallen_knight.glb") and h.mats.size()==11 and h.base_unchanged,"Actual player guided model preserves original material resources")
 var cloth:StandardMaterial3D=h.mats.get("Knight cloth")
 check(is_instance_valid(cloth) and cloth.metallic==0. and cloth.roughness>.96 and cloth.albedo_texture.resource_path.ends_with("fallen_ash_wool.png") and cloth.metallic_texture==null,"Woven charcoal cloth is true non-metal material")
 var steel:StandardMaterial3D=h.mats.get("Fallen Knight · CC0 plate armor")
 check(is_instance_valid(steel) and steel.roughness>.90 and steel.metallic_specular<.4 and steel.albedo_texture!=null and steel.normal_texture!=null,"Worn plate retains physical maps and reduced glare")
 check(g.hero.rig.skeleton.get_bone_count()==initial_bones and g.hero.knight_mantle!=null and g.hero.weighted_melee.valid and g.hero.foot_plant!=null,"Original skeleton, mantle, physical melee and foot rig unchanged")
 g._save_checkpoint(true);g._load_checkpoint();await frames(3)
 check(inspect(g.hero).mats.size()==11 and g.campaign.story.guided_start,"Continue restores guided alternate material finish")
 g._select_class("elf");await frames(3)
 check(inspect(g.hero).marked==0,"Other classes retain original materials")
 print("ASHKNIGHT101_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
