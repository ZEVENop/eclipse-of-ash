extends SceneTree
func _initialize()->void:call_deferred("run")
func run()->void:
	var r:Node3D=load("res://world/realm.gd").new();root.add_child(r);r.build()
	preload("res://world/pbr_polish.gd").apply(r)
	var pal:Node3D=load("res://world/royal_palace.gd").new();root.add_child(pal);pal.build(r)
	var cam:=Camera3D.new();root.add_child(cam);cam.current=true;cam.fov=70;cam.far=900
	var lamp:=r.street_props[0] as Node3D
	var lp:=lamp.position+Vector3(-signf(lamp.position.x)*.67,2.70,0)
	var eyep:=Vector3(-74,r.height_at(-74,-153)+23,-135)
	var shots:Array=[
		{"name":"gemstones","p":lp+Vector3(1.6,.0,2.0),"t":lp,"h":23.0},
		{"name":"gemstones2","p":lp+Vector3(1.6,.0,2.0),"t":lp,"h":23.0},
		{"name":"garden","p":Vector3(-26,r.height_at(-26,119)+2.0,119),"t":Vector3(-49,1.8,113),"h":23.0},
		{"name":"float","p":Vector3(-22,63,-15),"t":Vector3(-64,76,-59),"h":23.0},
		{"name":"mountain","p":eyep+Vector3(15,6,38),"t":eyep,"h":23.0},
		{"name":"cliff","p":Vector3(r.path_x(-164.0),r.height_at(r.path_x(-164.0),-164)+3.0,-164),"t":Vector3(r.path_x(-178.0),r.height_at(r.path_x(-178.0),-178)+3.0,-178),"h":23.0},
		{"name":"castle","p":Vector3(11,34,-176),"t":Vector3(8,44,-219),"h":23.0},
		{"name":"palace","p":Vector3(-2964,r.height_at(-2910,-60)+16,-97),"t":Vector3(-2910,r.height_at(-2910,-60)+23,-60),"h":23.0},
	]
	for s in shots:
		cam.position=s.p;cam.look_at(s.t)
		r.ensure_world_at(cam.position);r.set_time_of_day(s.h);r.update_realm(.016,cam.position)
		for i in range(12):await process_frame
		await create_timer(.25).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://QA/v10/world_"+s.name+".png")
		print("WORLD_IMAGE ",s.name," draw=",root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME))
	quit(0)
