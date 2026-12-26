extends SceneTree
var r:Node3D
var camera:Camera3D
var p:Vector3
var out:=""
func _initialize()->void:call_deferred("run")
func snap(label:String,hour:float,target_kind:String,fov:float,sky_centered:bool=true):
	r.set_time_of_day(hour);r.update_realm(.25,p)
	var body:Node3D=r.moon if target_kind=="moon" else r.sun
	var direction:Vector3=(body.position-p).normalized()
	if target_kind.begins_with("demon"):
		var idx:=int(target_kind.trim_prefix("demon"))
		direction=(r.moon_constellation.moons[idx].root.position-p).normalized()
	camera.fov=fov
	camera.position=p
	camera.look_at(p+direction*100.0+(Vector3.DOWN*24.0 if not sky_centered else Vector3.ZERO))
	r.update_realm(.16,p)
	RenderingServer.render_loop_enabled=true
	for j in range(2):
		await process_frame
		await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	img.save_png(out+"/"+label+".png")
	print("CELESTIAL_CAPTURE ",label," ",img.get_size()," dir=",direction)
	RenderingServer.render_loop_enabled=false
func run():
	RenderingServer.render_loop_enabled=false
	out=ProjectSettings.globalize_path("res://QA/v13")
	DirAccess.make_dir_recursive_absolute(out)
	r=load("res://world/realm.gd").new();root.add_child(r);r.build()
	r.set_quality("medium")
	r.day_night.set_cycle_enabled(false)
	camera=Camera3D.new();root.add_child(camera);camera.current=true;camera.far=720
	# An open diagnostic view above a real outer-valley meadow avoids a nearby
	# castle/forest obscuring dawn and extinction of the low solar disc.
	if "--horizon-only" in OS.get_cmdline_user_args():
		p=Vector3(145,r.height_at(145,120)+10.0,120)
		await snap("sun-dawn-world",6.65,"sun",72.0,false)
		await snap("sunset-world",17.35,"sun",72.0,false)
		await snap("moon-demon-crescent",23.0,"demon0",42.0)
		await snap("moon-demon-hybrid",23.0,"demon1",42.0)
		await snap("moon-demon-black",23.0,"demon2",42.0)
		print("CELESTIAL_CAPTURE_FINISHED")
		quit();return
	# Open valley near Thornwick gives a clear horizon; close-up lunar view
	# from the castle approach keeps the approved surreal skyline visible.
	p=Vector3(r.path_x(-80),r.height_at(r.path_x(-80),-80)+5.0,-80)
	await snap("sun-noon-close",12.0,"sun",17.0)
	await snap("sun-dawn-world",6.40,"sun",72.0,false)
	await snap("sunset-world",17.65,"sun",72.0,false)
	p=Vector3(r.path_x(-187),r.height_at(r.path_x(-187),-187)+3.2,-187)
	await snap("moon-full-close",0.0,"moon",19.0)
	p=Vector3(r.path_x(-80),r.height_at(r.path_x(-80),-80)+4.0,-80)
	await snap("moon-world",22.7,"moon",74.0,false)
	await snap("moon-demon-crescent",23.0,"demon0",42.0)
	await snap("moon-demon-hybrid",23.0,"demon1",42.0)
	await snap("moon-demon-black",23.0,"demon2",42.0)
	r.day_night.day_count=8
	await snap("moon-quarter-close",0.0,"moon",19.0)
	print("CELESTIAL_CAPTURE_FINISHED")
	quit()
