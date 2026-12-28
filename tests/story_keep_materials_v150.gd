extends SceneTree
var g:Node3D
var castle:Node3D
var failures:=0
var gl:=false
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("KEEP150_PASS " if ok else "KEEP150_FAIL ")+msg)
 if not ok:failures+=1
func capture_scene(tag:String)->Vector2i:
 if not gl:return Vector2i.ZERO
 RenderingServer.render_loop_enabled=true
 for i in range(5):
  await process_frame;await RenderingServer.frame_post_draw
 var count:=Vector2i(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 print("KEEP150_RENDER ",tag," ",count.x," ",count.y)
 RenderingServer.render_loop_enabled=false
 return count
func exact_restored()->bool:
 if castle.mature_finish_active:return false
 for key in castle.original_finish:
  for prop in castle.original_finish[key]:
   if castle.mats[key].get(prop)!=castle.original_finish[key][prop]:return false
 for rec in castle.original_flame_meshes:
  if rec.node.mesh!=rec.mesh or rec.node.material_override!=rec.mat or rec.node.scale!=rec.scale:return false
 return true
func same_value(a:Variant,b:Variant)->bool:
 if a is float and b is float:return is_equal_approx(a,b)
 if a is Vector3 and b is Vector3:return a.is_equal_approx(b)
 if a is Color and b is Color:return a.is_equal_approx(b)
 return a==b
func active_surfaces()->bool:
 if not castle.mature_finish_active:return false
 for key in castle.mature_finish:
  for prop in castle.mature_finish[key]:
   if not same_value(castle.mats[key].get(prop),castle.mature_finish[key][prop]):
    print("KEEP150_DIAG property ",key," ",prop," ",castle.mats[key].get(prop)," expected ",castle.mature_finish[key][prop]);return false
 for rec in castle.original_flame_meshes:
  if rec.node.mesh!=castle.mature_flame_mesh or not rec.node.material_override is ShaderMaterial or rec.node.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
   print("KEEP150_DIAG flame ",rec.node.mesh," ",rec.node.material_override," ",rec.node.cast_shadow);return false
 return true
func fixture(q:Vector3):
 var p:Vector3=castle._world(q)
 g._teleport(p,true);g.camera_yaw=0.;g.smooth_yaw=0.;await frames(20)
func key(code:int,down:bool):
 var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down;Input.parse_input_event(e);Input.flush_buffered_events()
func walk_route(route:Array)->Dictionary:
 var old:Vector3=g.player_body.position
 var start:Vector3=old
 var success:=true
 var maximum:=0.
 var metres:=0.
 key(KEY_CTRL,true);key(KEY_W,true)
 for i in range(route.size()):
  var reached:=false
  var target:Vector3=route[i]
  for tick in range(230):
   var p:Vector3=g.player_body.position
   var direction:=Vector3(target.x-p.x,0,target.z-p.z)
   if direction.length()<.38:reached=true;break
   g.camera_yaw=atan2(-direction.x,-direction.z);g.smooth_yaw=g.camera_yaw
   await physics_frame
   p=g.player_body.position
   var step:=p.distance_to(old);maximum=maxf(maximum,step);metres+=step;old=p
  if not reached:success=false;print("KEEP150_STALL ",i," ",g.player_body.position);break
 key(KEY_W,false);key(KEY_CTRL,false);await frames(6)
 return {"reached":success,"metres":metres,"rise":g.player_body.position.y-start.y,"maximum_step":maximum}
func run():
 root.size=Vector2i(960,540);gl=not OS.get_environment("NPC_CAPTURE_DIR").is_empty()
 if gl:RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(8)
 castle=g.castle
 check(not castle.mature_finish_active and castle.original_finish.is_empty(),"Legacy initial castle uses original materials and flames without new allocations")
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(16)
 check(g.campaign.story.simple_knight and g.campaign.chill and active_surfaces(),"Actual Simple single Knight selects mature original keep interior")
 var batches:Dictionary={}
 for n in castle.chamber.get_children():
  if n is MeshInstance3D and str(n.name).begins_with("CastleBatch_"):batches[n.get_instance_id()]=n.mesh
 var colliders:Dictionary={}
 for body in [castle.wall_body,castle.floor_body]:
  for n in body.get_children():
   if n is CollisionShape3D:colliders[n.get_instance_id()]=n.shape
 var lights:Dictionary={}
 for l in castle.torches:lights[l.get_instance_id()]=[l.light_color,l.omni_range,l.shadow_enabled]
 check(batches.size()==10 and colliders.size()==70 and castle.original_finish.size()==8 and castle.original_flame_meshes.size()==castle.flame_nodes.size()*3 and castle.torches.size()==28,"Existing shared batches, actual original colliders and exactly three existing flame nodes per torch")
 var tri_count:int=castle.mature_flame_mesh.surface_get_array_len(0)/3
 print("KEEP150_COUNTS batches ",batches.size()," colliders ",colliders.size()," torches ",castle.torches.size()," flames ",castle.original_flame_meshes.size()," tri ",tri_count)
 check(tri_count==80 and castle.mature_flame_mesh.get_surface_count()==1,"One bounded shared 80-triangle organic flame mesh with two original shader layers")
 g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false);g.realm.day_night.set_hour(16.)
 await fixture(Vector3(0,castle.LOWER_Y,0))
 check(g.grounded and castle.contains_point(g.player_body.position),"Actual existing Grand Hall physical floor fixture")
 g.set_physics_process(false);castle.set_process(false)
 castle.set_simple_mature_interior(false);check(exact_restored(),"Legacy toggle restores every exact original material and flame mesh")
 await capture_scene("00_original_hall_warm")
 var old:=await capture_scene("00_original_hall")
 castle.set_simple_mature_interior(true);var trial:=await capture_scene("01_mature_hall")
 check(active_surfaces(),"Simple toggle restores same cached mature resources")
 if gl:
  check(old.x==trial.x and trial.y>old.y and trial.y-old.y<6000,"Frozen same-camera draw count exact, bounded visible flame triangles")
  await create_timer(.35).timeout
  await capture_scene("02_mature_hall_flicker")
 g.set_physics_process(true);castle.set_process(true)
 g.realm.day_night.set_hour(23.);await frames(18)
 g.set_physics_process(false);castle.set_process(false)
 castle.set_simple_mature_interior(false);await capture_scene("03_original_night")
 castle.set_simple_mature_interior(true);await capture_scene("04_mature_night")
 g.set_physics_process(true);castle.set_process(true)
 await fixture(Vector3(0,castle.UPPER_Y,-53))
 g.set_physics_process(false);castle.set_process(false)
 castle.set_simple_mature_interior(false);var gallery_old:=await capture_scene("05_original_gallery")
 castle.set_simple_mature_interior(true);var gallery_new:=await capture_scene("06_mature_gallery")
 if gl:check(gallery_old.x==gallery_new.x and gallery_new.y-gallery_old.y<6000,"Upper gallery exact draw count and bounded flame triangles")
 var intact:=true
 for n in castle.chamber.get_children():
  if n is MeshInstance3D and str(n.name).begins_with("CastleBatch_") and batches.get(n.get_instance_id())!=n.mesh:intact=false
 for body in [castle.wall_body,castle.floor_body]:
  for n in body.get_children():
   if n is CollisionShape3D and colliders.get(n.get_instance_id())!=n.shape:intact=false
 for l in castle.torches:
  if lights.get(l.get_instance_id())!=[l.light_color,l.omni_range,l.shadow_enabled]:intact=false
 check(intact,"Original castle solid batches, every collision shape, light color/range and shadow state unchanged")
 g.realm.set_quality("low",true);castle._update_mature_finish()
 check(exact_restored(),"Low-quality profile restores original exact textures and flame meshes")
 g.realm.set_quality("medium",true);castle._update_mature_finish()
 check(active_surfaces(),"Medium mobile tier selects bounded mature finish")
 g.realm.perf_tier=3;castle._update_mature_finish()
 check(exact_restored(),"Mobile rendering pressure restores exact original cost")
 g.realm.set_quality("medium");castle._update_mature_finish()
 check(active_surfaces(),"Quality return restores same cached material and flame resources")
 g.set_physics_process(true);castle.set_process(true)
 var route:Array=castle.walk_route()
 g._teleport(route[0]);await frames(10)
 var walked:=await walk_route(route.slice(1))
 print("KEEP150_WALK ",walked)
 check(walked.reached and walked.metres>20. and walked.rise>4.5 and walked.maximum_step<.5 and g.grounded and castle.contains_point(g.player_body.position),"Actual continuous player walks courtyard, Grand Hall, staircase and upper gallery with existing legal collisions")
 print("KEEP150_RESULT ",failures)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
