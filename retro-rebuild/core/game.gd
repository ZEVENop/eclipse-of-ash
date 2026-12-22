extends Node3D
const Realm=preload("res://world/realm.gd")
const Soundscape=preload("res://audio/soundscape.gd")
const Campaign=preload("res://story/campaign.gd")
const Actor=preload("res://combat/actor.gd")
const Battle=preload("res://combat/battle.gd")
const HUD=preload("res://ui/hud.gd")
const Intro=preload("res://cutscenes/eclipse_intro.gd")
var realm:Node3D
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
var frames:=0
var demo_stage:=0
var demo_reported:=false
var touch_look_id:=-1
var last_touch:=Vector2.ZERO
func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--demo"):
			demo=true
			if arg.contains("intro"):demo_mode="intro"
			elif arg.contains("valley"):demo_mode="valley"
			elif arg.contains("ascent"):demo_mode="ascent"
			elif arg.contains("forest"):demo_mode="forest"
	realm=Realm.new()
	add_child(realm)
	realm.build()
	_make_physics_floor()
	sound=Soundscape.new()
	add_child(sound)
	campaign=Campaign.new()
	hero=Actor.new()
	add_child(hero)
	hero.configure("res://assets/actors/hero.glb","hero",100,Vector3(0,realm.road_y(6),6))
	_make_player_body()
	horse=Actor.new()
	add_child(horse)
	horse.configure("res://assets/actors/horse.glb","horse",100,hero.position)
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
		var z:float=-56.0 if demo_mode=="valley" else (-83.0 if demo_mode=="forest" else -120.0)
		hero.position=Vector3(realm.path_x(z),realm.road_y(z),z)
		camera.position=hero.position+Vector3(0,3,6)
		camera.look_at(hero.position+Vector3(0,1.2,-2.0))
		campaign.kills=3
		campaign.smith=true
		campaign.act=1 if demo_mode!="ascent" else 2
		if demo_mode=="ascent":
			campaign.fiend=true
			campaign.sigil=true
			action("mount")
			storm_clock=3.8
		if demo_mode=="forest":campaign.fiend=true
	player_body.global_position=Vector3(hero.position.x,realm.height_at(hero.position.x,hero.position.z)+0.1,hero.position.z)
	player_body.velocity=Vector3.ZERO
	camera_arm.global_position=hero.position+Vector3.UP*1.63
	if camera.get_parent()!=camera_arm:camera.reparent(camera_arm,true)
func choose_ending(ch:String) -> void:
	if campaign.choose(ch):ui.finish(false,ch)
