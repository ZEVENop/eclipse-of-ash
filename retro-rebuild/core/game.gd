extends Node3D
const Realm=preload("res://world/realm.gd")
const Soundscape=preload("res://audio/soundscape.gd")
const Campaign=preload("res://story/campaign.gd")
const Actor=preload("res://combat/actor.gd")
const Battle=preload("res://combat/battle.gd")
const HUD=preload("res://ui/hud.gd")
const Intro=preload("res://cutscenes/eclipse_intro.gd")
const Kingdom=preload("res://world/streamed_kingdom.gd")
const Interiors=preload("res://world/interiors.gd")
var realm:Node3D
var kingdom:Node3D
var interiors:Node3D
var interior_kind:=""
var current_class:="swordsman"
var aiming:=false
var castle_pass:=Vector3.ZERO
var castle_exit:=Vector3.ZERO
var npc_actors:Array[Node3D]=[]
var riel_cards:Array[Node3D]=[]
var gnome:Node3D
var door_markers:Array[Node3D]=[]
var beacon:MeshInstance3D
var navigation_marker:Node3D
var saved_checkpoint:=Vector3.ZERO
var sound:Node3D
var campaign
var hero:Node3D
var horse:Node3D
var battle:Node3D
var ui:CanvasLayer
var intro:Node3D
var camera:Camera3D
var player_body:CharacterBody3D
var camera_arm:SpringArm3D
var mode:="menu"
var elapsed:=0.0
var demo:=false
var demo_mode:="gameplay"
var demo_side:=false
var demo_timer:=0.0
var riding:=false
var first_person:=false
var direction:=Vector3.ZERO
var velocity:=Vector3.ZERO
var camera_yaw:=0.0
var pitch:=0.13
var smooth_yaw:=0.0
var smooth_pitch:=0.13
var jump_height:=0.0
var jump_velocity:=0.0
var grounded:=true
var lock_target:Node3D
var view_weapon:Node3D
var camera_probe:=SphereShape3D.new()
var last_nav_update:=0.0
const WALK_SPEED:=1.85
const SPRINT_SPEED:=5.5
const GRAVITY:=17.5
const JUMP_SPEED:=5.8
const CAMERA_MASK:=2
var dodge:=0.0
var walk_clock:=0.0
var message:=""
var message_timer:=0.0
var lightning:=0.0
var storm_clock:=0.0
var storm_bolt:MeshInstance3D
var rain:GPUParticles3D
var arc:MeshInstance3D
var sigil_marker:MeshInstance3D
var step_time:=0.0
var hearth_clock:=0.0
var frames:=0
var demo_stage:=0
var demo_reported:=false
var touch_look_id:=-1
var last_touch:=Vector2.ZERO
func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--demo"):
			demo=true
			demo_side=arg.contains("side")
			if arg.contains("intro"):demo_mode="intro"
			elif arg.contains("valley"):demo_mode="valley"
			elif arg.contains("ascent"):demo_mode="ascent"
			elif arg.contains("forest"):demo_mode="forest"
	realm=Realm.new()
	add_child(realm)
	realm.build()
	kingdom=Kingdom.new()
	realm.add_child(kingdom)
	kingdom.build(realm)
	realm.kingdom=kingdom
	_make_physics_floor()
	interiors=Interiors.new()
	add_child(interiors)
	interiors.build()
	_build_interior_npcs()
	sound=Soundscape.new()
	add_child(sound)
	campaign=Campaign.new()
	hero=Actor.new()
	add_child(hero)
	var hero_path:="res://assets/actors/hero_rigged.glb" if ResourceLoader.exists("res://assets/actors/hero_rigged.glb") else "res://assets/actors/hero.glb"
	hero.configure(hero_path,"hero",100,Vector3(0,realm.road_y(6),6))
	_make_player_body()
	horse=Actor.new()
	add_child(horse)
	var horse_path:="res://assets/actors/horse_rigged.glb" if ResourceLoader.exists("res://assets/actors/horse_rigged.glb") else "res://assets/actors/horse.glb"
	horse.configure(horse_path,"horse",100,hero.position)
	horse.hide()
	battle=Battle.new()
	add_child(battle)
	battle.setup(realm,sound,campaign,hero)
	camera=Camera3D.new()
	camera.fov=68
	camera.near=0.07
	camera.far=220
	add_child(camera)
	var listener:=AudioListener3D.new()
	camera.add_child(listener)
	listener.make_current()
	camera.current=true
	camera_probe.radius=0.25
	camera_arm=SpringArm3D.new()
	camera_arm.name="CollisionSpringArm"
	camera_arm.shape=camera_probe
	camera_arm.collision_mask=CAMERA_MASK
	camera_arm.margin=0.18
	camera_arm.spring_length=3.15
	add_child(camera_arm)
	_make_view_weapon()
	camera.position=Vector3(0,3.75,11.5)
	camera.look_at(Vector3(0,3,-18))
	ui=HUD.new()
	add_child(ui)
	ui.action.connect(action)
	ui.start_game.connect(start_game)
	ui.skip_intro.connect(func():
		if is_instance_valid(intro): intro.skip()
	)
	ui.ending.connect(choose_ending)
	make_fx()
	_build_beacon()
	_build_navigation_marker()
	_build_castle_pass()
	if demo:
		call_deferred("start_game",false,demo_mode=="intro")
