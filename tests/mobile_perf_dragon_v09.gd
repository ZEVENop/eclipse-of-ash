extends SceneTree
func _initialize():call_deferred("run")
func frames(n:int):
 for i in range(n):await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 await frames(5)
 g.start_game(false,false)
 await frames(8)
 var dragon:Node3D=null
 for e in g.battle.enemies:
  if e.kind=="dragon":dragon=e;break
 if not is_instance_valid(dragon):
  print("DRAGON_PERF_FAIL missing real dragon")
  quit(1);return
 # Land near the actual dragon cave, not at exact dragon's flying height.
 var q:Vector3=dragon.position+Vector3(0,0,13.0)
 q.y=g.realm.height_at(q.x,q.z)
 g._teleport(q)
 g.campaign.chill=false
 await frames(30)
 var samples:Array[float]=[]
 var shot_seen:=false
 var visible_seen:=false
 var active_seen:=false
 var start:=Time.get_ticks_usec()
 var t:=start
 for i in range(220):
  await physics_frame
  var now:=Time.get_ticks_usec()
  samples.append(float(now-t)/1000.0);t=now
  visible_seen=visible_seen or dragon.visible
  active_seen=active_seen or dragon.rig.player.active
  shot_seen=shot_seen or not g.battle.shots.is_empty()
 samples.sort()
 var ok:=visible_seen and active_seen and shot_seen
 print("DRAGON_PERF ", "PASS" if ok else "FAIL"," visible=",visible_seen," rig_active=",active_seen," projectile=",shot_seen," mean_ms=",float(t-start)/1000.0/samples.size()," p95_ms=",samples[int(samples.size()*.95)]," max_ms=",samples[-1]," dist=",dragon.position.distance_to(g.hero.position))
 quit(0 if ok else 1)
