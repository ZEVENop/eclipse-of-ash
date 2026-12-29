extends SceneTree
var g:Node3D
var r:Node3D
var fail:=0
var real_gl:=false
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("NAV155_PASS " if ok else "NAV155_FAIL ")+msg)
 if not ok:fail+=1
# Unchanged C102 reference formulas, incl exact distance and bridge clearance.
func old_water(x:float,z:float)->float:
 if is_instance_valid(r.demon_realm) and r.demon_realm.active:return NAN
 if r.ravine_ratio(x,z)<=1.43 and r.water_bed_at(x,z)<r.HELIAC_RIVER_LEVEL-.035:return r.HELIAC_RIVER_LEVEL
 if x>-139.0 and x<-7.0 and z>84.0 and z<195.0 and r.lake_outline_distance(x,z)<1.035 and r.water_bed_at(x,z)<r.MOON_LAKE_LEVEL-.035:return r.MOON_LAKE_LEVEL
 return NAN
func old_legal(p:Vector3)->bool:
 if is_instance_valid(r.demon_realm) and r.demon_realm.active:return r.demon_realm.legal_position(p)
 if absf(p.x)>r.world_extent()-2.0 or absf(p.z)>r.world_extent()-2.0:return false
 var deck_y:float=r.bridge_surface_at(p.x,p.z)
 var water_y:float=old_water(p.x,p.z)
 if is_finite(water_y) and (not is_finite(deck_y) or p.y<deck_y-1.5):return false
 var d:float=absf(p.x-r.path_x(p.z))
 if p.z<=-112.0 and p.z>-152.0 and d>r.exploration_limit(p.z) and d<r.ascent_shelf_half(p.z)+13.0:return false
 var candidates:Array=[]
 if r.obstacle_grid.is_empty():
  for o in r.obstacles:candidates.append(o)
 else:
  var center:=Vector2i(floori(p.x/8.0),floori(p.z/8.0))
  for dx in range(-1,2):
   for dz in range(-1,2):
    var cell:=center+Vector2i(dx,dz)
    if r.obstacle_grid.has(cell):candidates.append_array(r.obstacle_grid[cell])
 for o in candidates:
  if Vector2(p.x-o.x,p.z-o.y).length()<o.z:return false
 return true
func sample(points:Array[Vector3],fast:bool)->Array:
 var result:=PackedByteArray();result.resize(points.size())
 var start:=Time.get_ticks_usec()
 for i in points.size():
  result[i]=int(r.legal_position(points[i]) if fast else old_legal(points[i]))
 return [Time.get_ticks_usec()-start,result]
func bench(points:Array[Vector3],label:String):
 var f:Array[float]=[];var b:Array[float]=[];var same:=true
 sample(points,true);sample(points,false)
 for rep in 4:
  var a:Array;var c:Array
  if rep%2==0:a=sample(points,true);c=sample(points,false)
  else:c=sample(points,false);a=sample(points,true)
  f.append(a[0]);b.append(c[0]);same=same and a[1]==c[1]
 f.sort();b.sort();print("NAV155_METRIC ",label," points ",points.size()," fast_us ",f," original_us ",b)
 check(same,"All exact navigability decisions match old query at "+label)
 check(f[2]<b[2],"Measured median host query time improved at "+label)
func capture(label:String):
 if not real_gl:return
 RenderingServer.render_loop_enabled=true
 for i in 6:await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+label+".png")
 print("NAV155_RENDER ",label," ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)," ",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
 RenderingServer.render_loop_enabled=false
func run():
 root.size=Vector2i(960,540);real_gl=not OS.get_environment("NPC_CAPTURE_DIR").is_empty()
 if real_gl:RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(8)
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(16)
 r=g.realm;g.process_mode=Node.PROCESS_MODE_DISABLED
 var rng:=RandomNumberGenerator.new();rng.seed=155272
 var dry:Array[Vector3]=[];var mixed:Array[Vector3]=[]
 for i in 32000:
  var x:float=rng.randf_range(-180.,180.);var z:float=rng.randf_range(-18.,75.)
  dry.append(Vector3(x,rng.randf_range(-10.,35.),z))
 for i in 24000:
  var x:float=rng.randf_range(-185.,185.);var z:float=rng.randf_range(-320.,205.)
  if i%4==0:z=rng.randf_range(-100.,-20.)
  if i%6==0:z=rng.randf_range(84.,195.)
  mixed.append(Vector3(x,rng.randf_range(-12.,60.),z))
 for o in r.obstacles:
  for angle in [0.,PI*.5,PI,PI*1.5]:
   for dx in [-.0001,0.,.0001]:
    mixed.append(Vector3(o.x+cos(angle)*(o.z+dx),0.,o.y+sin(angle)*(o.z+dx)))
 for x in range(-182,183,2):
  for z in [-97.,-96.041,-25.959,-25.,-112.,-152.,-151.9999,-112.0001]:mixed.append(Vector3(x,0.,z))
 bench(dry,"dry-road")
 bench(mixed,"water-bridge-gorge-obstacle-boundary")
 var waters:=true;var wet:=0
 for q in mixed:
  var a:float=r.water_surface_at(q.x,q.z);var b:float=old_water(q.x,q.z)
  waters=waters and ((is_nan(a) and is_nan(b)) or a==b)
  if is_finite(a):wet+=1
 print("NAV155_WATER ",wet,"/",mixed.size())
 check(waters and wet>500,"Exact water surface values including original lake and river")
 var grid:Dictionary=r.obstacle_grid.duplicate(true);r.obstacle_grid.clear();var fallback:=true
 for i in range(1000):fallback=fallback and (r.legal_position(mixed[i])==old_legal(mixed[i]))
 r.obstacle_grid=grid;check(fallback,"Empty-index obstacle fallback exactly retains original behavior")
 var p:=Vector3(r.path_x(12.),r.road_y(12.),12.);var original_legal:bool=r.legal_position(p) and old_legal(p)
 var old_count:int=r.obstacles.size();r.register_obstacle(Vector3(p.x,p.z,1.2));var mutation:bool=not r.legal_position(p) and not old_legal(p);r.obstacles.resize(old_count);r.reindex_obstacles()
 check(original_legal and mutation and r.legal_position(p) and old_legal(p),"Actual dynamic Creator obstacle index registers and removes identically")
 g.process_mode=Node.PROCESS_MODE_INHERIT;r.set_quality("medium",true);r.day_night.set_cycle_enabled(false);r.day_night.set_hour(13.5)
 var start:=Vector3(r.path_x(12.),r.road_y(12.),12.);g._teleport(start,true);g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=.12;g.smooth_pitch=.12
 await frames(25);await capture("00_grounded_start")
 var origin:Vector3=g.player_body.global_position;g.ui.joystick.axis=Vector2(0.,-.75);g.ui.joystick.active_pointer=-1;await frames(85);g.ui.joystick.reset();await frames(8)
 var moved:float=origin.distance_to(g.player_body.global_position);print("NAV155_WALK ",moved)
 check(moved>.5 and g.player_body.is_on_floor(),"Actual uninterrupted legal physical walking")
 await capture("01_physical_walk")
 print("NAV155_RESULT ",fail);RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(fail)
