extends SceneTree
## Actual-engine workload; fixed time-step and wall-clock frame measurements.
## Not a physical Android handset test. First 3 locations match v0.9 script.
func _initialize():call_deferred("run")
func frames(n:int):
 for i in range(n):await physics_frame
func _stats(samples:Array[float])->String:
 samples.sort()
 return "n=%d mean=%.3f p50=%.3f p95=%.3f max=%.3f"%[samples.size(),samples.reduce(func(a,b):return a+b,0.0)/samples.size(),samples[int(samples.size()*.5)],samples[mini(samples.size()-1,int(samples.size()*.95))],samples[-1]]
func sample(g:Node3D,name:String,where:Vector3,n:int,warm:int):
 g._teleport(where)
 await frames(warm)
 var samples:Array[float]=[]
 var t:=Time.get_ticks_usec()
 for i in range(n):
  await physics_frame
  var now:=Time.get_ticks_usec()
  samples.append(float(now-t)/1000.0);t=now
 print("PERF10_ROUTE ",name," ",_stats(samples)," stream=",g.realm.world_stream_stats()," objects=",Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)," primitives=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
func run():
 var begin:=Time.get_ticks_usec()
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 print("PERF10_BUILD_MS ",float(Time.get_ticks_usec()-begin)/1000.0)
 await frames(5)
 g.start_game(true,false)
 await frames(8)
 var r:Node3D=g.realm
 var n:int=120
 var warm:int=90
 await sample(g,"THORNWICK",Vector3(r.path_x(-2),r.road_y(-2),-2),n,warm)
 await sample(g,"ASCENT",Vector3(r.path_x(-167),r.road_y(-167),-167),n,warm)
 await sample(g,"ROYAL_DISTRICT",Vector3(-2928,r.height_at(-2928,-60),-60),n,warm)
 await sample(g,"MOON_LAKE",Vector3(-25,r.height_at(-25,110),110),n,warm)
 # New actual battlefield and cliff keep; switch mission combat on.
 g.campaign.chill=false
 await sample(g,"FACTION_SITE",Vector3(-172,r.height_at(-172,95),95),n,warm)
 await sample(g,"REAR_KEEP",Vector3(r.path_x(-229),r.height_at(r.path_x(-229),-229),-229),n,warm)
 # Existing dragons retained, new draconic model variants tested as actual enemies.
 for dragon in g.battle.enemies.duplicate():
  if not is_instance_valid(dragon) or dragon.dead:continue
  if not str(dragon.kind).begins_with("dragon"):continue
  var p:Vector3=dragon.position+Vector3(0,0,13.0)
  p.y=r.height_at(p.x,p.z)
  await sample(g,str(dragon.kind).to_upper(),p,n,warm)
  print("PERF10_DRAGON ",dragon.kind," visible=",dragon.visible," rig_active=",dragon.rig.player.active if dragon.rig and is_instance_valid(dragon.rig.player) else false," triangle_asset_loaded=",is_instance_valid(dragon.visual))
 print("PERF10_STATIC_MEMORY ",Performance.get_monitor(Performance.MEMORY_STATIC)," bytes")
 print("PERF10_DONE")
 quit()
