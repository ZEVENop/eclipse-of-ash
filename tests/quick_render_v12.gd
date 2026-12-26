extends SceneTree
## A short rendered compatibility-driver comparison, not Android FPS.
func _initialize():call_deferred("run")
func frames(n:int):
 for i in range(n):await process_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(3)
 g.start_game(false,false);g.battle.invulnerability=999.
 var r:Node3D=g.realm;r.set_quality("medium");r.mobile_scene=true;root.scaling_3d_scale=.76;r.moon_light.directional_shadow_max_distance=28.
 g._teleport(Vector3(r.path_x(0),r.road_y(0),0))
 await frames(5)
 var samples:Array[float]=[];var call_sum:=0.;var tris:=0.;var t:=Time.get_ticks_usec()
 for i in range(12):
  await process_frame
  var now:=Time.get_ticks_usec();samples.append(float(now-t)/1000.);t=now
  call_sum+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
  tris+=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
 samples.sort()
 print("QUICK_RENDER driver=",DisplayServer.get_name()," device=",RenderingServer.get_video_adapter_name()," p50_ms=",samples[6]," p95_ms=",samples[11]," mean_draws=",call_sum/12.," mean_prims=",tris/12.)
 quit()
