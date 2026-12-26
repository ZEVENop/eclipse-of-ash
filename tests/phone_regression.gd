extends SceneTree
## Automated actual CharacterBody driving tests; no direct manipulation of the rider's
## transform between route start/end. Validate geometry and gameplay separately.
var failures:=0
func _initialize()->void:call_deferred("run")
func verify(value:bool,description:String)->void:
	print(("TICKET_PASS " if value else "TICKET_FAIL ")+description)
	if not value:failures+=1
func frames(n:int)->void:
	for i in range(n):await physics_frame
func key(code:int,down:bool)->void:
	var e:=InputEventKey.new()
	e.keycode=code;e.physical_keycode=code;e.pressed=down
	Input.parse_input_event(e)

func run()->void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await frames(4)
	game.start_game(true,false)
	await frames(5)
	verify(game.camera_arm.margin>=0.35,"2. SpringArm wall margin >= 0.35m")
	var near_house:Vector3=Vector3(game.realm.path_x(-4)+2.0,0,-4)
	near_house.y=game.realm.height_at(near_house.x,near_house.z)
	game._teleport(near_house)
	await frames(5)
	var launch_safe:=true
	for i in range(5):
		game.action("mount")
		await frames(5)
		launch_safe=launch_safe and game.riding and absf(game.player_body.position.y-game._floor_y(game.player_body.position))<0.21
		game.action("view")
		await frames(5)
		launch_safe=launch_safe and game.first_person and game.riding and not game.horse.visible and absf(game.player_body.position.y-game._floor_y(game.player_body.position))<0.21
		game.action("mount")
		await frames(4)
		launch_safe=launch_safe and not game.riding and absf(game.player_body.position.y-game._floor_y(game.player_body.position))<0.21
		game.action("view")
		await frames(2)
	verify(launch_safe,"3. Five mount/dismount and FPP/TPP cycles near houses stay grounded")
	var talk=game.ui.action_buttons["talk"]
	verify(not talk.visible,"7. TALK hidden away from interaction")
	var bottom:=0
	for name in ["strike","roll","jump","guard","power_menu","skill1","skill2","skill3","talk"]:
		if game.ui.action_buttons.has(name) and game.ui.action_buttons[name].visible:bottom+=1
	verify(bottom==5,"7. Five permanent combat controls including POWER")
	verify(game.ui.action_buttons["mount"].visible,"7. Dedicated Horse visible outdoors")
	game.ui.set_power_menu(true)
	verify(game.ui.action_buttons["skill1"].visible and game.ui.action_buttons["skill2"].visible and game.ui.action_buttons["skill3"].visible,"7. POWER exposes the three original skills")
	game.ui.set_power_menu(false)
	game._enter_interior("tavern")
	await frames(6)
	game.ui.set_arm_menu(true)
	verify(not game.ui.action_buttons["mount"].visible,"7. Mount hidden in Tavern even in GEAR menu")
	game.ui.set_arm_menu(false)
	game._leave_interior()
	await frames(5)
	var sigil:Vector3=Vector3(game.realm.path_x(-101),game.realm.road_y(-101),-101)
	game._teleport(sigil)
	await frames(5)
	verify(not game.sigil_marker.visible and not game.sigil_marker.mesh is TorusMesh,"5. No cyan torus in Deep Forest; CHILL hides sigil")
	var torus:=false
	for child in game.navigation_marker.find_children("*","MeshInstance3D",true,false):
		if child.mesh is TorusMesh:torus=true
	verify(not torus,"5. GPS marker is vertical beam only")
	# Force boss states for leak test; never permit CHILL to show a health bar.
	game.battle.spawn("fiend",game.realm.path_x(-68),-68,120,.42)
	game.battle.spawn("regent",game.realm.path_x(-197),-197,260,1.4)
	for z in [-68.0,-197.0]:
		game._teleport(Vector3(game.realm.path_x(z),game.realm.road_y(z),z))
		await frames(4)
		verify(not game.ui.boss.visible and not game.ui.boss_health.visible and game.battle.nearest(30)==null,"6. CHILL hides boss HUD and nearest/aggro at z="+str(z))
	# Test the entire route with real keyboard steering. We don't move the game
	# body directly once mounted. The cave remains wide; latest owner requests a perilous narrow upper shelf.
	var walkway_ok:=true
	for z in range(-112,-151,-1):
		walkway_ok=walkway_ok and game.realm.pavement_half(float(z))*2.0>=8.0
	verify(walkway_ok,"1/2. Lower cave and road retain at least 8m stone pavement")
	var narrow_ok:=true
	for z in range(-160,-186,-1):
		var width:float=game.realm.pavement_half(float(z))*2.0
		narrow_ok=narrow_ok and width>=3.5 and width<=4.0
	verify(narrow_ok,"1/2. Upper exposed ascent intentionally narrows to 3.5–4m stone pavement")
	for side in [0.0,-3.40,3.40]:
		await ride_route(game,side)
	# Complete the exact quest interaction after riding. The neighboring passage
	# may not intercept the beacon and teleport the rider elsewhere.
	game.campaign.chill=false
	game.campaign.tavernkeeper=true
	game.campaign.riel=true
	game.campaign.scouts=3
	game.campaign.warriors=2
	game.campaign.undead=2
	game.campaign.elites=2
	game.campaign.fiend=true
	game.campaign.sigil=true
	game.campaign.rode_storm=true
	game.campaign.beacon=false
	await frames(4)
	var before:Vector3=game.hero.position
	game._interact()
	verify(game.campaign.beacon and game.hero.position.distance_to(before)<1.0,"1. Light actual Eclipse Beacon without moving player")
	game.campaign.chill=true
	# Fall recovery returns to checkpoint; run it after beacon interaction.
	await deliberate_cliff_fall(game,false)
	await deliberate_cliff_fall(game,true)
	# Orbit the camera directly toward both edge walls, not only along the route.
	var safe_orbits:=true
	for side in [-3.25,3.25]:
		var z:float=-136.0
		game._teleport(Vector3(game.realm.path_x(z)+side,game.realm.road_y(z),z))
		await frames(3)
		for yaw in [0.0,PI*.5,PI,PI*1.5]:
			game.camera_yaw=yaw
			game.smooth_yaw=yaw
			await frames(3)
			var ray:=PhysicsRayQueryParameters3D.create(game.camera_arm.global_position,game.camera.global_position,2)
			var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(ray)
			if not hit.is_empty() and game.camera_arm.global_position.distance_to(hit.position)+.05<game.camera_arm.global_position.distance_to(game.camera.global_position):safe_orbits=false
	verify(safe_orbits,"2. Eight cave-edge camera orbits remain clear of rock boundaries")
	# Plaza walkable across width and physical collision, not only aesthetic.
	var plaza_open:=true
	for xoff in [-6.0,-4.0,0.0,4.0,6.0]:
		var v:=Vector3(game.realm.path_x(-17)+xoff,game.realm.road_y(-17),-17)
		plaza_open=plaza_open and game.realm.legal_position(v)
	verify(plaza_open,"4. Central square spans at least 12m of walkable ground")
	var shop=game.realm.find_child("SolidShopOrProp",true,false)
	verify(shop is StaticBody3D and (shop.collision_layer & 1)!=0,"4. Outdoor Alchemist has layer-1 colliders")
	if shop is StaticBody3D:
		var shop_pos:Vector3=shop.global_position
		var direction_sign:float=1.0 if shop_pos.x>game.realm.path_x(shop_pos.z) else -1.0
		game._teleport(Vector3(shop_pos.x-direction_sign*4.5,game.realm.road_y(shop_pos.z),shop_pos.z))
		await frames(4)
		var col=game.player_body.move_and_collide(Vector3(direction_sign*6.0,0,0),true)
		verify(col!=null,"4. Actual capsule cannot pass through potion shelf/counter")
	game._enter_interior("tavern")
	await frames(4)
	var tavern:Vector3=game.interiors.ROOM_DEFS["tavern"].center
	for t in [[Vector3(1,0.3,-2.65),Vector3(4,0,0),"table"],[Vector3(-3,0.3,-4.1),Vector3(0,0,-3),"bar"],[Vector3(0,.3,1),Vector3(10,0,0),"side wall"]]:
		game._teleport(tavern+t[0])
		await frames(3)
		var col=game.player_body.move_and_collide(t[1],true)
		verify(col!=null and (col.get_collider().collision_layer & 1)!=0,"4. Tavern "+str(t[2])+" stops capsule")
	game.sound.loops.stop()
	game.queue_free()
	await process_frame
	print("TICKET RESULT "+("PASS" if failures==0 else "NEEDS FIX "+str(failures)))
	quit(0 if failures==0 else 1)

