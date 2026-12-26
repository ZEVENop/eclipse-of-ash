extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("ADAPT58_","PASS" if ok else "FAIL"," ",msg)
 if not ok:failures+=1
func run()->void:
 var r:Node3D=load("res://world/realm.gd").new();root.add_child(r)
 r.mobile_scene=true;r.quality="medium";r.perf_clock=0.
 r._adaptive_mobile_scale(.25)
 check(absf(r.perf_clock-.25)<.001,"native Window integer mode does not break standalone adaptive update")
 r.queue_free();await process_frame
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 r=g.realm;r.mobile_scene=true;r.quality="medium";r.perf_clock=0.
 g.mode="menu";r._adaptive_mobile_scale(.25)
 check(is_zero_approx(r.perf_clock),"game menu mode does not count as gameplay")
 g.start_game(false,false);g.set_physics_process(false);await process_frame
 if g.ui.overlay_open():g.ui._close_all_modals() if g.ui.has_method("_close_all_modals") else null
 r.perf_clock=0.;r._adaptive_mobile_scale(.25)
 check(absf(r.perf_clock-.25)<.001,"actual normal Player game updates native adaptive clock")
 print("ADAPT58_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
