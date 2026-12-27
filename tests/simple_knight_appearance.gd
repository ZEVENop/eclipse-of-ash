extends SceneTree
var failures:int=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("FALLEN_PASS " if ok else "FALLEN_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func run():
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g);await frames(4)
 var original_bones:int=g.hero.rig.skeleton.get_bone_count()
 print("FALLEN_ORIGINAL_BONES ",original_bones)
 check(g._player_model_path("swordsman").ends_with("/hero_rigged.glb"),"Legacy model remains intact and default outside guided story")
 var start:Button
 for n in g.ui.menu.find_children("*","Button",true,false):
  if n.text=="NEW GAME  ·  STORY MISSION":start=n
 check(is_instance_valid(start),"Actual guided menu button")
 if not is_instance_valid(start):quit(1);return
 start.pressed.emit()
 g.ui.preview_selected_class("swordsman")
 await process_frame
 check(g.ui.class_preview.model_key=="fallen_knight" and g.ui.class_preview.actor.has_skeleton(),"Guided Knight shows real new rigged armor in class selector")
 g.ui.confirm_class();await frames(4);g.set_physics_process(false)
 check(g.mode=="play" and g.campaign.story.guided_start and g.current_class=="swordsman","Guided story starts original gameplay")
 check(g.hero.visual.scene_file_path.ends_with("/fallen_knight.glb"),"Actual player model is the new alternate")
 print("FALLEN_BONES ",g.hero.rig.skeleton.get_bone_count()," mantle ",g.hero.knight_mantle)
 var cape=g.hero.visual.find_child("ThickTatteredCloak",true,false)
 if is_instance_valid(cape) and cape is MeshInstance3D:print("FALLEN_MORPHS ",cape.get_blend_shape_count()," trail ",cape.find_blend_shape_by_name("WindTrail"))
 check(g.hero.has_skeleton() and g.hero.rig.skeleton.get_bone_count()==original_bones and g.hero.knight_mantle!=null,"Original skeleton and native mantle retained")
 check(g.hero.weighted_melee!=null and g.hero.weighted_melee.valid and g.hero.foot_plant!=null,"Original animated weapon grip, melee and foot grounding remain functional")
 check(absf(g.hero.rig.gait_walk_reference-1.43)<.001 and absf(g.hero.rig.gait_run_reference-3.04)<.001,"Original gait calibration retained")
 var mesh:Node3D=g.hero.visual.find_child("ForgedHeroBody",true,false)
 check(is_instance_valid(mesh) and mesh is MeshInstance3D and mesh.mesh.get_surface_count()>=6,"Actual body uses imported skin geometry")
 check(g._player_model_path("elf").ends_with("/elf.glb"),"Other classes unchanged")
 g._save_checkpoint(true);g._load_checkpoint();g.set_physics_process(false)
 check(g.campaign.story.guided_start and g.hero.visual.scene_file_path.ends_with("/fallen_knight.glb"),"Resume restores guided Knight without losing save/class")
 g.campaign.story.guided_start=false
 check(g._player_model_path("swordsman").ends_with("/hero_rigged.glb"),"Original model still available in open-world route")
 print("FALLEN_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
