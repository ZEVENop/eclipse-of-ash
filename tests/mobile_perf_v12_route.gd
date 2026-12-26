extends SceneTree
## Repeatable engine workload, not a physical phone benchmark. Run same
## script on v0.11 and v0.12 using the same Godot build/settings.
func _initialize():call_deferred("run")
func frames(n:int):
 for i in range(n):await process_frame
func sample(g:Node3D,tag:String,point:Vector3):
 g._teleport(point)
 await frames(90)
 var samples:Array[float]=[]
 var above_50:int=0;var above_100:int=0
 var t:=Time.get_ticks_usec()
 for i in range(160):
  await process_frame
  var now:=Time.get_ticks_usec();var ms:=float(now-t)/1000.0;t=now
  samples.append(ms)
  if ms>50.:above_50+=1
  if ms>100.:above_100+=1
 samples.sort()
 print("V12_BENCH ",tag," p50=",samples[80]," p95=",samples[152]," max=",samples[-1]," spikes50=",above_50," spikes100=",above_100," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," objects=",Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)," process_ms=",Performance.get_monitor(Performance.TIME_PROCESS)*1000.," physics_ms=",Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.," stream=",g.realm.world_stream_stats())
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(8);g.start_game(false,false);await frames(8)
 var r:Node3D=g.realm;r.set_quality("medium");r.mobile_scene=true;root.scaling_3d_scale=.76;r.moon_light.directional_shadow_max_distance=28.;g.battle.invulnerability=999.;g.battle.creator_allowed=false
 print("V12_BENCH driver=",DisplayServer.get_name()," adapter=",RenderingServer.get_video_adapter_name()," Godot=",Engine.get_version_info().string)
 await sample(g,"THORNWICK",Vector3(r.path_x(0),r.road_y(0),0))
 await sample(g,"CASTLE_APPROACH",Vector3(r.path_x(-185),r.road_y(-185),-185))
 await sample(g,"PALACE",Vector3(-2928,r.height_at(-2928,-60),-60))
 for boss in g.battle.enemies:
  if boss.kind=="dragon":
   var p:Vector3=boss.position+Vector3(0,0,17);p.y=r.height_at(p.x,p.z)
   await sample(g,"HYDRA",p);break
 print("V12_BENCH_DONE")
 quit()
