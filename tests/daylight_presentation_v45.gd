extends SceneTree
var errors:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("DAY45_PASS " if ok else "DAY45_FAIL ")+label)
 if not ok:errors+=1
func run()->void:
 var r:Node3D=load("res://world/realm.gd").new();root.add_child(r);r.build()
 var d:Node=r.day_night
 d.set_cycle_enabled(false);r.set_quality("medium")
 var camp:=Vector3(r.path_x(5),r.road_y(5)+1.6,5)
 d.set_daylight_art_v45(false);r.set_time_of_day(12.);r.update_realm(.25,camp)
 var baseline:Dictionary=d.sample_state()
 d.set_daylight_art_v45(true);r.update_realm(.25,camp)
 var changed:Dictionary=d.sample_state()
 check(changed.fog_density<baseline.fog_density and changed.ambient<baseline.ambient and changed.primary_energy>baseline.primary_energy,"Real daylight uses clearer distance haze and brighter directional contrast")
 check(d.is_day() and r.sun.visible and not r.moon.visible,"Original daylight cycle and real sun preserved")
 r.set_time_of_day(23.);r.update_realm(.25,camp);var new_night:Dictionary=d.sample_state()
 d.set_daylight_art_v45(false);r.update_realm(.25,camp);var old_night:Dictionary=d.sample_state()
 check(new_night==old_night,"Night actual ambient, fog, moon and solar timing identical")
 check(r.moon.visible and not r.sun.visible and r.day_night.sky_shader.get_shader_parameter("cosmic_strength")<.3,"Original night art retained")
 d.set_daylight_art_v45(true)
 print("DAY45_RESULT ",errors," old_day=",baseline," new_day=",changed);quit(errors)
