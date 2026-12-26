extends SceneTree
# Fixed short GL performance workload, no physical phone claim.
func _initialize():call_deferred("run")
func frames(n:int):
 for i in range(n):await process_frame
func sample(g:Node3D,label:String,p:Vector3):
 g._teleport(p);await frames(20)
 var samples:Array[float]=[];var t:=Time.get_ticks_usec()
 for i in range(48):
  await process_frame
  var now:=Time.get_ticks_usec();samples.append(float(now-t)/1000.0);t=now
 samples.sort()
 print("PERF11 ",label," p50=",samples[24],"ms p95=",samples[45],"ms draw_calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," prims=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," scale=",root.scaling_3d_scale)
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5);g.start_game(false,false);await frames(5)
 var r=g.realm;r.set_quality("medium");r.mobile_scene=true;root.scaling_3d_scale=.76;r.moon_light.directional_shadow_max_distance=28.0
 g.battle.creator_allowed=false;g.battle.invulnerability=999
 await sample(g,"THORNWICK",Vector3(r.path_x(0),r.road_y(0),0))
 await sample(g,"SKY_PATROL",Vector3(r.path_x(-185),r.road_y(-185),-185))
 for boss in g.battle.enemies:
  if boss.kind=="dragon":
   var p:Vector3=boss.position+Vector3(0,0,17);p.y=r.height_at(p.x,p.z)
   await sample(g,"HYDRA",p);break
 print("PERF11_COMPLETE software GL only")
 quit()
