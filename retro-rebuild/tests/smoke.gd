extends SceneTree
func _initialize()->void:
	call_deferred("run")
func check(b:bool,s:String)->void:
	if not b:
		push_error("SMOKE_FAIL "+s)
		quit(1)
	else:
		print("SMOKE_OK "+s)
func run()->void:
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	check(game.realm.library.size()>=11,"Blender model library loaded")
	check(game.hero.visual!=null and game.hero.pivots.has("Arm_L"),"Hero and iron arm pivots")
	game.start_game(false,true)
	await process_frame
	check(game.mode=="intro","New Game opening timeline active")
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
	await process_frame
	check(game.mode=="play","Skip transitions into gameplay")
	game.action("mount")
	check(game.riding and game.horse.visible,"Mount")
	game.action("mount")
	check(not game.riding,"Dismount")
	game.action("view")
	check(game.first_person,"First person")
	game.action("view")
	game.action("sheathe")
	check(game.hero.sword_sheathed,"Sheathe")
	var e=game.battle.enemies[0]
	game.hero.position=e.position+Vector3(0,0,1.5)
	game.hero.rotation.y=0
	game.battle.strike("strike")
	check(e.health<e.max_health,"Sword melee test")
	game.battle.cool=0.0
	game.battle.launch(game.hero.position+Vector3(0,1,-2),Vector3(0,0,1),false,20,"fire")
	game.battle.strike("strike")
	check(game.battle.shots[-1].friendly,"Fireball reflected")
	var c=game.campaign
	c.kills=3
	c.smith=true
	c.update(-43)
	check(c.act==1,"Act II gate")
	c.fiend=true
	c.sigil=true
	c.update(-107)
	check(c.act==2,"Act III gate")
	c.update(-174)
	check(c.act==3,"Act IV gate")
	c.warden=true
	c.regent=true
	check(c.choose("freedom"),"Ending choice")
	game.sound.loops.stop()
	await process_frame
	game.queue_free()
	await process_frame
	print("SMOKE PASS")
	quit()
