extends SceneTree
const Finish=preload("res://combat/story_scout_finish_v111.gd")
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("SCOUT111_PASS " if ok else "SCOUT111_FAIL ")+msg)
 if not ok:failures+=1
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 var b:Node3D=g.battle;var scouts:Array[Node3D]=[];var snapshots:Dictionary={}
 for a in b.enemies:
  if str(a.get_meta("story_patrol","")).begins_with("scout:"):
   scouts.append(a);var materials:Array[Dictionary]=[]
   for n in a.visual.find_children("*","MeshInstance3D",true,false):
    for i in n.mesh.get_surface_count():materials.append({"node":n,"mesh":n.mesh,"i":i,"original":n.get_surface_override_material(i),"active":n.get_active_material(i)})
   snapshots[a]={"materials":materials,"hp":a.health,"bones":a.rig.skeleton.get_bone_count(),"visual":a.visual}
 check(scouts.size()==3,"Actual first three story scouts found")
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(5)
 for a in scouts:
  check(a.has_meta(Finish.META) and a.get_meta(Finish.META).size()==2,"Actual guided scout gets exactly two private original material overrides")
  var snap:Dictionary=snapshots[a];var exact:bool=a.visual==snap.visual and a.health==snap.hp and a.rig.skeleton.get_bone_count()==snap.bones
  var face:=false;var gear:=false
  for m in snap.materials:
   exact=exact and m.node.mesh==m.mesh and m.node.get_active_material(m.i)!=m.active
   var now:StandardMaterial3D=m.node.get_active_material(m.i)
   if now.resource_name=="M_Goblin_Skin":
    face=now.albedo_texture.resource_path.ends_with("scout_weathered_skin_v111.png") and now.normal_enabled and now.normal_texture.resource_path.ends_with("scout_skin_pores_v111.png")
   elif now.resource_name=="M_Goblin_Gear":gear=now.roughness>.8
  check(exact and face and gear,"Original actual mesh, bones, HP and skin UVs unchanged; alternate weathered finish valid")
  a.rig.apply_actor_material_lod("low",65.);a.rig.apply_actor_material_lod("high",0.)
  for m in snap.materials:
   var now:StandardMaterial3D=m.node.get_active_material(m.i)
   if now.resource_name=="M_Goblin_Skin":check(now.normal_texture.resource_path.ends_with("scout_skin_pores_v111.png"),"LOD roundtrip retains original new full skin detail")
 b.configure_story_patrol_approach(false)
 for a in scouts:
  var original:=not a.has_meta(Finish.META)
  for e in snapshots[a].materials:original=original and e.node.mesh==e.mesh and e.node.get_surface_override_material(e.i)==e.original
  check(original,"Legacy original material overrides and mesh exact after disabled")
 b.configure_story_patrol_approach(true)
 var a:Node3D=scouts[0];var h:Vector3=a.position;g._teleport(h+Vector3(0.,0.,2.5));await frames(20)
 var r=a.rig;var upper:int=r.skeleton.find_bone("LeftUpperArm");var hand:int=r.skeleton.find_bone("LeftHand")
 check(r.player.active and r.player.is_playing() and r.skeleton.get_bone_global_pose(upper).origin.y-r.skeleton.get_bone_global_pose(hand).origin.y>.18,"Actual live scout still animates with non-T pose when approached")
 print("SCOUT111_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
