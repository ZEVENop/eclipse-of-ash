extends SceneTree
func _initialize():call_deferred("run")
func frames(n:int)->void:
 for i in n:await process_frame
func snap(n:String)->void:
 await frames(2);await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("DAY_VIS_OUT")+"/"+n+".png")
 print("DAY45_VIS ",n," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.start_game(false,false);await frames(4);g.set_physics_process(false)
 g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false)
 for z:float in [0.,-91.,-160.]:
  g._teleport(Vector3(g.realm.path_x(z),g.realm.road_y(z),z),true);await physics_frame
  g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=-.08;g.smooth_pitch=-.08;g._update_camera(1.)
  g.realm.update_realm(.25,g.camera.global_position)
  g.realm.set_time_of_day(15.3);g.realm.day_night.set_daylight_art_v45(false)
  await snap("original_day_"+str(int(z)))
  g.realm.day_night.set_daylight_art_v45(true)
  await snap("silver_day_"+str(int(z)))
 print("DAY45_VIS_RESULT 0");g.queue_free();await process_frame;quit()
