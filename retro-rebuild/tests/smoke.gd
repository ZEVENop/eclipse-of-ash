extends SceneTree
var failures:=0
func _initialize()->void:
	call_deferred("run")
func check(b:bool,s:String)->void:
	if not b:
		failures+=1
		push_error("SMOKE_FAIL "+s)
	else:
		print("SMOKE_OK "+s)
func frames(n:int)->void:
	for i in range(n):await physics_frame
func run()->void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await frames(3)
	check(game.realm.library.size()>=11,"Blender model library loaded")
	check(game.hero.visual!=null and (game.hero.has_skeleton() or game.hero.pivots.has("Arm_L")),"Hero skeletal rig or legacy iron arm pivots")
	game.start_game(false,true)
	await frames(3)
	check(game.mode=="intro","New Game intro active")
	game.intro.t=14.9
	game.intro.update_intro(0.2)
	check(game.intro.stage==1,"Sacrifice beat")
	game.intro.t=34.9
	game.intro.update_intro(0.2)
	check(game.intro.stage==2,"Iron severance beat")
	game.intro.t=59.9
	game.intro.update_intro(0.2)
	check(game.intro.stage==3,"Awakening beat")
	game.intro.skip()
	await frames(3)
	check(game.mode=="play","Immediate skip transitions into gameplay")
	# All hostile tiers live outside safe zone.
	var safe=true
	var lvls:Dictionary={}
	for e in game.battle.enemies:
		safe=safe and e.position.z<-43.0
		lvls[e.get_meta("level",0)]=true
	check(safe and lvls.size()>=5,"Safe Thornwick and 5 monster tiers")
	game.hero.position=Vector3(game.realm.path_x(-41.95),game.realm.road_y(-41.95),-41.95)
	game.velocity=Vector3(0,0,-1.85)
	var ev:=InputEventKey.new()
	ev.physical_keycode=KEY_W
	ev.keycode=KEY_W
	ev.pressed=true
	Input.parse_input_event(ev)
	await frames(9)
	ev.pressed=false
	Input.parse_input_event(ev)
	check(game.hero.position.z<-42.0,"No invisible mission gate at Thornwick")
	game.hero.position=Vector3(0,game.realm.road_y(4),4)
	game.velocity=Vector3.ZERO
	await frames(8)
	game.action("jump")
	await frames(16)
	print("JUMP height=",game.jump_height," floor=",game.player_body.is_on_floor()," vy=",game.player_body.velocity.y)
	check(game.jump_height>0.45 and not game.grounded,"Jump rises above terrain")
	await frames(65)
	check(game.grounded and absf(game.jump_height)<0.01,"Gravity returns to ground")
	game.action("mount")
	await frames(5)
	check(game.riding and game.horse.visible,"Mount")
	if game.hero.has_skeleton():check(game.hero.rig.current_state=="mounted" or "mounted" in str(game.hero.rig.player.current_animation).to_lower(),"Actual seated skeletal mount pose")
	game.action("mount")
	check(not game.riding,"Dismount")
	game.action("view")
	await frames(2)
	check(game.first_person and game.view_weapon!=null,"First person weapon view")
	game.action("view")
	game.action("sheathe")
	check(game.hero.sword_sheathed,"Sheathe")
	# Test camera collision against physical wall on camera-only collision layer.
	var wall:=StaticBody3D.new()
	wall.collision_layer=2
	wall.collision_mask=0
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(4,4,0.5)
	shape.shape=box
	wall.add_child(shape)
	game.add_child(wall)
	wall.global_position=Vector3(0,2,8)
	await frames(3)
	var clipped:Vector3=game._clip_camera(Vector3(0,2,5),Vector3(0,2,11))
	check(clipped.z<8.0,"Camera sphere cast prevents wall clipping")
	wall.queue_free()
	var e=game.battle.enemies[0]
	game.hero.position=e.position+Vector3(0,0,1.5)
	game.hero.rotation.y=0
	game.battle.cool=0
	game.battle.strike("strike")
	check(e.health<e.max_health,"Sword melee test")
	game.battle.cool=0.0
	game.battle.launch(game.hero.position+Vector3(0,1,-2),Vector3(0,0,1),false,20,"fire")
	check(game.battle.parry() and game.battle.shots[-1].friendly,"Guard returns incoming fireball")
	var c=game.campaign
	c.update(-55)
	check(c.act==1,"Valley freely accessible")
	c.update(-120)
	check(c.act==2,"Storm freely accessible")
	c.update(-174)
	check(c.act==3,"Castle freely accessible")
	c.chill=true
	game.battle.update(0.02)
	var hidden=true
	for enemy in game.battle.enemies:hidden=hidden and not enemy.visible
	check(hidden,"CHILL hides hostile encounters")
	c.chill=false
	c.warden=true
	c.regent=true
	check(c.choose("freedom"),"Ending choice")
	# Enter rooms through implemented interaction callable; floor/collider data from room builder.
	game._enter_interior("tavern")
	await frames(6)
	check(game.interior_kind=="tavern" and game.interiors.legal_position(game.hero.position),"Enterable Tavern with legal floor")
	for pin in game.interiors.interaction_pins("tavern"):
		if pin.id=="tavernkeep":
			game._teleport(pin.position)
			await frames(3)
			game._interact()
			check(c.tavernkeeper and game.battle.flasks==3,"Tavern supplies and dialogue")
	for pin in game.interiors.interaction_pins("tavern"):
		if pin.id=="riel":
			game._teleport(pin.position)
			await frames(3)
			game._interact()
			check(c.riel and game.battle.skills_unlocked,"RIEL unlocks magic")
	game._leave_interior()
	await frames(4)
	check(game.interior_kind.is_empty(),"Exit to village")
	game.battle.mana=100
	check(game.battle.skill(0) and game.battle.mana<100 and game.battle.skill_cd[0]>0,"Eclipse Slash mana and cooldown")
	check(game.battle.skill(1),"Shadow Dash skill")
	check(game.battle.skill(2),"Emerald Rune Burst skill")
	var far_pos:=Vector3(game.kingdom.path_x(-950),game.kingdom.road_y(-950),-950)
	game.kingdom.stream(far_pos)
	game._teleport(far_pos)
	await frames(4)
	check(game.kingdom.active_chunks.size()<=3 and game.kingdom.active_chunks.size()>0,"Actual 500m chunk streaming")
	check(game.realm.legal_position(Vector3(game.realm.path_x(-6000),game.realm.road_y(-6000),-6000)),"Witch Citadel road legal")
	var shop=game.realm.find_child("SolidShopOrProp",true,false)
	check(shop is StaticBody3D and (shop.collision_layer & 1)!=0,"Shop has real player-body collision")
	if shop is StaticBody3D:
		var center:Vector3=shop.global_position
		var side:float=1.0 if center.x>game.realm.path_x(center.z) else -1.0
		var p:=Vector3(center.x-side*2.65,game.realm.height_at(center.x-side*2.65,center.z)+0.07,center.z)
		game._teleport(p)
		await frames(3)
		var before:Vector3=game.player_body.position
		var col=game.player_body.move_and_collide(Vector3(side*4.0,0,0))
		check(col!=null and absf(game.player_body.position.x-before.x)<3.5,"Physical capsule stops at shop instead of passing through")

	check(game.camera_arm is SpringArm3D and game.camera_arm.collision_mask==2,"Actual SpringArm3D camera")
	check(game.player_body is CharacterBody3D,"CharacterBody3D physical player")
	check(game.hero.has_skeleton() and game.horse.has_skeleton(),"Verified skeletal player and horse")
	# No generic hostile knight in Witch Citadel, flying caster only.
	var witch_ok=true
	for foe in game.battle.enemies:
		if foe.position.z<-5900:witch_ok=witch_ok and foe.kind in ["witch","warlock","vespera"]
	check(witch_ok,"Witch Citadel flying witches and warlocks only")


	game.sound.loops.stop()
	await frames(3)
	game.queue_free()
	await process_frame
	if failures==0:print("SMOKE PASS")
	else:print("SMOKE FAILURES: ",failures)
	quit(0 if failures==0 else 1)
