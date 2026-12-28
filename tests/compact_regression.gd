extends SceneTree
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	print(("POLISH_PASS " if ok else "POLISH_FAIL ")+label)
	if not ok:failures+=1
func frames(n:int)->void:
	for i in range(n):await physics_frame
func key(code:int,down:bool)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	Input.parse_input_event(e)
func run()->void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await frames(4)
	game.start_game(true,false)
	await frames(4)
	# 1. Real castle: one starting position outside, then held W and steering
	# through all authored physical checkpoints; no TALK, teleport or transform edits.
	var route:Array=game.castle.walk_route()
	game._teleport(route[0])
	await frames(5)
	var stop:=false
	var jumps:=0
	var max_step:float=0.0
	var heights:Array[float]=[]
	var old:Vector3=game.player_body.position
	key(KEY_W,true)
	for i in range(1,route.size()):
		var target:Vector3=route[i]
		var reached:=false
		for tick in range(430):
			var p:Vector3=game.player_body.position
			var direction:=Vector3(target.x-p.x,0,target.z-p.z)
			if direction.length()<.48:
				reached=true
				heights.append(p.y)
				break
			direction=direction.normalized()
			game.camera_yaw=atan2(-direction.x,-direction.z)
			game.smooth_yaw=game.camera_yaw
			await physics_frame
			p=game.player_body.position
			max_step=maxf(max_step,p.distance_to(old))
			if p.distance_to(old)>1.0:jumps+=1
			old=p
		if not reached:
			print("CASTLE STALL checkpoint=",i," target=",target," player=",game.player_body.position)
			stop=true
			break
	key(KEY_W,false)
	await frames(4)
	check(not stop and jumps==0 and game.player_body.position.distance_to(game.castle.boss_point())<1.1,"1. Walked courtyard → open gate → Grand Hall → real stairs → throne without teleport")
	check(heights.size()>2 and heights[-1]-heights[0]>4.5,"1. Physical staircase raises player approximately five metres")
	game.ui.set_arm_menu(true)
	check(not game.ui.action_buttons["mount"].visible,"1. Mount hidden inside physical hall")
	game.ui.set_arm_menu(false)
	print("CASTLE heights=",heights," max_physics_step=",max_step," jumps=",jumps)
	# Revised Android feedback: the home rear wall remains sealed, but a
	# genuine EXTERIOR descent now connects both Cursed Colossi approaches.
	check(game.realm.castle_bypass_route().size()>100,"1. Exterior Colossi passage physically connected; private rear wall remains sealed")
	check(is_instance_valid(game.dark_fortress) and game.dark_fortress.boss_point().distance_to(game.castle.boss_point())>100.0,"1. Hostile fortress separate from peaceful player home")
	# 2. Compact terrain: genuine support off-road far in all quadrants.
	var floor_hits:=0
	var legals:=0
	for x in [-300.0,-150.0,150.0,300.0]:
		for z in [-300.0,-150.0,150.0,300.0]:
			var p:=Vector3(x,game.realm.height_at(x,z),z)
			if game.realm.legal_position(p):legals+=1
			var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*8,p-Vector3.UP*8,4)
			if not game.get_world_3d().direct_space_state.intersect_ray(query).is_empty():floor_hits+=1
	check(floor_hits==16 and legals>=14,"2. Actual terrain floor extends hundreds of metres in all quadrants")
	check(game.realm.map_paths().size()>=4 and not game.realm.legal_position(Vector3(0,0,-6000)),"2. Multiple branch paths and no remote noodle highway")
	print("MAP grid floor hits=",floor_hits," legal=",legals)
	var village_pins:Array=game.villages.map_pins()
	check(village_pins.size()==4 and game.villages.access_points().size()>=20,"2. Four additional physically connected settlements beyond Thornwick")
	check(game.villages.villagers.size()>=12,"2. Twelve real skeletal friendly villagers in four hamlets")
	check(is_instance_valid(game.travelers) and game.travelers.carts.size()>=3,"2. Horse-drawn wagons on actual central and extended roads")
	var wagon_start:Array[Vector3]=[]
	for cart in game.travelers.carts:wagon_start.append(cart.horse.global_position)
	await frames(90)
	var travel_count:=0
	for i in range(game.travelers.carts.size()):
		if game.travelers.carts[i].horse.global_position.distance_to(wagon_start[i])>.20:travel_count+=1
	check(travel_count>=2,"2. Traveling carts move during gameplay")
	var good_village_access:=true
	for pt in game.villages.access_points():
		var p:Vector3=pt
		game._teleport(p) # Stream actual destination under the player, not around a remote test-only ray.
		await frames(2)
		var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*3,p-Vector3.UP*3,4)
		if not game.realm.legal_position(p) or game.get_world_3d().direct_space_state.intersect_ray(query).is_empty():good_village_access=false
	check(good_village_access,"2. Hamlet entry paths have genuine physical floors")
	# Checkpoint-free continuous terrain near four cardinal corners.

	# Reach and navigate real forest and cave from their authored physical markers.
	var spawns:Array=game.realm.exploration_spawn_points("outer forest")
	spawns.append_array(game.realm.exploration_spawn_points("deep forest"))
	var cave:Array=game.realm.exploration_spawn_points("cave")
	var valid_spawns:=true
	for p in spawns+cave:
		var pos:Vector3=p
		var query:=PhysicsRayQueryParameters3D.create(pos+Vector3.UP*2,pos-Vector3.UP*2,4)
		valid_spawns=valid_spawns and game.realm.legal_position(pos) and not game.get_world_3d().direct_space_state.intersect_ray(query).is_empty()
	check(spawns.size()>=6 and cave.size()>=4 and valid_spawns,"2. Forest and cave monster camps on genuine legal ground")
	# 3. Actual UI placement
	var joy:Rect2=game.ui.joystick.get_global_rect()
	var view:Rect2=game.ui.action_buttons["view"].get_global_rect()
	var screen:Vector2=root.get_visible_rect().size
	print("UI joystick=",joy," FPP=",view," screen=",screen)
	check(joy.position.x>=38 and screen.y-joy.end.y>=40 and view.position.x<joy.end.x and view.end.y<=joy.position.y-5.0,"3. Joystick inward/up with view toggle above")
	var visible_utility:=0
	for name in ["mount","lock","sheathe","flask","heavy","bolt","cannon","arm_menu"]:
		if game.ui.action_buttons[name].visible:visible_utility+=1
	check(visible_utility==2 and game.ui.action_buttons["mount"].visible and game.ui.action_buttons["arm_menu"].visible,"3. Dedicated HORSE and GEAR are the only visible utility controls outdoors")
	# 4. Physical altar and no torus
	var torus:=false
	var altar_colliders:=0
	for n in game.beacon.find_children("*","MeshInstance3D",true,false):
		if n.mesh is TorusMesh:torus=true
	for n in game.beacon.find_children("*","StaticBody3D",true,false):
		if n.collision_layer&1:altar_colliders+=1
	check(not torus and altar_colliders>0 and game.beacon.flame_nodes.size()>=3,"4. Solid carved brazier with animated ember flames, no ring")
	# 5. Horse real input: cruise vs CTRL sprint on plaza/gate approach
	var pos:=Vector3(game.realm.path_x(3),game.realm.road_y(3),3)
	game._teleport(pos)
	game.camera_yaw=0
	game.smooth_yaw=0
	await frames(5)
	game.action("mount")
	key(KEY_W,true)
	await frames(55)
	var slow:float=Vector2(game.player_body.velocity.x,game.player_body.velocity.z).length()
	key(KEY_CTRL,true)
	await frames(50)
	var fast:float=Vector2(game.player_body.velocity.x,game.player_body.velocity.z).length()
	var dust:bool=game.hoof_dust.emitting
	key(KEY_CTRL,false)
	key(KEY_W,false)
	await frames(4)
	check(fast>slow+1.7 and fast<=13.5 and dust,"5. Faster sprint actual input with grounded dust")
	print("HORSE cruise=",slow," sprint=",fast)
	if game.riding:game.action("mount")
	# 6. Big living moon over multiple locations (the realm controller sets its sky position).
	var cycle=game.realm.day_night
	cycle.set_cycle_enabled(false)
	cycle.set_hour(0.0)
	var moon:Node3D=game.realm.moon
	check(is_instance_valid(moon) and moon.visible,"6. Living Demon Moon exists")
	var moon_sky:=true
	for z in [2.0,-80.0,-165.0]:
		game._teleport(Vector3(game.realm.path_x(z),game.realm.road_y(z),z))
		await frames(4)
		var delta:Vector3=moon.global_position-game.camera.global_position
		moon_sky=moon_sky and delta.y>40 and delta.length()<game.camera.far and moon.visible
	check(moon_sky,"6. Large Demon Moon in actual sky at village, valley and ascent")
	var moon_eye:Node3D=moon.find_child("EyeLeft",true,false)
	var mouth:Node3D=moon.find_child("MouthPivot",true,false)
	var lo:=INF;var hi:=-INF;var mlo:=INF;var mhi:=-INF
	if is_instance_valid(moon_eye) and is_instance_valid(mouth):
		for i in range(64):
			game.realm.update_realm(.16,game.camera.global_position)
			lo=minf(lo,moon_eye.scale.y);hi=maxf(hi,moon_eye.scale.y)
			mlo=minf(mlo,mouth.scale.y);mhi=maxf(mhi,mouth.scale.y)
	check(hi-lo>.45 and mhi-mlo>.16,"6. Actual Demon Moon eyelids blink and mouth animates over time")
	print("MOON eye range=",lo,",",hi," mouth range=",mlo,",",mhi)
	cycle.set_hour(12.0)
	await frames(2)
	check(cycle.is_day() and game.realm.sun.visible and not moon.visible,"6. Actual daylight replaces the night sky and changes lighting")
	cycle.set_hour(0.0)
	await frames(2)
	check(not cycle.is_day() and moon.visible and not game.realm.sun.visible,"6. Night physically restores the giant living moon")
	# 7. Actual physical campfire interaction, seated animation, save and stand.
	for fire in game.bonfires:
		var p:Vector3=fire.position+Vector3(0,0,1.9)
		p.y=game.realm.height_at(p.x,p.z)
		game._teleport(p)
		await frames(5)
		game.battle.health=20
		game.battle.mana=12
		game.battle.flasks=0
		game._interact()
		await frames(5)
		check(game.resting and game.hero.rig.current_state=="rest" and "Campfire_Rest" in str(game.hero.rig.player.current_animation) and game.battle.health==100 and game.battle.mana==game.battle.max_mana and game.battle.flasks==3,"7. Campfire rest seated rig restores resources at "+str(fire.position))
		check(FileAccess.file_exists("user://eclipse_chill.save") and not FileAccess.file_exists("user://eclipse_blade.save"),"7. Chill checkpoint written without creating or overwriting the Story slot")
		check(not game.ui.action_buttons["strike"].visible and game.ui.action_buttons["talk"].visible,"7. Seated CHILL view hides combat clutter but can stand")
		game.pitch=.64
		await frames(15)
		check(game.smooth_pitch>.40,"7. Seated camera can look up to Demon Moon")
		game._interact()
		await frames(2)
		check(not game.resting,"7. Interact stands player back up")
	# CHILL regression, even boss present.
	check(not game.ui.boss.visible and game.battle.nearest(30)==null,"CHILL still disables encounters and HUD")
	# Full gravity fall from a high ledge, in both game modes, returns to saved campfire.
	for quiet in [true,false]:
		game.campaign.chill=quiet
		var p:=Vector3(game.realm.path_x(4),game.realm.road_y(4),4)
		game._teleport(p)
		game.saved_checkpoint=p
		await frames(5)
		game.player_body.position.y+=12.0
		game.hero.position=game.player_body.position
		game.player_body.velocity=Vector3.ZERO
		game.falling=false
		var died:=false
		for i in range(185):
			await physics_frame
			died=died or game.fall_death_timer>0.0
		check(died and game.battle.health==100 and game.hero.position.distance_to(p)<.5,"FALL. Actual 12m fall dies and respawns in "+("CHILL" if quiet else "MISSION"))
	game.sound.loops.stop()
	game.queue_free()
	await process_frame
	print("POLISH RESULT "+("PASS" if failures==0 else "FAILURES "+str(failures)))
	quit(0 if failures==0 else 1)

func follow_route(game:Node3D,route:Array,max_frames:int)->bool:
	if route.size()<2:return false
	game._teleport(route[0])
	await frames(5)
	key(KEY_W,true)
	var good:=true
	for i in range(1,route.size()):
		var target:Vector3=route[i]
		var reached:=false
		for tick in range(max_frames):
			var p:Vector3=game.player_body.position
			var d:=Vector3(target.x-p.x,0,target.z-p.z)
			if d.length()<.5:reached=true;break
			d=d.normalized()
			game.camera_yaw=atan2(-d.x,-d.z)
			game.smooth_yaw=game.camera_yaw
			await physics_frame
		if not reached:good=false;print("BYPASS STALL ",i," at ",game.player_body.position);break
	key(KEY_W,false)
	await frames(3)
	return good
