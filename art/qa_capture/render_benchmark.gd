extends SceneTree
func _initialize():call_deferred("run")
func frames(n:int):
 for i in range(n):await process_frame
func sample(g:Node3D,label:String,p:Vector3)->void:
 g._teleport(p)
 g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=-.08;g.smooth_pitch=-.08
 await frames(12)
 var t:=Time.get_ticks_usec();var values:Array[float]=[]
 for i in 45:
  await process_frame
  var now:=Time.get_ticks_usec();values.append(float(now-t)/1000.);t=now
 values.sort()
 print("RENDER_BENCH ",label," p50=",values[22]," p95=",values[42]," draw_calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," prims=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("BENCH_OUT")+"/"+label+".png")
func run():
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g);await frames(3)
 g.start_game(false,false);await frames(5)
 g.realm.quality="medium";g.realm.mobile_scene=true;g.realm._apply_mobile_render_target()
 g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(22.7)
 g.realm.perf_30_hold=true
 g.battle.invulnerability=9999
 Engine.max_fps=0
 await sample(g,"Thornwick",Vector3(g.realm.path_x(0),g.realm.road_y(0),0))
 await sample(g,"StormAscent",Vector3(g.realm.path_x(-185),g.realm.road_y(-185),-185))
 await sample(g,"Graveland",Vector3(-154,g.realm.height_at(-154,-95),-95))
 quit()
