extends SceneTree
## Compare actual central realm mesh rendering at identical camera coordinates;
## only a handful of real frames, avoids running full CPU world tests twice.
func _initialize():call_deferred("run")
func run():
 var r=load("res://world/realm.gd").new()
 root.add_child(r);r.build()
 preload("res://world/pbr_polish.gd").apply(r)
 var c:=Camera3D.new();root.add_child(c);c.current=true;c.far=720.0;c.fov=67.0
 var mode:String="native"
 if "--scaled" in OS.get_cmdline_user_args():
  root.scaling_3d_scale=.82
  r.mobile_scene=true
  r.moon_light.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
  r.moon_light.directional_shadow_max_distance=28.0
  mode="scaled_0.82"
 for z in [-2.0,-167.0]:
  var p:=Vector3(r.path_x(z),r.road_y(z)+3.6,z+6.0)
  c.position=p;c.look_at(Vector3(r.path_x(z-15),r.road_y(z-15)+1.0,z-15.0))
  r.update_realm(.1,p)
  # Actual GL present and draw counters. Capture average of 3 frames after 1 warm.
  await process_frame
  await RenderingServer.frame_post_draw
  var start:=Time.get_ticks_usec()
  for i in range(3):
   r.update_realm(1.0/60,p)
   await process_frame
   await RenderingServer.frame_post_draw
  print("RENDER_PERF ",mode," z=",z," mean_frame_ms=",float(Time.get_ticks_usec()-start)/3000.0," objects=",Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
 print("RENDER_DONE")
 quit()
