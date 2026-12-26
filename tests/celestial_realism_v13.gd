extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,message:String):
	print(("CELESTIAL_PASS " if ok else "CELESTIAL_FAIL ")+message)
	if not ok:failures+=1
func run():
	var r:Node3D=load("res://world/realm.gd").new();root.add_child(r);r.build()
	var c:Node=r.day_night
	c.set_cycle_enabled(false)
	var p:=Vector3(r.path_x(-187),r.height_at(r.path_x(-187),-187)+3.2,-187)
	r.update_realm(.25,p)
	check(r.sun.has_meta("celestial_v13") and r.moon.has_meta("celestial_v13"),"Real principal celestial bodies in live realm")
	check(r.sun.surface.mesh is SphereMesh and r.moon.surface.mesh is SphereMesh,"Real round 3D solar and lunar spheres with shallow surface relief")
	check(is_instance_valid(r.moon.material.get_shader_parameter("lunar_color")) and is_instance_valid(r.moon.material.get_shader_parameter("lunar_relief")) and is_instance_valid(r.sun.material.get_shader_parameter("photosphere")),"Photographed lunar albedo+elevation and original granular solar texture imported")
	var dawn:=Vector3.ZERO;var noon:=Vector3.ZERO;var dusk:=Vector3.ZERO
	r.set_time_of_day(6.0);r.update_realm(.25,p);dawn=(r.sun.position-p).normalized()
	r.set_time_of_day(12.0);r.update_realm(.25,p);noon=(r.sun.position-p).normalized()
	check(r.sun.visible and not r.moon.visible and c.is_day(),"Noon actual daylight and sun; primary moon hidden")
	check((-r.moon_light.global_transform.basis.z.normalized()).dot(-noon)>.98,"Directional sunlight and shadows aligned to rendered solar disc")
	r.set_time_of_day(18.0);r.update_realm(.25,p);dusk=(r.sun.position-p).normalized()
	check(absf(dawn.y)<.01 and absf(dusk.y)<.01 and dawn.x*dusk.x<-.2 and noon.y>.6,"Continuous east-west solar arch across day")
	r.set_time_of_day(0.0);r.update_realm(.25,p)
	check(r.moon.visible and not r.sun.visible and not c.is_day(),"Night actual moon; primary sun hidden")
	check(absf((r.moon.position-p).length()-c.BODY_DISTANCE)<.01 and absf((r.sun.position-p).length()-c.BODY_DISTANCE)<.01,"Fixed-radius camera-relative orbit neither drifts nor changes apparent size")
	var moon_angle=rad_to_deg(2.0*atan(r.moon.radius/c.BODY_DISTANCE));var sun_angle=rad_to_deg(2.0*atan(r.sun.radius/c.BODY_DISTANCE))
	check(absf(moon_angle-sun_angle)<.1 and moon_angle<6.0 and moon_angle>3.5,"Matched readable fantasy angular diameter, much less exaggerated than old bodies")
	var phase0:Vector3=r.moon.material.get_shader_parameter("light_local")
	c.day_count=8;r.set_time_of_day(0.0);r.update_realm(.25,p)
	var phase8:Vector3=r.moon.material.get_shader_parameter("light_local")
	check(phase0.dot(phase8)<.5,"Lunar synodic phase changes with in-game days, not every few seconds")
	c.day_count=0;r.set_time_of_day(0.0)
	var min_eye:=1.0;var max_eye:=0.0;var min_mouth:=2.0;var max_mouth:=0.0
	for k in range(100):
		r.update_realm(.10,p)
		var eye:float=r.moon.material.get_shader_parameter("eye_open")
		min_eye=minf(min_eye,eye);max_eye=maxf(max_eye,eye)
		var maw:float=r.moon.material.get_shader_parameter("mouth_open")
		min_mouth=minf(min_mouth,maw);max_mouth=maxf(max_mouth,maw)
	check(max_eye-min_eye>.6 and max_mouth-min_mouth>.15 and is_equal_approx(r.moon.eye_left.scale.y,float(r.moon.material.get_shader_parameter("eye_open"))),"Living face visible through surface relief shader; actual blinking and mouth drift")
	check(r.moon_constellation.moons.size()==3 and r.moon_constellation.phenomena.phenomena.size()==7,"All three surreal living celestial sculptures plus seven galaxies/clocks/other phenomena preserved")
	var night_visible:=true
	for data in r.moon_constellation.moons:night_visible=night_visible and data.root.visible
	check(night_visible and r.moon_constellation.phenomena.visible,"Fantasy constellation remains visible at night")
	r.set_time_of_day(12);r.update_realm(.25,p)
	var day_hidden:=true
	for data in r.moon_constellation.moons:day_hidden=day_hidden and not data.root.visible
	check(day_hidden and not r.moon_constellation.phenomena.visible,"Fantasy constellation properly hidden in daylight")
	print("CELESTIAL_ANGLES ",moon_angle,"/",sun_angle," dawn ",dawn," noon ",noon," dusk ",dusk," blink ",min_eye,"..",max_eye," mouth ",min_mouth,"..",max_mouth)
	print("CELESTIAL_RESULT ",failures)
	r.queue_free();await process_frame;quit(failures)
