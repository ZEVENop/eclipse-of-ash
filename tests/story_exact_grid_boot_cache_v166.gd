extends SceneTree
const Ground=preload("res://world/original_terrain.gd")
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("GRID166_PASS " if ok else "GRID166_FAIL ")+label)
 if not ok:failures+=1
func frames(n:int)->void:
 for i in n:await physics_frame
func capture(tag:String)->Vector2:
 var capture_dir:String=OS.get_environment("NPC_CAPTURE_DIR")
 if capture_dir.is_empty():return Vector2.ZERO
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 await process_frame;await RenderingServer.frame_post_draw
 var v:=Vector2(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
 root.get_texture().get_image().save_png(capture_dir+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
 return v
func compare(a:Node3D,b:Node3D)->bool:
 if a.grid_rows!=b.grid_rows or a.grid_columns!=b.grid_columns or a.grid_x_values!=b.grid_x_values or a.grid_height_values!=b.grid_height_values:return false
 if a.terrain_mesh.mesh.surface_get_arrays(0)!=b.terrain_mesh.mesh.surface_get_arrays(0):return false
 var v:Array=a.terrain_render_sectors.get_children();var w:Array=b.terrain_render_sectors.get_children()
 if v.size()!=w.size():return false
 for i in v.size():
  if v[i].name!=w[i].name or v[i].get_meta("source_grid_rect")!=w[i].get_meta("source_grid_rect") or v[i].mesh.surface_get_arrays(0)!=w[i].mesh.surface_get_arrays(0) or v[i].cast_shadow!=w[i].cast_shadow or v[i].layers!=w[i].layers or v[i].gi_mode!=w[i].gi_mode:return false
 return true
func run()->void:
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 var t:=Time.get_ticks_usec()
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(12)
 var startup_ms:float=float(Time.get_ticks_usec()-t)/1000.
 var r:Node3D=g.realm;var a:Node3D=r.terrain_fill
 check(a.baked_grid_used and a.grid_x_values.size()==58473 and a.terrain_render_sectors.get_child_count()==16,"Actual production startup loads exact baked original geometry")
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(20)
 g.set_physics_process(false)
 var b:Node3D=Ground.new();r.add_child(b);b.realm=r;b.terrain_material=a.terrain_material;b.use_baked_terrain_grid=false
 # Rebuild original algorithm using the live prepared terrain grade state.
 t=Time.get_ticks_usec();b._build_square_ground();var gen_ms:float=float(Time.get_ticks_usec()-t)/1000.
 b.hide()
 check(not b.baked_grid_used and compare(a,b),"Generated fallback and shipped cache exactly equal all grids, source arrays and 16 sector arrays")
 check(a.terrain_mesh.mesh.get_faces()==b.terrain_mesh.mesh.get_faces() and r.terrain_mesh==a.terrain_mesh and not a.terrain_mesh.visible,"Original collision geometry and real realm terrain source unchanged")
 var rng:=RandomNumberGenerator.new();rng.seed=166022
 var equal:=true
 for i in 18000:
  var x:float=rng.randf_range(-400.,400.);var z:float=rng.randf_range(-400.,400.)
  if a.mesh_height(x,z)!=b.mesh_height(x,z) or a._exact_ribbon_height(x,z)!=b._exact_ribbon_height(x,z):equal=false
 check(equal,"18,000 actual query locations exactly match original generated grid")
 var c:Node3D=Ground.new();r.add_child(c);c.realm=r;c.terrain_material=a.terrain_material
 t=Time.get_ticks_usec();c._build_square_ground();var cache_ms:float=float(Time.get_ticks_usec()-t)/1000.;c.hide()
 check(c.baked_grid_used and compare(a,c),"Repeated cache load exactly retains all original values")
 print("GRID166_TIMING total_startup_ms ",startup_ms," procedural_grid_ms ",gen_ms," cached_grid_ms ",cache_ms)
 g.set_physics_process(true);var z:=14.;g._teleport(Vector3(r.path_x(z)+2.1,r.road_y(z)+.08,z));g.camera_yaw=0.;g.smooth_yaw=0.;await frames(20)
 var prev:Vector3=g.player_body.position
 g.ui.joystick.active_pointer=-1;g.ui.joystick.axis=Vector2(0.,-.65);await frames(70);g.ui.joystick.reset()
 check(g.player_body.position.distance_to(prev)>.8 and g.grounded,"Actual Simple Chill character walks on original physical terrain")
 g.process_mode=Node.PROCESS_MODE_DISABLED
 var warm:Vector2=await capture("warm")
 var orig:Vector2=await capture("cached")
 a.terrain_render_sectors.hide();b.show();var fallback:Vector2=await capture("generated")
 b.hide();a.terrain_render_sectors.show();var restored:Vector2=await capture("restored")
 if DisplayServer.get_name()=="headless":
  check(orig==Vector2.ZERO and fallback==Vector2.ZERO and restored==Vector2.ZERO,"Headless geometry verified; desktop render comparison separate")
 else:
  check(orig==fallback and orig==restored and orig.x>0.,"Original cached/generated/restore desktop draw and primitive counts identical")
 print("GRID166_RENDER ",orig," ",fallback," ",restored)
 print("GRID166_RESULT ",failures)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
