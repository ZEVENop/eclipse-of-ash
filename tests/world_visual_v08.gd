extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
	var r=load("res://world/realm.gd").new();root.add_child(r);r.build();preload("res://world/pbr_polish.gd").apply(r)
	var cam:=Camera3D.new();root.add_child(cam);cam.current=true;cam.fov=72;cam.far=800
	var shots:Array=[{"name":"day_ascent","z":-160.0,"off":0.0,"d":Vector3(0,.16,-1),"hour":12.0},{"name":"night_ascent","z":-160.0,"off":0.0,"d":Vector3(0,.16,-1),"hour":23.0},{"name":"night_ornate_edge","z":-183.0,"off":0.0,"d":Vector3(.34,.03,-1),"hour":23.0},{"name":"day_ravine","z":-165.0,"off":1.22,"d":Vector3(.9,-.28,-.56),"hour":12.0},{"name":"gate_paving","z":-195.0,"off":0.0,"d":Vector3(0,.17,-1),"hour":12.0}]
	for s in shots:
		var x:float=r.path_x(s.z)+s.off
		var p:=Vector3(x,r.height_at(x,s.z)+2.65,s.z)
		cam.position=p;cam.look_at(p+s.d*20.0)
		r.set_time_of_day(s.hour);r.update_realm(.016,p)
		for i in range(5):await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("/tmp/v08_"+s.name+".png")
		print("VISUAL ",s.name)
	quit(0)
