extends SceneTree
var failures:=0
func _initialize()->void:call_deferred("run")
func frames(n:int)->void:
	for i in range(n):await physics_frame
func check(ok:bool,label:String)->void:
	print(("CREW_PASS " if ok else "CREW_FAIL ")+label)
	if not ok:failures+=1
func run()->void:
	var g=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
	g.start_game(false,false);await frames(8);g.campaign.chill=false
	var z:float=-88.0
	g._teleport(Vector3(g.realm.path_x(z),g.realm.road_y(z),z));await frames(8)
	for e in g.battle.enemies:e.dead=true;e.hide()
	var party=g.companions
	check(party.summon(2)==2,"Two distinct summoned allies")
	if party.members.size()<2:quit(1);return
	for m in party.members:check(m.actor.has_skeleton(),"Actual skeleton "+str(m.data.name))
	var ald:Dictionary=party.members[0];var seren:Dictionary=party.members[1]
	g.action("mount");await frames(12)
	check(g.riding and ald.mounted and seren.mounted,"Party mounted before threat")
	var q:Vector3=ald.body.global_position+Vector3(0,0,-1.2);q.y=g._floor_y(q)
	g.battle.spawn_at("scout",q,150.0,1.0)
	var e:Node3D=g.battle.enemies[-1];e.cooldown=999.;e.visible=true
	seren.cooldown=999.;ald.cooldown=0.
	var hp:float=e.health;var blade_played:=false;var dismounted:=false
	for i in range(210):
		await physics_frame
		blade_played=blade_played or ald.actor.rig.current_state=="attack"
		dismounted=dismounted or not ald.mounted
	check(dismounted,"Mounted ally automatically dismounts for hostile")
	check(blade_played and e.health<hp,"Aldric visible melee attack and enemy HP "+str(hp)+" -> "+str(e.health))
	e.dead=true;e.hide();ald.cooldown=999.;seren.cooldown=0.
	q=seren.body.global_position+Vector3(0,0,-3.0);q.y=g._floor_y(q)
	g.battle.spawn_at("scout",q,180.,1.0)
	var ranged:Node3D=g.battle.enemies[-1];ranged.cooldown=999.;ranged.visible=true
	var rhp:float=ranged.health;var ranged_played:=false;var arrow_seen:=false
	for i in range(250):
		await physics_frame
		ranged_played=ranged_played or seren.actor.rig.current_state=="ranged"
		for shot in g.battle.shots:
			if shot.friendly and shot.kind=="arrow":arrow_seen=true
	check(ranged_played and arrow_seen and ranged.health<rhp,"Seren real animation/projectile and enemy HP "+str(rhp)+" -> "+str(ranged.health))
	ranged.dead=true;ranged.hide();await frames(220)
	check(ald.mounted and seren.mounted,"Allies remount after sustained clear")
	party.dismiss();g.queue_free();await process_frame
	print("CREW_V08_RESULT ",failures);quit(failures)
