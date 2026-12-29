extends SceneTree
const CanopyWind=preload("res://world/forest_canopy_wind_v145.gd")
var g:Node3D
var t:Node3D
var fails:int=0
var real_gl:bool=false
var draws:Dictionary={}
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("CULL158_PASS " if ok else "CULL158_FAIL ")+msg)
 if not ok:fails+=1
func nodes()->Array[Node3D]:
 var out:Array[Node3D]=[]
 for group in t.groups+t.story_meadow_groups:out.append(group.node)
 for n in t.branch_meshes+t.stream_meshes:out.append(n)
 return out
func state()->Array:
 var a:Array=[]
 for n in nodes():
  if n is MultiMeshInstance3D:a.append([n.visible,n.multimesh.mesh,n.multimesh.visible_instance_count,n.material_override])
  else:a.append([n.visible])
 return a
func restore(a:Array):
 var ns:=nodes();assert(a.size()==ns.size())
 for i in ns.size():
  var n:Node3D=ns[i];n.visible=a[i][0]
  if n is MultiMeshInstance3D:
   n.multimesh.mesh=a[i][1];n.multimesh.visible_instance_count=a[i][2];n.material_override=a[i][3]
func bench(cam:Vector3,original:bool)->int:
 var start:=Time.get_ticks_usec()
 for i in 160:
  if original:old_visibility(cam)
  else:t.update_visibility(cam)
 return Time.get_ticks_usec()-start
func capture(name:String):
 if not real_gl:return
 RenderingServer.render_loop_enabled=true
 for i in 5:await process_frame;await RenderingServer.frame_post_draw
 var d:=Vector2i(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
 draws[name]=d;print("CULL158_RENDER ",name," ",d.x," ",d.y)
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+name+".png")
 RenderingServer.render_loop_enabled=false
func old_visibility(camera:Vector3)->void:
 if not t.story_meadow_groups.is_empty():t._update_story_meadow(camera)
 for g in t.groups:
  var n: Node3D = g.node

  var distance: float = 61.0 if t.quality == "low" else (90.0 if t.quality == "medium" else 122.0)
  if int(g.tier) > 0: distance += 40.0
  if int(g.tier)==3:
   distance=24.0 if t.quality=="low" else (37.0 if t.quality=="medium" else 53.0)
   var pressure:bool=t.realm.mobile_scene and t.quality=="medium" and t.realm.perf_tier>=2
   var ratio:float=.37 if t.quality=="low" or pressure else (.67 if t.quality=="medium" else 1.0)
   var desired:int=maxi(1,int(float(g.count)*ratio))
   if n.multimesh.visible_instance_count!=desired:n.multimesh.visible_instance_count=desired
   n.visible=Vector2(camera.x-g.center.x,camera.z-g.center.z).length_squared()<distance*distance
  else:n.visible = absf(camera.z - g.center.z) < distance and absf(camera.x - g.center.x) < distance + 26.0
  # Swap shared mesh resource, not transform buffers or collision. Hysteresis
  # prevents rapid detail toggling at the near/far group boundary.
  if n.visible and g.get("tree_far")!=null:
   var high:bool=t.quality=="high"
   var pressured:bool=t.realm.mobile_scene and t.quality=="medium" and t.realm.perf_tier>=2
   var r:float=65.0 if high else 44.0
   var d:float=Vector2(camera.x-g.center.x,camera.z-g.center.z).length()
   var use_near:bool=t.quality!="low" and not pressured and d<r+(7.0 if n.multimesh.mesh==g.tree_near else -5.0)
   var wanted:Mesh=g.tree_near if use_near else g.tree_far
   if n.multimesh.mesh!=wanted:n.multimesh.mesh=wanted
  if g.get("canopy",false):
   var material:Material=t.canopy_wind_material if n.visible and n.multimesh.mesh==g.tree_near and CanopyWind.permitted(t.realm,t.simple_canopy_requested) else t.tree_leaf_material
   if n.material_override!=material:n.material_override=material
 for n in t.branch_meshes: n.visible = absf(camera.z - clampf(camera.z, -109.0, 76.0)) < 80.0
 for n in t.stream_meshes: n.visible = absf(camera.z - clampf(camera.z, -105.0, 8.0)) < 88.0