func ride_route(game:Node3D,side:float)->void:
	var start_z:float=-112.0
	var x:float=game.realm.path_x(start_z)+side
	game._teleport(Vector3(x,game.realm.road_y(start_z),start_z))
	if game.riding:game.action("mount")
	await frames(4)
	game.action("mount")
	await frames(3)
	var previous_z:float=game.player_body.position.z
	var stalled:=0
	var max_vertical_error:=0.0
	var camera_clips:=0
	var lost:=false
	key(KEY_W,true)
	for i in range(1000):
		var pos:Vector3=game.player_body.position
		var z:float=pos.z
		if z<=-195.6:break
		var target_z:float=z-1.10
		var adjusted:float=side*lerpf(1.0,.24,game.realm.narrow_ascent_factor(target_z))
		var target:=Vector3(game.realm.path_x(target_z)+adjusted,0,target_z)
		var forward:=Vector3(target.x-pos.x,0,target.z-pos.z).normalized()
		game.camera_yaw=atan2(-forward.x,-forward.z)
		game.smooth_yaw=game.camera_yaw
		await physics_frame
		pos=game.player_body.position
		max_vertical_error=maxf(max_vertical_error,absf(pos.y-game._floor_y(pos)))
		if i%15==0:
			var from:Vector3=game.camera_arm.global_position
			var to:Vector3=game.camera.global_position
			if from.distance_to(to)>.12:
				var q:=PhysicsRayQueryParameters3D.create(from,to,2)
				var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(q)
				if not hit.is_empty() and from.distance_to(hit.position)+.05<from.distance_to(to):camera_clips+=1
		if absf(pos.z-previous_z)<.006:stalled+=1
		else:stalled=0
		previous_z=pos.z
		if stalled>120 or not game.riding or max_vertical_error>.5:
			lost=true
			break
	key(KEY_W,false)
	await frames(3)
	var end_z:float=game.player_body.position.z
	print("RIDE edge=",side," end_z=",end_z," vertical_error=",max_vertical_error," stall=",stalled," camera_clips=",camera_clips)
	verify(not lost and end_z<=-195.5 and max_vertical_error<.5,"1/2. Continuous ride from cave through ascent to beacon on offset "+str(side))
	verify(camera_clips==0,"2. No camera ray penetrates boundary on offset "+str(side))
	if game.riding:game.action("mount")
	await frames(3)


