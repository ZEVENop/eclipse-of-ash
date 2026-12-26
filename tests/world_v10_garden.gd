extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
	var r:Node3D=load("res://world/realm.gd").new();root.add_child(r);r.build()
	preload("res://world/pbr_polish.gd").apply(r)
	
	var cam:=Camera3D.new();root.add_child(cam);cam.current=true;cam.fov=70;cam.far=900
	var lamp:=r.street_props[0] as Node3D
	var lp:=lamp.position+Vector3(-signf(lamp.position.x)*.67,2.70,0)
	var eyep:=Vector3(-74,r.height_at(-74,-153)+23,-135)
	var shots:Array=[
		{"name":"garden","p":Vector3(-18,r.height_at(-18,109)+1.6,109),"t":Vector3(-49,2.4,113),"h":23.0},
		{"name":"garden2","p":Vector3(-19,r.height_at(-19,111)+1.6,111),"t":Vector3(-49,4.2,113),"h":23.0},
	]
	for s in shots:
		cam.position=s.p;cam.look_at(s.t)
		r.ensure_world_at(cam.position);r.set_time_of_day(s.h);r.update_realm(.016,cam.position)
		for i in range(4):await process_frame
		await create_timer(.25).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://QA/v10/world_"+s.name+".png")
		print("WORLD_IMAGE ",s.name," draw=",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	quit(0)
