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
	check(is_instance_valid(game.intro.artwork) and game.intro.artwork.texture!=null and game.intro.total==18.0,"Native illustrated 18-second lore cards")
	check(root.disable_3d,"Intro suspends 3D rendering")
	game.intro._draw_at(2.0)
	check(game.intro.title_label.text=="THORNWICK","Kingdom first lore card")
	game.intro._draw_at(8.0)
	check(game.intro.title_label.text=="THE BETRAYAL","Dragon assault lore card")
	game.intro._draw_at(14.0)
	check(game.intro.title_label.text.contains("IRONBOUND"),"Hero awakening lore card")
	game.intro.skip()
	await frames(3)
	check(game.mode=="play","Immediate skip transitions into gameplay")
	# All hostile tiers live outside safe zone.
	var safe=true
	var lvls:Dictionary={}
	for e in game.battle.enemies:
		safe=safe and not game.battle._safe(e.position)
		lvls[e.get_meta("level",0)]=true
	check(safe and lvls.size()>=4,"Safe Thornwick and four roaming enemy tiers")
	var early_boss:=false
	for e in game.battle.enemies:
		if e.kind in ["fiend","warden","regent"]:early_boss=true
	check(not early_boss,"Mission bosses absent during early forest objectives")
	# Castle is accessible before its encounter triggers.
	game._teleport(Vector3(game.realm.path_x(-183),game.realm.road_y(-183),-183))
	await frames(3)
	check(game.battle.nearest(10)==null,"No premature Hollow Sage at castle")
	game._teleport(Vector3(game.realm.path_x(5),game.realm.road_y(5),5))
	await frames(3)
	check(not game.ui.action_buttons["talk"].visible and game.ui.action_buttons["mount"].visible and game.ui.action_buttons["arm_menu"].visible,"Context TALK hidden, dedicated Horse accessible outdoors")
	game.ui.set_arm_menu(true)
	check(game.ui.action_buttons["mount"].visible and not game.ui.action_buttons["skill1"].visible,"Horse stays visible while GEAR is open, powers hidden")
	game.ui.set_arm_menu(false)
	check(game.ui.action_buttons["power_menu"].visible and not game.ui.action_buttons["skill1"].visible and not game.ui.action_buttons["skill2"].visible and not game.ui.action_buttons["skill3"].visible,"Compact POWER selector hides individual powers when closed")
	game.ui.set_power_menu(true)
	check(game.ui.action_buttons["skill1"].visible and game.ui.action_buttons["skill2"].visible and game.ui.action_buttons["skill3"].visible,"All three abilities accessible through POWER")
	game.ui.set_power_menu(false)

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
	c.vespera=true
	c.marrow=true
	c.kaelen=true
	c.regent=true
	check(c.choose("freedom"),"Ending choice after Five Lords")
	c.ending=""
	# Enter rooms through implemented interaction callable; floor/collider data from room builder.
	game._enter_interior("tavern")
	await frames(6)
	check(game.interior_kind=="tavern" and game.interiors.legal_position(game.hero.position),"Enterable Tavern with legal floor")
	game.ui.set_arm_menu(true)
	check(not game.ui.action_buttons["mount"].visible,"Mount hidden indoors even in GEAR menu")
	game.ui.set_arm_menu(false)
	var tavern_center:Vector3=game.interiors.ROOM_DEFS["tavern"].center
	# Actual physics capsule traces into table, counter and side wall.
	for probe in [
		[Vector3(1.0,0.30,-2.65),Vector3(4.0,0,0),"table"],
		[Vector3(-3.0,0.30,-4.1),Vector3(0,0,-3),"bar counter"],
		[Vector3(0,0.30,1.0),Vector3(10.0,0,0),"walls/furniture"]]:
		game._teleport(tavern_center+probe[0])
		await frames(3)
		var hit=game.player_body.move_and_collide(probe[1],true)
		check(hit!=null and (hit.get_collider().collision_layer & 1)!=0,"Tavern physical collision: "+probe[2])

	for pin in game.interiors.interaction_pins("tavern"):
		if pin.id=="tavernkeep":
			game._teleport(pin.position)
			await frames(3)
			game._interact()
			game.npc_dialogue.choices["quest"].pressed.emit()
			game.npc_dialogue.choices["leave"].pressed.emit()
			check(c.tavernkeeper and game.battle.flasks==3,"Tavern supplies and dialogue")
	for pin in game.interiors.interaction_pins("tavern"):
		if pin.id=="riel":
			game._teleport(pin.position)
			await frames(3)
			game._interact()
			game.npc_dialogue.choices["quest"].pressed.emit()
			game.npc_dialogue.choices["leave"].pressed.emit()
			check(c.riel and game.battle.skills_unlocked,"RIEL unlocks magic")
			check(game.ui.action_buttons["talk"].visible,"Talk visible near RIEL")
	game._leave_interior()
	await frames(4)
	check(game.interior_kind.is_empty(),"Exit to village")
	c.scouts=3
	c.warriors=2
	c.fiend=false
	c.warden=false
	c.regent=false
	c.vespera=false
	c.marrow=false
	c.kaelen=false
	game.battle.sync_encounters()
	var found_heliac:=false
	for foe in game.battle.enemies:
		if foe.kind=="fiend":found_heliac=true
	check(found_heliac and not game.battle.spawned_bosses.has("warden"),"Heliac unlocks after scouts and warriors")
	c.fiend=true
	c.sigil=true
	c.undead=2
	c.elites=2
	game.battle.sync_encounters()
	check(not game.battle.spawned_bosses.has("warden"),"No castle boss until beacon is lit")
	c.beacon=true
	game.battle.sync_encounters()
	check(game.battle.spawned_bosses.has("warden") and not game.battle.spawned_bosses.has("regent"),"First Lord unlocks after beacon; final boss waits")
	var boss_actor:Node3D
	for e2 in game.battle.enemies:
		if e2.kind=="warden":boss_actor=e2
	check(is_instance_valid(boss_actor),"Hollow Sage is instantiated")
	if is_instance_valid(boss_actor):
		game.battle.damage_enemy(boss_actor,boss_actor.max_health*.51)
		check(int(boss_actor.get_meta("boss_phase",1))==2,"Real boss phase change at half HP")
		game.battle.damage_enemy(boss_actor,boss_actor.max_health)
		game.battle.sync_encounters()
		check(c.warden and game.battle.spawned_bosses.has("vespera"),"Vespera unlocks after Hollow Sage defeat")
	for k in ["vespera","marrow","kaelen"]:
		var lord:Node3D
		for b in game.battle.enemies:
			if b.kind==k and not b.dead:lord=b
		check(is_instance_valid(lord),"Lord actual staged actor "+k)
		if is_instance_valid(lord):game.battle.damage_enemy(lord,lord.max_health+5);game.battle.sync_encounters()
	check(game.battle.spawned_bosses.has("regent"),"Fallen Falcon unlocks after all four Lords")
	var final_boss:Node3D
	for e3 in game.battle.enemies:
		if e3.kind=="regent":final_boss=e3
	check(is_instance_valid(final_boss) and final_boss.position.distance_to(game.dark_fortress.boss_point())<.2,"Final Boss is grounded in separate hostile fortress, not player home")

	game.battle.mana=100
	check(game.battle.skill(0) and game.battle.mana<100 and game.battle.skill_cd[0]>0,"Eclipse Slash mana and cooldown")
	check(game.battle.skill(1),"Shadow Dash skill")
	check(game.battle.skill(2),"Emerald Rune Burst skill")
	game._teleport(Vector3(game.realm.path_x(-78),game.realm.road_y(-78),-78))
	game._select_class("mage")
	await frames(3)
	game.battle.cool=0
	game.battle.stamina=100
	game.battle.mana=100
	game.battle.arc_timer=0
	game.action("aim_start")
	await frames(2)
	game.action("aim_release")
	check(not game.battle.shots.is_empty() and game.battle.shots[-1].kind=="magic" and game.battle.mana<100 and game.battle.arc_timer==0,"Mage hold-to-aim casts real ranged spell, not sword melee")
	game._select_class("elf")
	await frames(3)
	game.battle.cool=0
	game.battle.stamina=100
	game.action("aim_start")
	await frames(2)
	game.action("aim_release")
	check(not game.battle.shots.is_empty() and game.battle.shots[-1].kind=="arrow" and game.battle.arc_timer==0,"Elf hold-to-aim fires arrow, not sword melee")
	game._select_class("monster")
	check(game.hero.has_skeleton() and int(game.hero.get_meta("galaxy_mantle_count",0))>0 and game.battle.max_health==145.0 and game.battle.melee_multiplier>1.0,"Monster class has real rig, galaxy cloak and stronger melee")
	game._select_class("swordsman")
	var outside:=Vector3(150,0,-80)
	outside.y=game.realm.height_at(outside.x,outside.z)
	check(game.realm.legal_position(outside),"Compact kingdom legal 150m off-road")
	game._teleport(outside)
	await frames(20)
	check(game.player_body.is_on_floor(),"Physical off-road floor supports player")
	check(not game.realm.legal_position(Vector3(0,0,-6000)),"Old 6.2km noodle route no longer playable")
	check(game.realm.map_paths().size()>=4,"Real dirt branch route graph")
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
	# Every actual actor belongs to the compact map rather than a remote highway.
	var compact_enemies:=true
	for foe in game.battle.enemies:
		compact_enemies=compact_enemies and absf(foe.position.x)<400 and absf(foe.position.z)<400
	check(compact_enemies,"All enemies belong to compact kingdom")


	game.sound.loops.stop()
	await frames(3)
	game.queue_free()
	await process_frame
	if failures==0:print("SMOKE PASS")
	else:print("SMOKE FAILURES: ",failures)
	quit(0 if failures==0 else 1)
