extends SceneTree
var failures:int=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("DETAIL76_PASS " if ok else "DETAIL76_FAIL ")+msg)
 if not ok:failures+=1
func run():
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g);await process_frame;g.start_game(false,false)
 g.set_physics_process(false)
 var realm:Node3D=g.realm
 realm.set_quality("medium",true)
 var detail:Array[StandardMaterial3D]=[]
 for m in realm.surface_amendments.values():
  if is_instance_valid(m) and m.has_meta("poly_haven_cc0") and m.normal_texture!=null and not detail.has(m):detail.append(m)
 check(detail.size()>=4,"Actual licensed road/brick/wood/forest materials available")
 check(realm.perf_tier==1 and detail.all(func(m):return not m.normal_enabled),"Normal maps off at standard mobile budget")
 var moon:Node3D=realm.moon
 var sun:Node3D=realm.sun
 for i in 12:realm._evaluate_perf_fps(60)
 check(realm.perf_tier==0 and detail.all(func(m):return m.normal_enabled),"Sustained 60 FPS earns physically detailed existing surface normals")
 check(realm.moon==moon and realm.sun==sun,"Original celestial objects retained")
 for i in 2:realm._evaluate_perf_fps(24)
 check(realm.perf_tier==1 and detail.all(func(m):return not m.normal_enabled),"Performance drop immediately removes extra normal sampling")
 realm.set_quality("low",true)
 check(detail.all(func(m):return not m.normal_enabled) and Engine.max_fps==30,"Low-end profile remains lightweight")
 realm.set_quality("high",true)
 check(detail.all(func(m):return m.normal_enabled),"High manual profile keeps full detail")
 print("DETAIL76_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
