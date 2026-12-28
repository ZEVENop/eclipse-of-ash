extends SceneTree
## Exact guided-only material scalars, the actual hero and source scans retained.
var failures:=0
const TARGET:Dictionary={
 "Knight steel":[Color(.30,.31,.32),.60,.98,.24],
 "Knight edge":[Color(.49,.52,.55),.70,.94,.28],
 "Knight trim":[Color(.34,.29,.21),.72,.98,.27],
 "Knight mail":[Color(.52,.53,.54),.61,.94,.30],
 "Fallen Knight · CC0 plate armor":[Color(.19,.20,.21),.52,.99,.18],
 "Fallen Knight · tempered scanned steel":[Color(.40,.41,.42),.67,.99,.23],
 "Fallen Knight · worn brass gilding":[Color(.29,.20,.10),.69,.94,.23]
}
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,detail:String):
 print(("DARK126_PASS " if ok else "DARK126_FAIL ")+detail)
 if not ok:failures+=1
func inspect(actor:Node3D,label:String):
 var keys:Dictionary={}
 var exact:=true
 var original_unchanged:=true
 var source_texture_same:=true
 var other:=0
 for mesh in actor.visual.find_children("*","MeshInstance3D",true,false):
  for i in range(mesh.mesh.get_surface_count()):
   var m:StandardMaterial3D=mesh.get_active_material(i)
   var source:StandardMaterial3D=mesh.mesh.surface_get_material(i)
   if not is_instance_valid(m) or not is_instance_valid(source):continue
   if not TARGET.has(m.resource_name):
    if m.has_meta("fallen_ash_finish"):other+=1
    continue
   keys[m.resource_name]=true
   var t:Array=TARGET[m.resource_name]
   exact=exact and m.albedo_color.is_equal_approx((t[0] as Color).linear_to_srgb()) and is_equal_approx(m.metallic,t[1]) and is_equal_approx(m.roughness,t[2]) and is_equal_approx(m.metallic_specular,t[3])
   original_unchanged=original_unchanged and m!=source and not source.has_meta("fallen_ash_finish")
   source_texture_same=source_texture_same and m.albedo_texture==source.albedo_texture and m.normal_texture==source.normal_texture and m.metallic_texture==source.metallic_texture
 check(keys.size()==7 and exact,label+" seven subdued original metal variants exact")
 check(original_unchanged and source_texture_same,label+" original scan color/normal/metal and source shared materials intact")
 var skeletons:Array[Node]=actor.visual.find_children("*","Skeleton3D",true,false)
 check(other>0 and actor.has_skeleton() and actor.visual.scene_file_path.ends_with("/fallen_knight.glb") and not skeletons.is_empty() and skeletons[0].get_bone_count()==79,label+" original remaining cloth/blade, actual skin and 79 bones retained")
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 check(not g.hero.has_meta("fallen_ash_finish_materials"),"Legacy class source unchanged")
 var start:Button
 for n in g.ui.menu.find_children("*","Button",true,false):
  if n.text=="NEW GAME  ·  STORY MISSION":start=n
 start.pressed.emit();g.ui.preview_selected_class("swordsman");await frames(3)
 inspect(g.ui.class_preview.actor,"Real class preview")
 g.ui.confirm_class();await frames(5);inspect(g.hero,"Actual Story Knight")
 check(g.hero.weighted_melee.valid and g.hero.foot_plant!=null and g.hero.knight_mantle!=null,"Original sword hit and foot/cape rig retained")
 g._save_checkpoint(true);g._load_checkpoint();await frames(4);inspect(g.hero,"Actual Continue")
 g._select_class("elf");await frames(4)
 check(not g.hero.has_meta("fallen_ash_finish_materials"),"Other classes untouched")
 print("DARK126_RESULT ",failures);g.queue_free();await process_frame;quit(failures)
