extends SceneTree
## Reproducible Godot 4.3 workload, no fabricated mobile FPS; physics-time + renderer counters.
func _initialize():call_deferred("run")
func frames(n:int):
 for i in range(n):await physics_frame
func _ms(samples:Array[float])->String:
 samples.sort()
 return "n=%d mean=%.3f p50=%.3f p95=%.3f max=%.3f"%[samples.size(), samples.reduce(func(a,b):return a+b,0.0)/samples.size(),samples[int(samples.size()*.50)],samples[mini(samples.size()-1,int(samples.size()*.95))],samples[-1]]
func sample(g:Node3D,name:String,where:Vector3,n:int):
 g._teleport(where)
 await frames(90)
 var samples:Array[float]=[]
 var begin:int=Time.get_ticks_usec()
 var t:=begin
 for i in range(n):
  await physics_frame
  var now:=Time.get_ticks_usec()
  samples.append(float(now-t)/1000.0)
  t=now
 print("PERF_ROUTE ",name," ",_ms(samples)," elapsed_ms=",float(t-begin)/1000.0," stream=",g.realm.world_stream_stats()," objects=",Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," draw_calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
func run():
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 await frames(5)
 g.start_game(true,false)
 await frames(8)
 # Test three actual player positions: dense village, mountain approach, 3km royal city.
 var n:=120
 var realm:Node3D=g.realm
 await sample(g,"THORNWICK",Vector3(realm.path_x(-2),realm.road_y(-2),-2),n)
 await sample(g,"ASCENT",Vector3(realm.path_x(-167),realm.road_y(-167),-167),n)
 await sample(g,"ROYAL_DISTRICT",Vector3(-2928,realm.height_at(-2928,-60),-60),n)
 # Timed sub-workload: exactly 120 realm calls and 120 merchant updates with no extra frame/render work.
 var start:int=Time.get_ticks_usec()
 for i in range(120):
  realm.update_realm(1.0/60,g.camera.global_position)
 print("PERF_REALM_120_MS ",(Time.get_ticks_usec()-start)/1000.0)
 start=Time.get_ticks_usec()
 for i in range(120):
  g.travelers._physics_process(1.0/60)
 print("PERF_CART_120_MS ",(Time.get_ticks_usec()-start)/1000.0)
 # Test same deterministic distant tile build, no terrain mutations.
 start=Time.get_ticks_usec()
 realm.expanse._tile_mesh(Vector2i(8,11),true)
 print("PERF_TILE_MS ",(Time.get_ticks_usec()-start)/1000.0)
 print("PERF_DONE")
 quit()