func make_fx() -> void:
	arc=MeshInstance3D.new()
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(32):
		var a:float=-1.35+i/32.0*2.7
		var b:float=-1.35+(i+1)/32.0*2.7
		var p:=Vector3(sin(a)*1.65,0,-cos(a)*1.65)
		var q:=Vector3(sin(b)*1.65,0,-cos(b)*1.65)
		var r:=Vector3(sin(a)*2.25,0,-cos(a)*2.25)
		var s:=Vector3(sin(b)*2.25,0,-cos(b)*2.25)
		for v in [p,q,r,r,q,s]:st.add_vertex(v)
	st.generate_normals()
	arc.mesh=st.commit()
	var m:=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color=Color(1.0,0.82,0.42,0.6)
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	arc.material_override=m
	add_child(arc)
	arc.hide()
	sigil_marker=MeshInstance3D.new()
	var g:=TorusMesh.new()
	g.inner_radius=0.27
	g.outer_radius=0.56
	g.rings=20
	g.ring_segments=8
	sigil_marker.mesh=g
	var sm:=StandardMaterial3D.new()
	sm.albedo_color=Color(0.24,0.72,1)
	sm.emission_enabled=true
	sm.emission=Color(0.12,0.7,1)
	sigil_marker.material_override=sm
	add_child(sigil_marker)
	sigil_marker.position=Vector3(realm.path_x(-101),realm.road_y(-101)+1.0,-101)
	rain=GPUParticles3D.new()
	rain.amount=400
	rain.lifetime=1.25
	rain.emitting=false
	var pm:=ParticleProcessMaterial.new()
	pm.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents=Vector3(9.0,2.5,11.0)
	pm.direction=Vector3(0.17,-1,0.1)
	pm.spread=7
	pm.initial_velocity_min=7
	pm.initial_velocity_max=12
	pm.gravity=Vector3(0,-12,0)
	rain.process_material=pm
	var streak:=BoxMesh.new()
	streak.size=Vector3(0.014,0.34,0.014)
	var rm:=StandardMaterial3D.new()
	rm.albedo_color=Color(0.56,0.74,1,0.5)
	rm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	streak.material=rm
	rain.draw_pass_1=streak
	add_child(rain)
func start_game(chill:bool, with_intro:bool) -> void:
	campaign.chill=chill
	if with_intro:
		mode="intro"
		ui.switch("intro")
		hero.hide()
		for e in battle.enemies:e.hide()
		intro=Intro.new()
		add_child(intro)
		intro.prepare(camera,realm,sound,ui)
	else:
		enter_world()
func enter_world() -> void:
	mode="play"
	ui.switch("play")
	hero.show()
	hero.position=Vector3(realm.path_x(5),realm.road_y(5),5)
	hero.rotation.y=0
	velocity=Vector3.ZERO
	camera_yaw=0
	smooth_yaw=0
	pitch=0.13
	smooth_pitch=pitch
	jump_height=0
	jump_velocity=0
	grounded=true
	lock_target=null
	camera.position=hero.position+Vector3(0,2.9,5.6)
	camera.look_at(hero.position+Vector3(0,1.2,-2.5))
	for e in battle.enemies:e.visible=not campaign.chill and not e.dead
	message="Thornwick Hamlet · SAFE ZONE"
	message_timer=3
	if demo and demo_mode in ["valley","forest","ascent"]:
		var z:float=-56.0 if demo_mode=="valley" else (-83.0 if demo_mode=="forest" else -162.0)
		hero.position=Vector3(realm.path_x(z),realm.road_y(z),z)
		camera.position=hero.position+Vector3(0,3,6)
		camera.look_at(hero.position+Vector3(0,1.2,-2.0))
		campaign.kills=3
		campaign.smith=true
		campaign.tavernkeeper=true
		campaign.riel=true
		battle.skills_unlocked=true
		campaign.act=1 if demo_mode!="ascent" else 2
		if demo_mode=="ascent":
			campaign.fiend=true
			campaign.sigil=true
			action("mount")
			storm_clock=3.8
		if demo_mode=="forest":campaign.fiend=true
		if demo_side:
			camera_yaw=-1.18
			smooth_yaw=camera_yaw
	player_body.global_position=Vector3(hero.position.x,realm.height_at(hero.position.x,hero.position.z)+0.1,hero.position.z)
	player_body.velocity=Vector3.ZERO
	camera_arm.global_position=hero.position+Vector3.UP*1.63
	if camera.get_parent()!=camera_arm:camera.reparent(camera_arm,true)
func choose_ending(ch:String) -> void:
	if campaign.choose(ch):ui.finish(false,ch)
func action(n:String) -> void:
	if n.begins_with("class_"):
		_select_class(n.trim_prefix("class_"))
		return
	if n=="continue" and mode=="menu":
		_load_checkpoint()
		return
	if mode!="play":return
	if n=="aim_start":
		aiming=current_class in ["mage","elf"]
		return
	if n=="aim_release":
		if aiming:
			battle.aim_direction=-camera.global_transform.basis.z
			battle.strike("bolt")
			aiming=false
		return
	match n:
		"strike","heavy","bolt","cannon":battle.strike(n)
		"flask":
			if battle.heal_flask():
				message="Healing Flask used"
				message_timer=1.5
		"guard":
			hero.trigger_anim("guard")
			battle.parry()
		"guard_release":
			if hero.rig:hero.rig.release_action()
		"jump":
			if (player_body.is_on_floor() or grounded) and not riding and dodge<=0:
				grounded=false
				jump_velocity=JUMP_SPEED
				player_body.velocity.y=JUMP_SPEED
				jump_height=0.01
				hero.trigger_anim("jump")
		"lock":
			if is_instance_valid(lock_target):lock_target=null
			elif not campaign.chill and hero.position.z<-43.0:lock_target=battle.nearest(25.0)
			if ui.has_method("set_locked"):ui.set_locked(is_instance_valid(lock_target))
		"quality_low","quality_medium","quality_high":
			if realm.has_method("set_quality"):realm.set_quality(n.trim_prefix("quality_"))
			rain.amount=120 if n=="quality_low" else (250 if n=="quality_medium" else 400)
		"music_source":
			var personal:bool=sound.toggle_music_source()
			if ui.has_method("set_music_source"):ui.set_music_source(personal)
		"music":
			if sound.has_method("toggle_music"):sound.toggle_music()
			else:sound.toggle()
		"skill1","skill2","skill3":
			var i:int=int(n.right(1))-1
			if battle.skill(i):
				if i==1:
					var forward:Vector3=-hero.transform.basis.z
					for step in range(1,7):
						var next:=player_body.position+forward*0.45
						if not _legal_position(next):break
						if step==1 or step==4:_shadow_afterimage(player_body.position)
						battle.flash(player_body.position+Vector3.UP*0.75,Color(0.32,0.17,0.7),0.17)
						player_body.position=next
					hero.position=player_body.position
				message=["ECLIPSE SLASH","SHADOW DASH","EMERALD RUNE BURST"][i]
				message_timer=1.5
			elif not battle.skills_unlocked:
				message="Speak to RIEL at the Tavern to unlock magic."
				message_timer=1.8
		"roll":
			if battle.stamina>=20 and not riding:
				battle.stamina-=20
				hero.trigger_anim("dodge")
				battle.invulnerability=0.45
				dodge=0.35
				sound.cue("sword",hero.position,-5)
		"mount":
			if not interior_kind.is_empty():return
			riding=not riding
			jump_height=0
			jump_velocity=0
			grounded=true
			horse.visible=riding
			message="Warhorse summoned" if riding else "Dismounted"
			message_timer=1.5
		"view":
			first_person=not first_person
		"sheathe":
			hero.sword_sheathed=not hero.sword_sheathed
			sound.cue("parry",hero.position,-12)
		"sound":sound.toggle()
		"talk":_interact()
