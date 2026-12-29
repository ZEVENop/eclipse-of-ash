extends SceneTree
var g:Node3D
var failed:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 print(("ASTRA163_PASS " if ok else "ASTRA163_FAIL ")+label)
 if not ok:failed+=1
func frames(n:int):
 for i in n:await physics_frame
func shape(a:Node3D)->Dictionary:
 var meshes:Dictionary={}
 var tris:=0
 var surfaces:=0
 for m:MeshInstance3D in a.visual.find_children("*","MeshInstance3D",true,false):
  if m.mesh==null or m.skin==null:continue
  var n:=str(a.visual.get_path_to(m))
  meshes[n]=[m.get_instance_id(),m.mesh.get_instance_id(),m.skin.get_instance_id(),m.custom_aabb]
  surfaces+=m.mesh.get_surface_count()
  for k in m.mesh.get_surface_count():tris+=m.mesh.surface_get_array_index_len(k)/3
 return {"meshes":meshes,"tris":tris,"surfaces":surfaces,"rig":a.rig.skeleton.get_instance_id(),"player":a.rig.player.get_instance_id(),"clips":a.rig.player.get_animation_list(),"home":a.home,"hp":a.health,"maxhp":a.max_health,"id":a.get_instance_id(),"record":a.get_meta("roster_record"),"position":a.position}
func unchanged(x:Dictionary,y:Dictionary)->bool:
 for k in ["rig","player","clips","home","hp","maxhp","id","record","position"]:
  if x[k]!=y[k]:return false
 if x.meshes.keys()!=y.meshes.keys():return false
 for n in x.meshes:
  for i in [0,2,3]:
   if x.meshes[n][i]!=y.meshes[n][i]:return false
 return true
func capture_actor(actor:Node3D,label:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty() or not is_instance_valid(actor):return
 var c:Camera3D=g.camera
 var original:Transform3D=c.global_transform
 var fov:float=c.fov
 var focus:Vector3=actor.global_position+Vector3.UP*1.0
 g.process_mode=Node.PROCESS_MODE_DISABLED
 c.fov=42.
 c.global_position=focus-actor.global_basis.z.normalized()*3.3+actor.global_basis.x.normalized()*.7+Vector3.UP*.35
 c.look_at(focus)
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+label+".png")
 RenderingServer.render_loop_enabled=false
 c.global_transform=original;c.fov=fov
 g.process_mode=Node.PROCESS_MODE_INHERIT
func find_actor(id:String)->Node3D:
 for a in g.battle.enemies:
  if is_instance_valid(a) and str(a.get_meta("roster_id",""))==id:return a
 return null
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(12)
 var hob:=find_actor("armored_hobgoblin")
 var sham:=find_actor("goblin_shaman")
 check(hob!=null and sham!=null,"Original actual roster actors exist before mode selection")
 if hob==null or sham==null:quit(1);return
 g.set_physics_process(false)
 var old_h:=shape(hob);var old_s:=shape(sham)
 check(old_h.tris==9795 and old_h.surfaces==19 and old_s.tris==8695 and old_s.surfaces==18,"Original mesh triangle and surface counts")
 g.battle.configure_astra_goblin_meshes(true)
 var new_h:=shape(hob);var new_s:=shape(sham)
 print("ASTRA163_COUNTS ",old_h.tris," ",new_h.tris," ",old_h.surfaces," ",new_h.surfaces,"; ",old_s.tris," ",new_s.tris," ",old_s.surfaces," ",new_s.surfaces)
 check(new_h.tris==6642 and new_h.surfaces==3 and new_s.tris==6213 and new_s.surfaces==4,"Actual two lower-cost imported mesh derivatives selected")
 check(unchanged(old_h,new_h) and unchanged(old_s,new_s),"Same live actor, skin, bones, node paths, original clips, bounds, stats and physical positions")
 g.battle.configure_astra_goblin_meshes(true)
 check(shape(hob)==new_h and shape(sham)==new_s,"Repeated enabling does not allocate or alter actor")
 g.battle.configure_astra_goblin_meshes(false)
 check(shape(hob)==old_h and shape(sham)==old_s,"Exact legacy restore of original meshes, rig, clips and state")
 g.set_physics_process(true)
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(20)
 check(g.campaign.story.simple_knight and g.campaign.chill and g.battle.astra_simple_visuals and shape(hob).tris==6642 and shape(sham).tris==6213,"Actual Simple Chill chooses new meshes on prior existing actors")
 var z:float=-87.;var p:=Vector3(g.realm.path_x(z),g.realm.road_y(z)+.08,z)
 g._teleport(p);await frames(12);g.set_physics_process(false)
 var new_actor:Node3D=g.battle.spawn_roster("armored_hobgoblin",p+Vector3(.5,0.,-4.))
 check(is_instance_valid(new_actor) and shape(new_actor).tris==6642,"New actual roster spawn uses same lower-cost shared mesh")
 if is_instance_valid(new_actor):
  var same:bool=true
  for k in shape(new_actor).meshes:
   if shape(new_actor).meshes[k][1]!=new_h.meshes[k][1]:same=false
  check(same,"Replacement mesh resources shared across actors")
  await capture_actor(new_actor,"hobgoblin")
 var ranged:Node3D=g.battle.spawn_roster("goblin_shaman",p+Vector3(0.,0.,-3.8))
 check(is_instance_valid(ranged) and shape(ranged).tris==6213,"Actual spawned shaman uses new mesh and original animation library")
 if is_instance_valid(ranged):
  await capture_actor(ranged,"shaman")
  ranged.cooldown=0.;ranged.poise=0.;ranged.rig.release_action()
  var before:int=g.battle.shots.size()
  g.battle._roster_ranged_tick(ranged,.016,3.8,"spell")
  check(ranged.get_meta("enemy_cast_active",false) and g.battle.shots.size()==before,"Original physical spell windup precedes projectile")
  g.battle._roster_ranged_tick(ranged,.20,3.8,"spell")
  g.battle._roster_ranged_tick(ranged,.22,3.8,"spell")
  check(g.battle.shots.size()==before+1 and ranged.get_meta("enemy_cast_released",false),"Original shaman releases one actual projectile on the same timing")
 g.battle.configure_astra_goblin_meshes(false)
 check(shape(hob).tris==9795 and shape(sham).tris==8695 and (new_actor==null or shape(new_actor).tris==9795),"All existing/spawned actors restore legacy originals")
 print("ASTRA163_RESULT ",failed)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failed)
