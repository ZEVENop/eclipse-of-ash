extends SceneTree
func _initialize():call_deferred("run")
func frames(n:int)->void:
 for i in n:await process_frame
func sample(label:String)->void:
 await frames(2);await RenderingServer.frame_post_draw
 print("GROUND41_VIS ",label," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
 root.get_texture().get_image().save_png(OS.get_environment("GROUND_VIS_OUT")+"/"+label+".png")
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(3)
 g.start_game(false,false);await frames(3);g.set_physics_process(false)
 g.realm.mobile_scene=true;g.realm.set_quality("medium");g.realm.perf_30_hold=true
 g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(21.3)
 for z:float in [0.,-91.,-160.]:
  g._teleport(Vector3(g.realm.path_x(z),g.realm.road_y(z),z),true);await physics_frame
  g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=-.08;g.smooth_pitch=-.08;g._update_camera(1.)
  g.realm.update_realm(.25,g.camera.global_position);await frames(3)
  g.realm.terrain_fill.set_terrain_partitioned(false);await sample("original_"+str(int(z)))
  g.realm.terrain_fill.set_terrain_partitioned(true);await sample("partitioned_"+str(int(z)))
 print("GROUND41_VIS_RESULT 0");g.queue_free();await process_frame;quit()
