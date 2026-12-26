extends SceneTree
func _initialize():call_deferred("run")
func frames(n:int)->void:
 for i in n:await process_frame
func sample(n:String)->void:
 await frames(2);await RenderingServer.frame_post_draw
 print("ANDROID_PROFILE46_VIS ",n," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
 root.get_texture().get_image().save_png(OS.get_environment("MOBILE_AB_OUT")+"/"+n+".png")
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(3)
 g.start_game(false,false);await frames(4);g.set_physics_process(false)
 g.realm.set_quality("medium",true);g.realm.perf_30_hold=true
 g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(21.3)
 if not g.realm.mobile_scene:print("ANDROID_PROFILE46_FAIL");quit(1);return
 print("ANDROID_PROFILE46_SETTINGS mobile=",g.realm.mobile_scene," quality=",g.realm.quality," tier=",g.realm.perf_tier," shadow_range=",g.realm.moon_light.directional_shadow_max_distance," shadow_mode=",g.realm.moon_light.directional_shadow_mode," render_scale=",root.scaling_3d_scale," camera_far=",g.camera.far," maxfps=",Engine.max_fps," native_device=",OS.has_feature("android"))
 for z:float in [0.,-91.,-160.]:
  g._teleport(Vector3(g.realm.path_x(z),g.realm.road_y(z),z),true);await physics_frame
  g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=-.08;g.smooth_pitch=-.08;g._update_camera(1.)
  g.realm.update_realm(.25,g.camera.global_position);await frames(3)
  g.realm.terrain_fill.set_terrain_partitioned(false);await sample("full_terrain_"+str(int(z)))
  g.realm.terrain_fill.set_terrain_partitioned(true);await sample("sector_terrain_"+str(int(z)))
 var cc:Node3D=g.cursed_colossi
 cc.visible=true
 var cam:=Camera3D.new();root.add_child(cam);cam.environment=g.camera.environment;cam.fov=54.;cam.far=620.;cam.make_current()
 var focus:Vector3=cc.view_center+Vector3.UP*32.
 cam.position=focus+Vector3(21.,30.,123.);cam.look_at(focus,Vector3.UP)
 g.realm.update_realm(.25,cam.global_position)
 for c in cc.colossi:cc._restore_frozen_render(c)
 await sample("full_statues")
 for c in cc.colossi:
  for m in c.frozen_render.sources:m.hide()
  c.frozen_render.node.show()
 await sample("batch_statues")
 print("ANDROID_PROFILE46_RESULT 0");g.queue_free();cam.queue_free();await process_frame;quit()
