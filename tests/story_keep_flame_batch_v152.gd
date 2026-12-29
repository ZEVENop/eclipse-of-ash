extends SceneTree
var g:Node3D
var c:Node3D
var failures:=0
var gl:=false
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("FLAME152_PASS " if ok else "FLAME152_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func capture(tag:String)->Vector2i:
 if not gl:return Vector2i.ZERO
 RenderingServer.render_loop_enabled=true
 for i in range(5):
  await process_frame;await RenderingServer.frame_post_draw
 var count:=Vector2i(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 print("FLAME152_RENDER ",tag," ",count.x," ",count.y)
 RenderingServer.render_loop_enabled=false
 return count
func fixture(q:Vector3):
 var p:Vector3=c._world(q);g._teleport(p,true);g.camera_yaw=0.;g.smooth_yaw=0.;await frames(22)
func is_restored()->bool:
 if c.mobile_flame_batch_active:return false
 for rec in c.original_flame_meshes:
  if not rec.node.visible:return false
 for group in c.mobile_flame_batches:
  if group.node.visible:return false
 return true
func exact_transforms()->Dictionary:
 var total:=0;var visible:=0;var maximum:=0.;var actual_draw_groups:=0;var valid:=true
 for group in c.mobile_flame_batches:
  var mm:MultiMesh=group.node.multimesh;total+=mm.instance_count
  var i:=0
  for mi in group.nodes:
   if mi.visible:valid=false
   var f:Node3D=mi.get_parent()
   if not f.visible:continue
   if gl:
    var expected:Transform3D=f.transform*mi.transform
    var actual:Transform3D=mm.get_instance_transform(i)
    var e:=actual.origin.distance_to(expected.origin)
    e=maxf(e,actual.basis.x.distance_to(expected.basis.x));e=maxf(e,actual.basis.y.distance_to(expected.basis.y));e=maxf(e,actual.basis.z.distance_to(expected.basis.z))
    maximum=maxf(maximum,e)
   i+=1
  if i!=mm.visible_instance_count or group.node.visible!=(i>0) or mm.mesh!=c.mature_flame_mesh:valid=false
  if i>0:actual_draw_groups+=1
  visible+=i
 return {"valid":valid,"total":total,"visible":visible,"maximum":maximum,"groups":actual_draw_groups}
func run():
 root.size=Vector2i(960,540);gl=not OS.get_environment("NPC_CAPTURE_DIR").is_empty()
 if gl:RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(8);c=g.castle
 check(c.mobile_flame_batches.is_empty() and not c.mobile_flame_batch_active,"Legacy initial game allocates no mobile flame batches")
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(18)
 check(g.campaign.story.simple_knight and g.campaign.chill and c.mature_finish_active and c.mobile_flame_batches.is_empty(),"Desktop Simple keep uses exact existing local flame visuals")
 g.realm.set_quality("medium",true);g.realm.day_night.set_cycle_enabled(false);g.realm.day_night.set_hour(16.)
 await frames(12)
 check(c.mobile_flame_batches.is_empty() and not c.mobile_flame_batch_active and c.visible_flame_assemblies==0,"Actual mobile play outside keep allocates no flame batch or transform upload")
 await fixture(Vector3(0,c.LOWER_Y,0))
 g.realm.perf_tier=1;c._update_mature_finish()
 g.set_physics_process(false);c.set_process(false)
 c.set_mobile_flame_batch_enabled(false)
 check(is_restored(),"Independent test baseline uses exact original 81 mesh children")
 await capture("00_individual_warm");var old:=await capture("00_individual_hall")
 c.set_mobile_flame_batch_enabled(true)
 var stats:=exact_transforms();print("FLAME152_HALL ",stats)
 check(c.mobile_flame_batch_active and stats.valid and stats.total==81 and stats.groups<=6 and stats.visible>30 and c.mobile_flame_batches.size()<=6,"Actual 81 original torch mesh transforms compact into at most six sector/material groups")
 if gl:check(stats.maximum<.00001,"Actual instance transform buffer matches every visible original child pose")
 var trial:=await capture("01_batched_hall")
 if gl:check(old.x-trial.x>=12 and trial.y-old.y<7000,"Frozen same-camera mobile render saves draw calls without excess primitives")
 await create_timer(.38).timeout;await capture("02_batched_flicker")
 var original_lights:Dictionary={}
 for l in c.torches:original_lights[l.get_instance_id()]=[l.light_color,l.omni_range,l.light_energy,l.shadow_enabled]
 c.set_mobile_flame_batch_enabled(false)
 var restored:=await capture("03_individual_restored")
 if gl:check(restored.x==old.x and restored.y==old.y,"Exact original draw and primitive counts restored when batching disabled")
 c.set_mobile_flame_batch_enabled(true)
 var unchanged:=true
 for l in c.torches:
  if original_lights.get(l.get_instance_id())!=[l.light_color,l.omni_range,l.light_energy,l.shadow_enabled]:unchanged=false
 check(unchanged,"Original physical lighting remains unchanged by batch switch")
 g.realm.perf_tier=3;c._update_mature_finish()
 check(is_restored() and not c.mature_finish_active,"Mobile pressure restores old low-cost flames")
 g.realm.set_quality("low",true);c._update_mature_finish()
 check(is_restored(),"Low quality retains exact original rendering path")
 g.realm.set_quality("medium",true);c._update_mature_finish()
 check(c.mobile_flame_batch_active and c.mobile_flame_batches.size()<=6,"Returning to medium reuses same fixed bounded batches")
 var ids:Array[int]=[]
 for group in c.mobile_flame_batches:ids.append(group.node.get_instance_id())
 g.set_physics_process(true);c.set_process(true)
 var start:Vector3=g.player_body.position
 g.ui.joystick.axis=Vector2(0.,-.8);g.ui.joystick.active_pointer=-1
 await frames(240);g.ui.joystick.reset();await frames(20)
 var distance:float=g.player_body.position.distance_to(start)
 g.set_physics_process(false);c.set_process(false)
 g.realm.perf_tier=1;c._update_mature_finish();c._update_mobile_flame_batches(0.,true)
 stats=exact_transforms();print("FLAME152_WALK metres ",distance," stats ",stats)
 check(distance>4. and g.grounded and c.contains_point(g.player_body.position) and stats.valid and stats.total==81,"Actual continuous physical keep walk and compact source visibility preserved")
 if gl:check(stats.maximum<.00001,"Actual moving-camera update preserves exact visible local poses")
 await capture("04_batched_walk")
 for i in range(c.mobile_flame_batches.size()):
  if c.mobile_flame_batches[i].node.get_instance_id()!=ids[i]:unchanged=false
 check(unchanged,"Fixed reused batch node IDs and original castle lights, no per-frame node allocation")
 g.set_physics_process(true);c.set_process(true)
 var city_z:=14.;g._teleport(Vector3(g.realm.path_x(city_z),g.realm.road_y(city_z),city_z));await frames(20)
 check(is_restored() and c.visible_flame_assemblies==0 and c.mobile_flame_batches.size()==ids.size(),"Leaving actual keep stops batch visibility and buffer updates, cached nodes reused")
 c.set_simple_mature_interior(false)
 check(is_restored() and not c.mature_finish_active,"Legacy restores original exact individual flames")
 print("FLAME152_RESULT ",failures)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
