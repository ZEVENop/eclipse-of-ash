extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
	var r=load("res://world/realm.gd").new();root.add_child(r);r.build()
	var cam:=Camera3D.new();root.add_child(cam);cam.current=true;cam.fov=77;cam.far=720
	r.day_night.set_cycle_enabled(false)
	r.set_time_of_day(23.0)
	var p:=Vector3(r.path_x(-187.0),r.height_at(r.path_x(-187.0),-187.0)+3.5,-187.0)
	cam.position=p
	var dirs:=[Vector3(0,.19,-1), Vector3(.96,.23,.25),Vector3(-.40,.28,-.92)]
	for i in range(dirs.size()):
		cam.look_at(p+dirs[i]*15)
		r.update_realm(.016,p)
		for j in range(3):await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/constellation_%d.png"%i)
		print("Moon actual capture ",i)
	print("CONSTELLATION ",r.moon_constellation.moons.size()," lunar ",r.moon.visible)
	for m in r.moon_constellation.moons:
		print("MOON ",m.root.visible," ",m.root.global_position," pivots=",m.pivots.keys())
	r.set_time_of_day(12)
	r.update_realm(.016,p)
	var all_hidden:=true
	for m in r.moon_constellation.moons:all_hidden=all_hidden and not m.root.visible
	print("DAY HIDDEN ",all_hidden)
	quit(0 if all_hidden and r.moon_constellation.moons.size()==3 else 1)