func deliberate_cliff_fall(game:Node3D,creator:bool)->void:
	# Real keyboard input, no position jump after starting from the safe shelf.
	var old_creator:bool=game.creator_build
	game.creator_build=creator
	var z:float=-171.0
	var start:=Vector3(game.realm.path_x(z),game.realm.road_y(z),z)
	game._teleport(start)
	await frames(4)
	if game.riding:game.action("mount")
	await frames(2)
	game.action("mount")
	await frames(3)
	var crossed:bool=false
	var recovered:bool=false
	var died:bool=false
	game.camera_yaw=PI/2.0;game.smooth_yaw=game.camera_yaw
	key(KEY_W,true)
	for i in range(240):
		await physics_frame
		var p:Vector3=game.player_body.position
		if p.distance_to(start)<65.0 and p.x<start.x-game.realm.ascent_shelf_half(z)-.35:crossed=true
		if creator and str(game.message).begins_with("CREATOR · Recovered"):
			recovered=true;break
		if not creator and game.fall_death_timer>0.0:
			died=true;break
	key(KEY_W,false)
	await frames(3)
	verify(crossed and (recovered if creator else died),"2. Actual lateral mounted input leaves unguarded narrow cliff; "+("Creator recovered" if creator else "normal lethal fall"))
	if not creator:await frames(90)
	game.creator_build=old_creator
	if game.riding:game.action("mount")
	await frames(4)