func _input(event:InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if mode=="intro" and is_instance_valid(intro):intro.skip()
				elif mode=="play" and ui.has_method("toggle_pause"):ui.toggle_pause()
			KEY_SPACE:action("strike")
			KEY_J:action("jump")
			KEY_H:action("heavy")
			KEY_L:action("lock")
			KEY_Q:action("bolt")
			KEY_E:action("cannon")
			KEY_SHIFT:action("roll")
			KEY_M:action("mount")
			KEY_F:action("talk")
			KEY_V:action("view")
			KEY_R:action("sheathe")
			KEY_C:action("sound")
	if event is InputEventScreenTouch:
		if event.pressed and touch_look_id<0 and mode=="play" and event.position.x>get_viewport().get_visible_rect().size.x*0.50 and (not ui.has_method("ui_blocks_input") or not ui.ui_blocks_input(event.position)):
			touch_look_id=event.index
			last_touch=event.position
		elif not event.pressed and event.index==touch_look_id:touch_look_id=-1
	if event is InputEventScreenDrag and event.index==touch_look_id:
		camera_yaw-=event.relative.x*0.006
		pitch=clampf(pitch-event.relative.y*0.006,deg_to_rad(-65.0),deg_to_rad(65.0))
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		camera_yaw-=event.relative.x*0.005
		pitch=clampf(pitch-event.relative.y*0.004,deg_to_rad(-65.0),deg_to_rad(65.0))

func input_axis() -> Vector2:
	var result:Vector2=ui.move_axis()
	result.x+=float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	result.y+=float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	return result.limit_length()

func auto_demo(dt:float) -> Vector3:
	demo_timer+=dt
	var z:float=hero.position.z
	if demo_mode=="ascent" or demo_mode=="forest":
		if demo_mode=="ascent" and not riding:action("mount")
		return Vector3((realm.path_x(z-1.8)-hero.position.x)*0.85,0,-1).normalized()
	var enemy:Node3D=battle.nearest(16.0)
	if demo_mode=="valley":
		for shot in battle.shots:
			if not shot.friendly and shot.node.position.distance_to(hero.position+Vector3.UP)<3.65:
				action("strike")
		if enemy and enemy.kind=="fiend":
			if absf(enemy.position.z-z)>6.0:
				return Vector3((realm.path_x(z-1.0)-hero.position.x)*0.55,0,-1).normalized()
			return Vector3.ZERO
	if demo_timer<0.6:return Vector3.ZERO
	if enemy and enemy.position.distance_to(hero.position)<3.1:
		var to:Vector3=enemy.position-hero.position
		to.y=0
		if to.length()>0.1:hero.rotation.y=atan2(-to.x,-to.z)
		action("strike")
		return Vector3.ZERO
	return Vector3((realm.path_x(z-1.0)-hero.position.x)*0.55,0,-1).normalized()
func _physics_process(dt:float) -> void:
	elapsed+=dt
	frames+=1
	if not is_instance_valid(realm):return
	realm.update_realm(dt,camera.global_position)
	if interior_kind.is_empty():kingdom.stream(hero.position)
	if mode=="menu":
		camera.position=Vector3(sin(elapsed*0.18)*1.2,3.2,11.4)
		camera.look_at(Vector3(-1.0,3.6,-25.0))
		return
	if mode=="intro":
		if intro.update_intro(dt):enter_world()
		return
	if mode!="play":return
	if ui.has_method("overlay_open") and ui.overlay_open():return
	if demo and not demo_reported and demo_timer>25:
		print("CAPTURE gameplay elapsed=",demo_timer," hero=",hero.position," act=",campaign.act," frames=",frames)
		demo_reported=true
	var d:=input_axis()
	var v:=Vector3(d.x,0,d.y).rotated(Vector3.UP,smooth_yaw)
	if demo and demo_mode!="intro":v=auto_demo(dt)
	var moving:=v.length()>0.05
	battle.guard=ui.guard_held or Input.is_key_pressed(KEY_G)
	if dodge>0:
		dodge=maxf(0,dodge-dt)
		if not moving:v=-hero.transform.basis.z
		moving=true
	var sprint:bool=(ui.has_method("sprint_active") and ui.sprint_active()) or Input.is_key_pressed(KEY_CTRL)
	var speed:float=8.8 if riding else (SPRINT_SPEED if sprint else WALK_SPEED)
	if battle.guard:speed*=0.48
	if dodge>0:speed*=2.0
	velocity=velocity.move_toward(v*speed,dt*20.0)
	if moving:
		var desired:=atan2(-v.x,-v.z)
		hero.rotation.y=lerp_angle(hero.rotation.y,desired,1.0-exp(-dt*9.0))
	# CharacterBody3D capsule + real triangulated floor, gravity and is_on_floor().
	# Existing traversal bounds keep the character on the original cliff/bridge road.
	if Vector2(hero.position.x-player_body.position.x,hero.position.z-player_body.position.z).length()>0.10:
		player_body.position=Vector3(hero.position.x,_ground(hero.position)+0.10,hero.position.z)
		player_body.velocity.y=0.0
		grounded=true
	var horizontal:=velocity if battle.hitstop<=0 else Vector3.ZERO
	var proposed:=player_body.position+horizontal*dt
	if not _legal_position(proposed):
		if not _legal_position(Vector3(proposed.x,proposed.y,player_body.position.z)):horizontal.x=0.0
		if not _legal_position(Vector3(player_body.position.x,proposed.y,proposed.z)):horizontal.z=0.0
		if not _legal_position(player_body.position+horizontal*dt):horizontal=Vector3.ZERO
	player_body.velocity.x=horizontal.x
	player_body.velocity.z=horizontal.z
	if not player_body.is_on_floor() or player_body.velocity.y>0:player_body.velocity.y-=GRAVITY*dt
	else:player_body.velocity.y=-0.2
	player_body.move_and_slide()
	grounded=player_body.is_on_floor()
	var ground:float=_ground(player_body.position)
	# If a future terrain cell is broken, recover instead of falling forever.
	if player_body.position.y<ground-2.5:
		player_body.position.y=ground+0.1
		player_body.velocity.y=0
		grounded=true
	jump_height=maxf(0.0,player_body.position.y-ground)
	if grounded:jump_height=0.0
	jump_velocity=player_body.velocity.y
	var rider_offset:float={"swordsman":0.80,"mage":0.82,"elf":0.77,"dwarf":1.03}.get(current_class,0.80) if horse.has_skeleton() else 0.58
	hero.position=player_body.position+Vector3.UP*(rider_offset if riding else 0.03)
	hero.anim(dt,moving,1.0 if sprint or riding else 0.76,riding,Vector2(player_body.velocity.x,player_body.velocity.z).length())
	if not grounded and hero.visual and not hero.has_skeleton():
		var lr=hero.pivots.get("Leg_R")
		var ll=hero.pivots.get("Leg_L")
		if lr is Node3D:lr.rotation.x=-0.42
		if ll is Node3D:ll.rotation.x=0.32

	hero.rotation.z=0.38*sin(dodge*9) if dodge>0 else 0.0
	if hero.visual and not hero.has_skeleton():hero.visual.rotation.x=(0.35-dodge)/0.35*TAU if dodge>0 else 0.0
	horse.position=Vector3(hero.position.x,player_body.position.y+0.03,hero.position.z)
	horse.rotation.y=hero.rotation.y
	horse.anim(dt,moving,1.5,false,velocity.length())
	if moving:
		walk_clock+=dt
		if grounded and walk_clock>(0.24 if riding else (0.38 if sprint else 0.67)):
			walk_clock=0
			sound.cue("hoof",horse.position if riding else hero.position,-7 if riding else -18)
	battle.update(dt)
	if not interior_kind.is_empty():
		hearth_clock+=dt
		if hearth_clock>3.0:
			hearth_clock=0.0
			sound.cue("crackle",hero.position,-23)
		campaign.zone_title="THORNWICK · "+interior_kind.to_upper()
		if interiors.exit_trigger(interior_kind,hero.position):_leave_interior()
	else:campaign.update(hero.position.z)
	if riding and hero.position.z<-153 and hero.position.z>-203:campaign.rode_storm=true
	for npc in npc_actors:
		if npc.visible:npc.anim(dt,false)
	for card in riel_cards:
		var t:float=elapsed*1.5+float(card.get_meta("phase",0.0))
		card.position=Vector3(cos(t)*0.82,1.2+sin(t*2.0)*0.25,sin(t)*0.82)
		card.rotation.y=t
	if is_instance_valid(gnome):
		gnome.visible=hero.position.distance_to(gnome.position)<28.0
		if gnome.visible:gnome.anim(dt,false)
	arc.visible=battle.arc_timer>0
	if arc.visible:
		arc.position=hero.position+Vector3.UP*1.05
		arc.rotation.y=hero.rotation.y+sin(battle.arc_timer*12)*0.8
	sigil_marker.rotation.y=elapsed
	var sigil_near:bool=hero.position.distance_to(sigil_marker.position)<4
	if campaign.fiend and sigil_near and not campaign.sigil:
		campaign.sigil=true
		sigil_marker.hide()
		message="Sigil of Iron recovered"
		message_timer=3
		sound.cue("coin",hero.position)
	# Storm at the castle approach: delayed thunder follows each lightning flash.
	var storm:=hero.position.z < -112
	rain.emitting=storm
	rain.position=hero.position+Vector3(0,7,0)
	if storm:
		storm_clock+=dt
		if storm_clock>4.3:
			storm_clock=0
			lightning=0.20
			get_tree().create_timer(0.85).timeout.connect(func():sound.cue("thunder",hero.position,2))
	lightning=maxf(0,lightning-dt)
	realm.storm_light.light_energy=lightning*18
	_update_camera(dt)
	last_nav_update+=dt
	if last_nav_update>0.18 and ui.has_method("set_navigation"):
		last_nav_update=0.0
		var goal_z:float=campaign.objective_z()
		var goal_pos:=Vector3(realm.path_x(goal_z),realm.road_y(goal_z),goal_z)
		if campaign.mission_step()==1:goal_pos=interiors.exit_spawn("tavern")
		ui.set_navigation(interiors.exit_spawn(interior_kind) if not interior_kind.is_empty() else hero.position,goal_pos,realm,hero.rotation.y)
		if ui.has_method("has_waypoint") and ui.has_waypoint():goal_pos=ui.get_waypoint()
		navigation_marker.position=goal_pos
		navigation_marker.visible=interior_kind.is_empty() and hero.position.distance_to(goal_pos)>2.0 and hero.position.distance_to(goal_pos)<85.0
	message_timer=maxf(0,message_timer-dt)
	var hint:=""
	var door=_near_door()
	var near_interaction:=false
	if not interior_kind.is_empty():
		var near=_near_interior_pin()
		near_interaction=not near.is_empty() or interiors.exit_trigger(interior_kind,hero.position)
		hint="TALK · "+str(near.get("title","Exit through doorway")) if not near.is_empty() else "Exit through the doorway"
	elif not door.is_empty():
		near_interaction=true
		hint="TALK · ENTER "+str(door.title)
	elif hero.position.distance_to(castle_pass)<3.5:hint="TALK · CROSS THE CASTLE PASSAGE"
	elif hero.position.distance_to(castle_exit)<3.5:hint="TALK · RETURN TO OBSIDIAN CASTLE"
	elif hero.position.z<-190 and hero.position.distance_to(beacon.position)<5:hint="TALK · LIGHT ECLIPSE BEACON"
	elif realm.alchemist and hero.position.distance_to(realm.alchemist.position)<5.5:hint="TALK · Thornwick alchemist"
	elif is_instance_valid(gnome) and hero.position.distance_to(gnome.position)<3.5:hint="TALK · Bell-Tower Gnome"
	elif hero.position.z>-43.0:hint="SAFE ZONE · Thornwick Hamlet"
	elif storm:hint="STORM ASCENT · Follow the winding road"
	elif hero.position.z<-48 and hero.position.z>-76:hint="GUARD / PARRY to return incoming fireballs"
	if hint.begins_with("TALK"):near_interaction=true
	if interior_kind.is_empty() and hero.position.z<-172 and hero.position.z>-203 and campaign.mission_step()<3 and not near_interaction:
		hint="Explore freely · Castle bosses unlock after the Valley mission."
	if ui.has_method("set_context_controls"):ui.set_context_controls(near_interaction,not interior_kind.is_empty())
	if battle.feedback_time>0:hint=battle.feedback
	if message_timer>0:hint=message
	ui.refresh(campaign,battle,hint)
	if ui.has_method("set_flasks"):ui.set_flasks(battle.flasks)
	for i in range(3):
		if ui.has_method("set_skill_state"):ui.set_skill_state("skill"+str(i+1),battle.skill_cd[i]/battle.SKILL_MAX[i])
	if battle.health<=0:
		mode="ending"
		ui.finish(true)


func _exit_tree() -> void:
	if is_instance_valid(battle):
		battle.campaign=null
	campaign=null

func _make_view_weapon() -> void:
	if ResourceLoader.exists("res://assets/actors/greatsword_fpp.glb"):
		view_weapon=load("res://assets/actors/greatsword_fpp.glb").instantiate()
		camera.add_child(view_weapon)
		view_weapon.position=Vector3(0.55,-0.68,-1.05)
		view_weapon.rotation_degrees=Vector3(-15,-22,-32)
		view_weapon.scale=Vector3.ONE*0.48
		view_weapon.hide()
		return
	if not hero.visual:return
	var sword=hero.visual.find_child("Sword",true,false)
	var temp:Node3D
	if not sword:
		temp=load("res://assets/actors/hero.glb").instantiate()
		sword=temp.find_child("Sword",true,false)
	if sword is Node3D:
		view_weapon=sword.duplicate()
		camera.add_child(view_weapon)
		view_weapon.position=Vector3(0.53,-0.68,-1.05)
		view_weapon.rotation_degrees=Vector3(-15,-22,-32)
		view_weapon.scale=Vector3.ONE*0.72
		view_weapon.hide()
	if is_instance_valid(temp):temp.free()

func _clip_camera(pivot:Vector3, desired:Vector3) -> Vector3:
	var motion:=desired-pivot
	if motion.length()<0.1:return desired
	var space:=get_world_3d().direct_space_state
	var query:=PhysicsRayQueryParameters3D.create(pivot,desired,CAMERA_MASK)
	var ray:=space.intersect_ray(query)
	var fraction:=1.0
	if not ray.is_empty():
		fraction=clampf((pivot.distance_to(ray.position)-camera_probe.radius)/motion.length(),0.04,1.0)
	var shape_query:=PhysicsShapeQueryParameters3D.new()
	shape_query.shape=camera_probe
	shape_query.transform=Transform3D(Basis.IDENTITY,pivot)
	shape_query.motion=motion
	shape_query.collision_mask=CAMERA_MASK
	shape_query.collide_with_areas=false
	shape_query.collide_with_bodies=true
	var result:=space.cast_motion(shape_query)
	if result.size()>=2:
		fraction=minf(fraction,maxf(0.04,result[0]-0.025))
	var pos:=pivot+motion*fraction
	if _legal_position(pos):
		pos.y=maxf(pos.y,_ground(pos)+0.23)
	return pos

func _update_camera(dt:float) -> void:
	if is_instance_valid(lock_target):
		if lock_target.dead or hero.position.distance_to(lock_target.position)>36.0:
			lock_target=null
			if ui.has_method("set_locked"):ui.set_locked(false)
		else:
			var toward:Vector3=(lock_target.position+Vector3.UP*1.2)-(hero.position+Vector3.UP*1.55)
			camera_yaw=atan2(-toward.x,-toward.z)
			pitch=clampf(atan2(toward.y,Vector2(toward.x,toward.z).length()),deg_to_rad(-65),deg_to_rad(65))
	smooth_yaw=lerp_angle(smooth_yaw,camera_yaw,1.0-exp(-dt*15.0))
	smooth_pitch=lerpf(smooth_pitch,pitch,1.0-exp(-dt*15.0))
	var dir:=Vector3(0,sin(smooth_pitch),-cos(smooth_pitch)).rotated(Vector3.UP,smooth_yaw).normalized()
	var right:=Vector3.RIGHT.rotated(Vector3.UP,smooth_yaw)
	var pivot:=hero.position+Vector3.UP*(1.63 if not riding else 1.52)
	if hero.visual:hero.visual.visible=not first_person
	if is_instance_valid(view_weapon):
		view_weapon.visible=first_person and not hero.sword_sheathed and current_class in ["swordsman","dwarf"]
		view_weapon.rotation.z=-0.55+sin(hero.attack*PI)*1.4
		view_weapon.position.y=-0.68+sin(elapsed*4.0)*minf(velocity.length()*0.005,0.04)
	if first_person:
		camera_arm.global_position=pivot
		camera_arm.look_at(pivot+dir)
		camera_arm.spring_length=0.0
		camera.position=Vector3.ZERO
		camera.rotation=Vector3.ZERO
		return
	var distance:=4.6 if riding else (2.3 if aiming else 3.15)
	var arm_pivot:=pivot+right*0.48+Vector3.UP*0.12
	arm_pivot+=right*sin(elapsed*38)*battle.shake*0.07
	if grounded and velocity.length()>0.1:arm_pivot.y+=sin(elapsed*(11.0 if riding else 7.0))*0.022
	camera_arm.global_position=arm_pivot
	camera_arm.look_at(arm_pivot+dir)
	var wanted:=arm_pivot-dir*distance
	var clipped:=_clip_camera(arm_pivot,wanted)
	camera_arm.spring_length=maxf(0.06,arm_pivot.distance_to(clipped))
	camera.position=Vector3(0,0,camera_arm.spring_length)
	camera.rotation=Vector3.ZERO

func _make_physics_floor() -> void:
	if not realm.terrain_mesh:return
	var floor_body:=StaticBody3D.new()
	floor_body.name="TerrainPhysicsFloor"
	floor_body.collision_layer=1
	floor_body.collision_mask=0
	var shape:ConcavePolygonShape3D=realm.terrain_mesh.mesh.create_trimesh_shape()
	shape.backface_collision=true
	var collider:=CollisionShape3D.new()
	collider.shape=shape
	floor_body.add_child(collider)
	realm.add_child(floor_body)

func _make_player_body() -> void:
	player_body=CharacterBody3D.new()
	player_body.name="IronboundPhysics"
	player_body.collision_layer=1
	player_body.collision_mask=1
	player_body.floor_snap_length=0.45
	player_body.floor_max_angle=deg_to_rad(50)
	player_body.max_slides=5
	var capsule:=CapsuleShape3D.new()
	capsule.radius=0.30
	capsule.height=1.65
	var collider:=CollisionShape3D.new()
	collider.shape=capsule
	collider.position.y=0.825
	player_body.add_child(collider)
	add_child(player_body)
	player_body.position=hero.position+Vector3.UP*0.1

func _legal_position(p:Vector3)->bool:
	return interiors.legal_position(p) if not interior_kind.is_empty() else realm.legal_position(p)

func _ground(p:Vector3)->float:
	return interiors.floor_height(p) if not interior_kind.is_empty() else realm.height_at(p.x,p.z)

func _build_interior_npcs()->void:
	for d in interiors.outdoor_doors():
		var l:=Label3D.new()
		l.text=str(d.title)
		l.font_size=46
		l.pixel_size=0.004
		l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		l.modulate=Color(1,0.77,0.34)
		l.outline_size=10
		add_child(l)
		l.position=d.position+Vector3.UP*1.9
		door_markers.append(l)
	for kind in ["tavern","alchemist","blacksmith"]:
		for p in interiors.interaction_pins(kind):
			var model_name:String={"tavernkeep":"troll","riel":"riel","alchemy_vendor":"mage","upgrade_forge":"dwarf"}.get(p.id,"")
			if model_name.is_empty():continue
			var a:=Actor.new()
			add_child(a)
			var file:="res://assets/actors/"+model_name+".glb"
			if not ResourceLoader.exists(file):file="res://assets/actors/wizard.glb"
			a.configure(file,"npc",100,p.position+Vector3(0,0,-0.5),1.0)
			a.rotation.y=PI
			a.set_meta("room",kind)
			a.hide()
			var tag:=Label3D.new()
			tag.text={"tavernkeep":"BARKKEEPER","riel":"RIEL","alchemy_vendor":"ALCHEMIST","upgrade_forge":"BLACKSMITH"}.get(p.id,"NPC")
			tag.position.y=2.2
			tag.pixel_size=0.004
			tag.font_size=48
			tag.modulate=Color(1,0.84,0.5)
			tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			tag.outline_size=9
			a.add_child(tag)
			npc_actors.append(a)
			if p.id=="riel":
				for index in range(4):
					var card:=MeshInstance3D.new()
					var b:=BoxMesh.new()
					b.size=Vector3(0.16,0.25,0.025)
					card.mesh=b
					var mat:=StandardMaterial3D.new()
					mat.albedo_color=Color(0.12,0.52,0.30)
					mat.emission_enabled=true
					mat.emission=Color(0.15,0.9,0.44)
					card.material_override=mat
					card.set_meta("phase",index*1.57)
					a.add_child(card)
					riel_cards.append(card)
	var gnome_path:="res://assets/actors/gnome.glb"
	if ResourceLoader.exists(gnome_path):
		gnome=Actor.new()
		add_child(gnome)
		var z:float=-42.0
		var x:float=realm.path_x(z)+3.4
		gnome.configure(gnome_path,"npc",100,Vector3(x,realm.height_at(x,z),z),0.82)
		var tag:=Label3D.new()
		tag.text="BELL-TOWER GNOME"
		tag.position.y=1.8
		tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		tag.pixel_size=.0035
		gnome.add_child(tag)

func _near_door()->Dictionary:
	if not interior_kind.is_empty():return {}
	var best:Dictionary={}
	var dist:=2.15
	for d in interiors.outdoor_doors():
		var v:float=hero.position.distance_to(d.position)
		if v<dist:dist=v;best=d
	return best

func _near_interior_pin()->Dictionary:
	if interior_kind.is_empty():return {}
	var best:Dictionary={}
	var dist:=3.2
	for p in interiors.interaction_pins(interior_kind):
		var v:float=hero.position.distance_to(p.position)
		if v<dist and v<p.radius+0.7:dist=v;best=p
	return best

func _teleport(p:Vector3)->void:
	velocity=Vector3.ZERO
	player_body.position=p+Vector3.UP*0.07
	player_body.velocity=Vector3.ZERO
	hero.position=p
	jump_height=0
	jump_velocity=0
	grounded=true
	camera_arm.global_position=p+Vector3.UP*1.63

func _enter_interior(kind:String)->void:
	riding=false
	horse.hide()
	interior_kind=kind
	interiors.set_active(kind)
	for npc in npc_actors:npc.visible=npc.get_meta("room","")==kind
	_teleport(interiors.enter(kind))
	camera_yaw=0.0
	message="Entered "+kind.capitalize()
	message_timer=2

func _leave_interior()->void:
	if interior_kind.is_empty():return
	var p:Vector3=interiors.exit_spawn(interior_kind)
	interior_kind=""
	interiors.set_active("")
	for npc in npc_actors:npc.hide()
	_teleport(p)
	message="Thornwick Hamlet · SAFE"
	message_timer=2

func _build_beacon()->void:
	beacon=MeshInstance3D.new()
	var g:=TorusMesh.new()
	g.inner_radius=.46
	g.outer_radius=.63
	beacon.mesh=g
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(1,0.7,0.2)
	m.emission_enabled=true
	m.emission=Color(1,0.53,0.08)
	beacon.material_override=m
	add_child(beacon)
	beacon.position=Vector3(realm.path_x(-196),realm.road_y(-196)+1.05,-196)
	var l:=Label3D.new()
	l.text="ECLIPSE BEACON"
	l.position.y=0.9
	l.pixel_size=0.003
	l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	beacon.add_child(l)

func _interact()->void:
	if not interior_kind.is_empty():
		var p=_near_interior_pin()
		match str(p.get("id","")):
			"tavernkeep":
				campaign.tavernkeeper=true
				battle.health=100
				battle.mana=battle.max_mana
				battle.flasks=3
				message="Barkeeper: Rest here, traveler. Three healing flasks. Speak to RIEL."
			"riel":
				campaign.riel=true
				battle.skills_unlocked=true
				message="RIEL: Eclipse Slash, Shadow Dash and Emerald Rune Burst unlocked."
			"alchemy_vendor","cauldron":
				battle.max_mana=minf(150,battle.max_mana+10)
				battle.mana=battle.max_mana
				campaign.smith=true
				message="Alchemist: Mana flask strengthened. +10 maximum mana."
			"upgrade_forge":
				if battle.coins>=15:
					battle.coins-=15
					battle.weapon_level+=1
					battle.armor_level+=1
					message="Blacksmith: Weapon and armor upgraded."
				else:message="Blacksmith: Bring 15 gold to upgrade."
			"bonfire_rest","tavern_hearth":
				battle.health=100
				battle.mana=battle.max_mana
				battle.stamina=100
				battle.flasks=3
				_save_checkpoint()
				message="Rested · Health restored · Checkpoint saved"
			_:
				if p.is_empty() and interiors.exit_trigger(interior_kind,hero.position):_leave_interior()
				else:message=str(p.get("title","Approach a vendor, RIEL, or the doorway."))
		message_timer=4
		sound.cue("bell",hero.position,-13)
		return
	var door=_near_door()
	if not door.is_empty():
		_enter_interior(str(door.kind))
		return
	if hero.position.distance_to(castle_pass)<3.2:
		kingdom.stream(castle_exit)
		_teleport(castle_exit)
		message="Kingdom road opens beyond the castle."
		message_timer=3
		return
	if hero.position.distance_to(castle_exit)<3.2:
		_teleport(castle_pass)
		return
	if hero.position.distance_to(beacon.position)<5.0:
		if campaign.mission_step()>=3 and campaign.rode_storm:
			if campaign.beacon and campaign.warden and campaign.regent:
				mode="ending"
				ui.finish(false)
			else:
				campaign.beacon=true
				message="Eclipse Beacon lit. Mission complete. Explore freely."
				_save_checkpoint()
		else:message="Return after RIEL's quest and the storm ride, or explore freely."
		message_timer=4
		return
	if is_instance_valid(gnome) and hero.position.distance_to(gnome.position)<3.5:
		message="Gnome: The Watcher blinks beyond this bridge. Travel safely."
		message_timer=4
		return
	if realm.alchemist and hero.position.distance_to(realm.alchemist.position)<5.5:
		campaign.smith=true
		battle.health=100
		battle.mana=battle.max_mana
		message="Alchemist: Your iron hand remembers. Enter the cottage to upgrade mana."
		message_timer=4
	elif hero.position.distance_to(sigil_marker.position)<4 and campaign.fiend:
		campaign.sigil=true
		sigil_marker.hide()
		message="The Sigil of Iron is yours."
		message_timer=3
	else:
		message="Approach a town door, NPC, shrine or beacon."
		message_timer=2

func _select_class(n:String)->void:
	if n not in ["swordsman","mage","elf","dwarf"]:return
	current_class=n
	if not is_instance_valid(hero):return
	var paths:Dictionary={"swordsman":"hero_rigged","mage":"mage","elf":"elf","dwarf":"dwarf"}
	var path:="res://assets/actors/"+str(paths[n])+".glb"
	if not ResourceLoader.exists(path):path="res://assets/actors/hero.glb"
	var p:Vector3=hero.position
	var r:float=hero.rotation.y
	if is_instance_valid(view_weapon):view_weapon.queue_free()
	if is_instance_valid(hero.visual):hero.visual.queue_free()
	hero.pivots.clear()
	hero.base.clear()
	hero.configure(path,"hero",100,p)
	hero.rotation.y=r
	_make_view_weapon()
	if ui.has_method("set_class"):ui.set_class(n)
	if mode=="play":
		message="Class: "+n.capitalize()
		message_timer=2

func _save_checkpoint()->void:
	var p:Vector3=interiors.exit_spawn(interior_kind) if not interior_kind.is_empty() else hero.position
	var f:=FileAccess.open("user://eclipse_blade.save",FileAccess.WRITE)
	if not f:return
	f.store_string(JSON.stringify({"x":p.x,"y":p.y,"z":p.z,"class":current_class,"chill":campaign.chill,"keeper":campaign.tavernkeeper,"riel":campaign.riel,"fiend":campaign.fiend,"sigil":campaign.sigil,"scouts":campaign.scouts,"warriors":campaign.warriors,"undead":campaign.undead,"elites":campaign.elites,"rode":campaign.rode_storm,"beacon":campaign.beacon,"warden":campaign.warden,"regent":campaign.regent,"health":battle.health,"mana":battle.mana,"max_mana":battle.max_mana,"coins":battle.coins,"flasks":battle.flasks,"weapon":battle.weapon_level,"armor":battle.armor_level}))

func _load_checkpoint()->void:
	if not FileAccess.file_exists("user://eclipse_blade.save"):
		start_game(false,true)
		return
	var f:=FileAccess.open("user://eclipse_blade.save",FileAccess.READ)
	var d=JSON.parse_string(f.get_as_text())
	if not d is Dictionary:
		start_game(false,true)
		return
	start_game(bool(d.get("chill",false)),false)
	campaign.tavernkeeper=d.get("keeper",false)
	campaign.riel=d.get("riel",false)
	campaign.fiend=d.get("fiend",false)
	campaign.sigil=d.get("sigil",false)
	campaign.scouts=int(d.get("scouts",0))
	campaign.warriors=int(d.get("warriors",0))
	campaign.undead=int(d.get("undead",0))
	campaign.elites=int(d.get("elites",0))
	campaign.rode_storm=d.get("rode",false)
	campaign.beacon=d.get("beacon",false)
	campaign.warden=d.get("warden",false)
	campaign.regent=d.get("regent",false)
	battle.sync_encounters()
	battle.skills_unlocked=campaign.riel
	battle.health=float(d.get("health",100))
	battle.mana=float(d.get("mana",100))
	battle.max_mana=float(d.get("max_mana",100))
	battle.coins=int(d.get("coins",0))
	battle.flasks=int(d.get("flasks",3))
	battle.weapon_level=int(d.get("weapon",0))
	battle.armor_level=int(d.get("armor",0))
	_select_class(str(d.get("class","swordsman")))
	var p:=Vector3(float(d.get("x",0)),float(d.get("y",0.3)),float(d.get("z",5)))
	if realm.legal_position(p):
		kingdom.stream(p)
		_teleport(p)
	message="Checkpoint loaded"
	message_timer=3


func _build_castle_pass()->void:
	castle_pass=Vector3(realm.path_x(-199.0),realm.road_y(-199.0),-199.0)
	castle_exit=Vector3(realm.path_x(-229.0),realm.road_y(-229.0),-229.0)
	for p in [castle_pass,castle_exit]:
		var tag:=Label3D.new()
		tag.text="KINGDOM PASSAGE"
		tag.font_size=42
		tag.pixel_size=0.004
		tag.modulate=Color(1,0.76,0.2)
		tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
		add_child(tag)
		tag.position=p+Vector3.UP*1.8


func _shadow_afterimage(at:Vector3)->void:
	if not hero.visual or first_person:return
	var shadow:Node3D=hero.visual.duplicate()
	add_child(shadow)
	shadow.position=at
	shadow.rotation.y=hero.rotation.y
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color(0.21,0.10,0.48,0.28)
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	for mesh in shadow.find_children("*","MeshInstance3D",true,false):
		mesh.material_override=mat
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for anim in shadow.find_children("*","AnimationPlayer",true,false):
		anim.stop(true)
	get_tree().create_timer(0.35).timeout.connect(shadow.queue_free)


func _build_navigation_marker()->void:
	navigation_marker=Node3D.new()
	add_child(navigation_marker)
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color(1.0,.83,.1,.50)
	mat.emission_enabled=true
	mat.emission=Color(1.0,.65,.1)
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var column:=MeshInstance3D.new()
	var mesh:=CylinderMesh.new()
	mesh.top_radius=0.035
	mesh.bottom_radius=0.08
	mesh.height=5.0
	mesh.radial_segments=8
	column.mesh=mesh
	column.material_override=mat
	navigation_marker.add_child(column)
	column.position.y=2.5
	var ring:=MeshInstance3D.new()
	var torus:=TorusMesh.new()
	torus.inner_radius=0.45
	torus.outer_radius=0.55
	torus.rings=16
	torus.ring_segments=6
	ring.mesh=torus
	ring.material_override=mat
	navigation_marker.add_child(ring)
	ring.position.y=.14
	navigation_marker.hide()
