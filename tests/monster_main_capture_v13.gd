extends SceneTree
const Main=preload("res://world/monster_main_visual_v13.gd")
const Roster=preload("res://world/monster_roster_v13.gd")
const Actor=preload("res://combat/actor.gd")
var stage:Node3D
var camera:Camera3D
var out:=""
func _initialize():call_deferred("run")
func run():
	out=ProjectSettings.globalize_path("res://QA/v13");DirAccess.make_dir_recursive_absolute(out)
	var env:=WorldEnvironment.new();root.add_child(env);env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color(.075,.086,.10)
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color(.79,.82,.88);env.environment.ambient_light_energy=.75
	for d in [Vector3(-35,-25,0),Vector3(-40,155,0)]:
		var light:=DirectionalLight3D.new();root.add_child(light);light.rotation_degrees=d;light.light_energy=1.3 if d.y<0 else .68;light.light_color=Color(.95,.95,.99) if d.y<0 else Color(.75,.86,1.0)
	var floor_mesh:=MeshInstance3D.new();floor_mesh.mesh=BoxMesh.new();floor_mesh.mesh.size=Vector3(30,.1,12);floor_mesh.position.y=-.05;root.add_child(floor_mesh)
	var fm:=StandardMaterial3D.new();fm.albedo_color=Color(.16,.17,.19);fm.roughness=.97;floor_mesh.material_override=fm
	camera=Camera3D.new();root.add_child(camera);camera.current=true;camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	var groups:=[["goblin_scout","goblin_archer","goblin_warrior","goblin_bomber"],["goblin_shaman","giant_goblin_chief","survival_zombie","skeleton_footman"],["skeleton_archer","undead_knight","graveyard_ghoul","bone_reaper"],["dark_necromancer","flying_witch","void_warlock","hollow_sage"]]
	var dims:=[2.4,4.8,4.2,5.3]
	for idx in range(groups.size()):
		if is_instance_valid(stage):stage.queue_free();await process_frame
		stage=Node3D.new();root.add_child(stage)
		var span:float=dims[idx];camera.size=span
		camera.position=Vector3(0,span*.55,-9);camera.look_at(Vector3(0,span*.41,0))
		var spacing:float=span*.41
		var units:Array[Dictionary]=[]
		for i in range(groups[idx].size()):
			var id:String=groups[idx][i];var record:Dictionary=Roster.get_record(id)
			var a:=Actor.new();stage.add_child(a)
			var x:float=(1.5-float(i))*spacing
			a.configure(record.model,record.legacy_kind,record.hp,Vector3(x,0.0,0),record.scale)
			if id in ["flying_witch","void_warlock"]:
				var broom:=MeshInstance3D.new();var rod:=CylinderMesh.new();rod.height=1.7*record.scale;rod.top_radius=.04;rod.bottom_radius=.07;broom.mesh=rod;var bm:=StandardMaterial3D.new();bm.albedo_color=Color(.18,.10,.07);broom.material_override=bm;a.add_child(broom);broom.rotation.x=PI*.5;a.set_meta("broom",broom);a.set_meta("broom_scale",record.scale)
				a.position.y=.75
			Main.apply(a,record);a.anim(.1,false)
			if str(record.role)=="archer":a.trigger_anim("ranged")
			units.append({"actor":a,"record":record})
			var label:=Label3D.new();stage.add_child(label);label.text=record.name;label.font_size=34;label.pixel_size=span*.0019;label.outline_size=6;label.position=Vector3(x,-.16,-.12);label.modulate=Color(.95,.93,.83)
			label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		for rec in units:
			Main.animate(rec.actor,rec.record,.12,false)
		for j in range(4):await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out+"/main-monsters-group-%d.png"%idx)
		print("MAIN_VISUAL_CAPTURE ",idx)
	quit()
