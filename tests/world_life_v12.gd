extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
	for i in range(n):await physics_frame
func check(ok:bool,title:String):
	print(("LIFE_PASS " if ok else "LIFE_FAIL ")+title)
	if not ok:failures+=1
func run():
	var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g)
	await frames(5)
	g.start_game(true,false)
	await frames(14)
	var fire:Node3D=g.bonfires[1]
	check(fire.seats.size()>=5,"Castle approach camp has enough distinct terrain seats")
	var z:float=fire.position.z
	g._teleport(Vector3(g.realm.path_x(z),g.realm.road_y(z),z))
	await frames(12)
	g.companions.summon(4)
	await frames(16)
	check(g.companions.active_count()==4,"Four actual companions assembled")
	var ss:Vector3=fire.seats[0]
	g._teleport(ss+Vector3(0,0,.1))
	await frames(6)
	g.action("talk")
	await frames(540)
	check(g.resting and g.hero.rig.current_state=="rest","Talk seats the hero on existing real skeletal rest clip")
	var seated:=0;var taken:Array[Vector3]=[]
	for m in g.companions.members:
		print("LIFE_COMPANION ",m.data.name," pos=",m.body.position," target=",m.seat," seated=",m.seated," animation=",m.actor.rig.current_state)
		if m.seated and m.actor.rig.current_state=="rest":
			seated+=1;taken.append(m.seat)
	check(seated==4,"All four companions walked to individual seats and adopted actual rest pose")
	check(fire.seat_claims.size()==5,"Five unique reserved campfire seats")
	g.action("talk")
	await frames(12)
	var standing:=0
	for m in g.companions.members:
		if not m.seated and m.actor.rig.current_state!="rest":standing+=1
	check(not g.resting and standing==4,"Hero standing releases all crew seat states")
	g.companions.dismiss()
	await frames(4)
	var palace:Node3D=g.palace
	var yard:Vector3=palace.grounded(-20,29)
	g._teleport(yard)
	await frames(420)
	check(palace.training_ready and palace.trainees.size()==8 and palace.cavalry.size()==3,"Royal approach stages 8 real training soldiers plus three horses and riders")
	check(is_instance_valid(palace.formation) and palace.formation.multimesh.instance_count==12,"Twelve baked actual guard poses in two low-cost palace formations")
	check(palace.training_strikes>4,"Royal sparring actual animation events")
	var unharmed:=true
	for rec in palace.trainees:
		unharmed=unharmed and rec.actor.health==rec.actor.max_health
	check(unharmed,"Friendly sparring never damages allied trainees")
	var mounted:=0
	for rec in palace.cavalry:
		if rec.rider.rig.has("mount") and rec.rider.rig.current_state=="mount":mounted+=1
	check(mounted==3,"All royal cavalry have actual skeletal saddle poses")
	g.campaign.chill=false
	var target:Vector3=palace.trainees[0].actor.position+Vector3(.7,0,0)
	target.y=g._floor_y(target)
	g.battle.spawn_at("scout",target,160.0,.9)
	var hostile:Node3D=g.battle.enemies[-1]
	await frames(180)
	print("LIFE_DEFENSE ",hostile.health," strikes=",palace.defense_strikes)
	check(palace.defense_strikes>0 and hostile.health<160.0,"Nearby real enemy triggers royal defense and loses HP")
	# Hostile patrols may roam but no longer fight their own faction.
	var war:Node3D=g.battle.faction_war
	war.force_event()
	for i in range(420):war.update(1.0/60.0,war.origin)
	check(war.damage_events==0 and war.casualties==0 and war.actors.size()==6,"Visible hostile patrols never harm other hostile actors")
	g.survival.activate()
	await frames(8)
	var hidden:=true
	for a in palace.npcs:hidden=hidden and not a.visible
	for rec in palace.trainees:hidden=hidden and not rec.actor.visible
	for rec in palace.cavalry:hidden=hidden and not rec.rider.visible and not rec.horse.visible
	if is_instance_valid(palace.formation):hidden=hidden and not palace.formation.visible
	check(hidden,"Survival hides all living palace staff and cavalry")
	print("LIFE_RESULT ",failures)
	g.queue_free();await process_frame;quit(failures)