func run():
 root.size=Vector2i(960,540);real_gl=not OS.get_environment("NPC_CAPTURE_DIR").is_empty()
 if real_gl:RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(8);g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(16)
 var r:Node3D=g.realm;t=r.terrain_fill
 g.process_mode=Node.PROCESS_MODE_DISABLED
 check(t.groups.size()>=290,"Actual original terrain and tree groups present")
 var rng:=RandomNumberGenerator.new();rng.seed=1582026
 var all_exact:bool=true;var decisions:int=0
 for setting in [["low",true,3],["medium",true,1],["medium",true,2],["high",true,0],["medium",false,1]]:
  r.set_quality(setting[0],setting[1]);r.perf_tier=setting[2];t.set_simple_canopy(true)
  var points:Array[Vector3]=[]
  for i in 42:points.append(Vector3(rng.randf_range(-170.,170.),0.,rng.randf_range(-310.,200.)))
  for i in [0,20,60,120,200,280]:
   var c:Vector3=t.groups[i].center
   for radius in [24.,37.,44.,51.,53.,61.,90.,130.]:points.append(c+Vector3(radius,0.,0.))
  for p in points:
   var before:=state();old_visibility(p);var old:=state();restore(before);t.update_visibility(p);var new:=state();all_exact=all_exact and old==new;decisions+=old.size()
  t.set_simple_canopy(false);var p:=Vector3(0,0,10);var before:=state();old_visibility(p);var old:=state();restore(before);t.update_visibility(p);all_exact=all_exact and old==state()
 print("CULL158_EXACT_DECISIONS ",decisions);check(all_exact,"Exact visibility, mesh LOD hysteresis, instance count and canopy material across camera boundaries and all quality states")
 r.set_quality("medium",true);r.perf_tier=1;r.perf_30_hold=false;r._apply_perf_tier();t.set_simple_canopy(true)
 for p in [Vector3(0,0,0),Vector3(46,0,3020)]:
  old_visibility(p);t.update_visibility(p)
  var old_us:Array[int]=[];var new_us:Array[int]=[]
  for rep in 4:
   if rep%2==0:old_us.append(bench(p,true));new_us.append(bench(p,false))
   else:new_us.append(bench(p,false));old_us.append(bench(p,true))
  old_us.sort();new_us.sort();print("CULL158_TIME at ",p," old ",old_us," fast ",new_us);check(new_us[2]<old_us[2],"Actual steady terrain visibility median CPU reduced at "+str(p))
 g.process_mode=Node.PROCESS_MODE_INHERIT;r.day_night.set_cycle_enabled(false);r.day_night.set_hour(13.5)
 var z:float=10.;var x:float=r.path_x(z);g._teleport(Vector3(x,r.road_y(z),z),true);g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=.08;g.smooth_pitch=.08;await frames(45)
 g.process_mode=Node.PROCESS_MODE_DISABLED;var cam:Vector3=g.camera.global_position
 var before:=state();old_visibility(cam);var old:=state();await capture("00_original");restore(before);t.update_visibility(cam);check(old==state(),"Actual grounded scene group state exact");await capture("01_fast")
 if real_gl:check(draws["00_original"]==draws["01_fast"],"Exact actual frozen draw and triangle counts")
 g.process_mode=Node.PROCESS_MODE_INHERIT;var origin:Vector3=g.player_body.global_position;g.ui.joystick.axis=Vector2(0.,-.70);g.ui.joystick.active_pointer=-1;await frames(75);g.ui.joystick.reset();await frames(10)
 var moved:float=origin.distance_to(g.player_body.global_position);print("CULL158_WALK ",moved);check(moved>.5 and g.player_body.is_on_floor(),"Actual uninterrupted grounded story movement")
 g.process_mode=Node.PROCESS_MODE_DISABLED;await capture("02_walk");print("CULL158_RESULT ",fails);RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(fails)
