extends SceneTree
func _initialize():call_deferred("run")
func run():
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 await process_frame
 g.start_game(false,false)
 g.set_physics_process(false)
 var b:Node3D=g.battle
 b.creator_allowed=true
 b.creator_one_hit=false
 var p:Vector3=g.hero.position
 for i in range(12):
  var loc:Vector3=p+Vector3((i%4)*4+3,0,-float(i/4)*5-8)
  b.spawn_creator_monster("goblin_scout","Perf%d"%i,Transform3D(Basis.IDENTITY,loc),"surface")
 for i in range(30):
  var loc:Vector3=p+Vector3(300+i*11,0,310+i*12)
  b.spawn_creator_monster("goblin_scout","Far%d"%i,Transform3D(Basis.IDENTITY,loc),"surface")
 b._refresh_active_ai(false)
 var start:=Time.get_ticks_usec()
 for i in range(500):
  b._refresh_active_ai(false)
 var ms:float=(Time.get_ticks_usec()-start)/500000.0
 print("AI_PERF_MS ",ms," total actors ",b.enemies.size()," active ",b.active_ai.size()," visual ",b.visual_sky.size())
 var ok:bool=b.active_ai.size()<=10 and b.active_ai.size()>0 and b.visual_sky.size()<=3
 g.queue_free()
 await process_frame
 quit(0 if ok else 1)
