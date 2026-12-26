extends SceneTree
var errors:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("MOBILE46_PASS " if ok else "MOBILE46_FAIL ")+label)
 if not ok:errors+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame;g.start_game(false,false)
 g.realm.set_quality("medium",true)
 check(g.realm.mobile_scene and g.realm.perf_tier==1 and Engine.max_fps==60,"Actual Android medium rendering profile explicitly simulated")
 check(g.realm.moon_light.directional_shadow_mode==DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS and absf(g.realm.moon_light.directional_shadow_max_distance-22.)<.001,"True mobile shadow budget")
 check(absf(g.camera.far-620.)<1. and g.realm.quality=="medium","Original Android camera distance")
 g.realm.perf_30_hold=false
 g.realm._evaluate_perf_fps(24);g.realm._evaluate_perf_fps(24)
 check(g.realm.perf_tier>=2 and not g.realm.moon_light.shadow_enabled,"Native mobile adaptive tier reduces real shadows")
 g.realm.set_quality("medium")
 check(g.realm.mobile_scene==(OS.has_feature("mobile") or OS.has_feature("android")),"Normal default is still real platform detection")
 print("MOBILE46_RESULT ",errors);quit(errors)
