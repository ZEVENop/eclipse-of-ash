extends SceneTree
const Actor=preload("res://combat/actor.gd")
const Beast=preload("res://world/monster_beast_visual_v13.gd")
const Roster=preload("res://world/monster_roster_v13.gd")
func _initialize()->void:call_deferred("_run")
func _run()->void:
	var board:=Image.create(1200,900,false,Image.FORMAT_RGB8);board.fill(Color(.05,.06,.07))
	var ids:Array[String]=["water_slime","forest_slime","poison_slime","fire_slime","golden_slime","giant_king_slime","shadow_wolf","cave_spider_queen","moss_treant","stone_gargoyle","horned_minotaur","emerald_cave_wyvern"]
	for i in range(ids.size()):
		var rec:Dictionary=Roster.get_record(ids[i])
		var vp:=SubViewport.new();vp.size=Vector2i(300,300);vp.own_world_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(vp)
		var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color(.055,.060,.075);env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color(.72,.78,.90);env.environment.ambient_light_energy=.68;vp.add_child(env)
		var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-42,-28,0);light.light_energy=2.2;light.shadow_enabled=true;vp.add_child(light)
		var rim:=DirectionalLight3D.new();rim.rotation_degrees=Vector3(-20,145,0);rim.light_color=Color(.46,.67,1);rim.light_energy=1.35;vp.add_child(rim)
		var floor_mesh:=MeshInstance3D.new();floor_mesh.mesh=PlaneMesh.new();floor_mesh.mesh.size=Vector2(100,100);var mat:=StandardMaterial3D.new();mat.albedo_color=Color(.085,.095,.11);mat.roughness=.92;floor_mesh.material_override=mat;vp.add_child(floor_mesh)
		var a:Node3D=Actor.new();vp.add_child(a)
		if str(rec.model)!="":a.configure(rec.model,rec.legacy_kind,rec.hp,Vector3.ZERO,rec.scale)
		Beast.apply(a,rec)
		var h:float=float(a.get_meta("visual_height",10.8*rec.scale))
		var w:float= h*1.5 if ids[i] in ["shadow_wolf","cave_spider_queen"] else h*1.25
		if ids[i]=="emerald_cave_wyvern":w=h*2.1
		var camera:=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=maxf(w,2.1);vp.add_child(camera);camera.position=Vector3(w,h*.95,-w*1.17);camera.look_at(Vector3(0,h*.40,0));camera.current=true
		await process_frame;await RenderingServer.frame_post_draw
		await process_frame;await RenderingServer.frame_post_draw
		var shot:=vp.get_texture().get_image();shot.convert(Image.FORMAT_RGB8)
		board.blit_rect(shot,Rect2i(0,0,300,300),Vector2i((i%4)*300,floori(i/4.0)*300))
		vp.queue_free()
		await process_frame
	board.save_png("/tmp/eclipse-beasts/contact.png")
	quit()