func action(n:String) -> void:
	if mode!="play":return
	match n:
		"strike","heavy","bolt","cannon":battle.strike(n)
		"guard":battle.parry()
		"jump":
			if (player_body.is_on_floor() or grounded) and not riding and dodge<=0:
				grounded=false
				jump_velocity=JUMP_SPEED
				player_body.velocity.y=JUMP_SPEED
				jump_height=0.01
		"lock":
			if is_instance_valid(lock_target):lock_target=null
			elif not campaign.chill and hero.position.z<-43.0:lock_target=battle.nearest(25.0)
			if ui.has_method("set_locked"):ui.set_locked(is_instance_valid(lock_target))
		"quality_low","quality_medium","quality_high":
			if realm.has_method("set_quality"):realm.set_quality(n.trim_prefix("quality_"))
			rain.amount=120 if n=="quality_low" else (250 if n=="quality_medium" else 400)
		"music":
			if sound.has_method("toggle_music"):sound.toggle_music()
			else:sound.toggle()
		"skill1","skill2","skill3":
			message="Magic unlocks when you meet RIEL."
			message_timer=1.5
		"roll":
			if battle.stamina>=20 and not riding:
				battle.stamina-=20
				battle.invulnerability=0.45
				dodge=0.35
				sound.cue("sword",hero.position,-5)
		"mount":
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
		"talk":
			if realm.alchemist and hero.position.distance_to(realm.alchemist.position)<5.5:
				campaign.smith=true
				battle.health=100
				battle.stamina=100
				message="Alchemist: Your iron hand remembers. Follow the bridge to the Watching Stone."
				message_timer=5
				sound.cue("bell",hero.position,-12)
			elif hero.position.distance_to(sigil_marker.position)<4 and campaign.fiend:
				campaign.sigil=true
				sigil_marker.hide()
				message="The Sigil of Iron is yours."
				message_timer=4
				sound.cue("coin",hero.position)
			else:
				message="Approach the alchemist or the Sigil."
				message_timer=2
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
		hero.rotation.y=lerp_angle(hero.rotation.y,desired,1.0-exp(-dt*14))
	# CharacterBody3D capsule + real triangulated floor, gravity and is_on_floor().
	# Existing traversal bounds keep the character on the original cliff/bridge road.
	if Vector2(hero.position.x-player_body.position.x,hero.position.z-player_body.position.z).length()>0.10:
		player_body.position=Vector3(hero.position.x,realm.height_at(hero.position.x,hero.position.z)+0.10,hero.position.z)
		player_body.velocity.y=0.0
		grounded=true
	var horizontal:=velocity if battle.hitstop<=0 else Vector3.ZERO
	var proposed:=player_body.position+horizontal*dt
	if not realm.legal_position(proposed):
		if not realm.legal_position(Vector3(proposed.x,proposed.y,player_body.position.z)):horizontal.x=0.0
		if not realm.legal_position(Vector3(player_body.position.x,proposed.y,proposed.z)):horizontal.z=0.0
		if not realm.legal_position(player_body.position+horizontal*dt):horizontal=Vector3.ZERO
	player_body.velocity.x=horizontal.x
	player_body.velocity.z=horizontal.z
	if not player_body.is_on_floor() or player_body.velocity.y>0:player_body.velocity.y-=GRAVITY*dt
	else:player_body.velocity.y=-0.2
	player_body.move_and_slide()
	grounded=player_body.is_on_floor()
	var ground:float=realm.height_at(player_body.position.x,player_body.position.z)
	# If a future terrain cell is broken, recover instead of falling forever.
	if player_body.position.y<ground-2.5:
		player_body.position.y=ground+0.1
		player_body.velocity.y=0
		grounded=true
	jump_height=maxf(0.0,player_body.position.y-ground)
	if grounded:jump_height=0.0
	jump_velocity=player_body.velocity.y
	hero.position=player_body.position+Vector3.UP*(1.35 if riding else 0.03)
	hero.anim(dt,moving,1.0 if sprint or riding else 0.76,riding)
	if not grounded and hero.visual:
		var lr=hero.pivots.get("Leg_R")
		var ll=hero.pivots.get("Leg_L")
		if lr is Node3D:lr.rotation.x=-0.42
		if ll is Node3D:ll.rotation.x=0.32

	hero.rotation.z=0.38*sin(dodge*9) if dodge>0 else 0.0
	if hero.visual:hero.visual.rotation.x=(0.35-dodge)/0.35*TAU if dodge>0 else 0.0
	horse.position=Vector3(hero.position.x,player_body.position.y+0.03,hero.position.z)
	horse.rotation.y=hero.rotation.y
	horse.anim(dt,moving,1.5)
	if moving:
		walk_clock+=dt
		if grounded and walk_clock>(0.24 if riding else (0.38 if sprint else 0.67)):
			walk_clock=0
			sound.cue("hoof",horse.position if riding else hero.position,-7 if riding else -18)
	battle.update(dt)
	campaign.update(hero.position.z)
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
		if not campaign.smith and realm.alchemist:goal_pos=realm.alchemist.position
		ui.set_navigation(hero.position,goal_pos,realm,smooth_yaw)
	message_timer=maxf(0,message_timer-dt)
	var hint:=""
	if realm.alchemist and hero.position.distance_to(realm.alchemist.position)<5.5:hint="TALK · Thornwick alchemist"
	elif hero.position.z>-43.0:hint="SAFE ZONE · Thornwick Hamlet"
	elif storm:hint="STORM ASCENT · Follow the winding road"
	elif hero.position.z<-48 and hero.position.z>-76:hint="GUARD / PARRY to return incoming fireballs"
	if battle.feedback_time>0:hint=battle.feedback
	if message_timer>0:hint=message
	ui.refresh(campaign,battle,hint)
	if battle.health<=0:
		mode="ending"
		ui.finish(true)
	elif campaign.regent and campaign.warden:
		mode="ending"
		ui.finish(false)

func _exit_tree() -> void:
	if is_instance_valid(battle):
		battle.campaign=null
	campaign=null

func _make_view_weapon() -> void:
	if not hero.visual:return
	var sword=hero.visual.find_child("Sword",true,false)
	if sword is Node3D:
		view_weapon=sword.duplicate()
		camera.add_child(view_weapon)
		view_weapon.position=Vector3(0.53,-0.68,-1.05)
		view_weapon.rotation_degrees=Vector3(-15,-22,-32)
		view_weapon.scale=Vector3.ONE*0.72
		view_weapon.hide()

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
	if realm.legal_position(pos):
		pos.y=maxf(pos.y,realm.height_at(pos.x,pos.z)+0.23)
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
		view_weapon.visible=first_person and not hero.sword_sheathed
		view_weapon.rotation.z=-0.55+sin(hero.attack*PI)*1.4
		view_weapon.position.y=-0.68+sin(elapsed*4.0)*minf(velocity.length()*0.005,0.04)
	if first_person:
		camera_arm.global_position=pivot
		camera_arm.look_at(pivot+dir)
		camera_arm.spring_length=0.0
		camera.position=Vector3.ZERO
		camera.rotation=Vector3.ZERO
		return
	var distance:=4.6 if riding else 3.15
	var arm_pivot:=pivot+right*0.48+Vector3.UP*0.12
	arm_pivot+=right*sin(elapsed*38)*battle.shake*0.07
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
