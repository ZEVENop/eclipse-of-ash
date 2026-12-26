extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
	for i in range(n):await physics_frame
func check(x:bool,s:String):
	print(("PARTY_PASS " if x else "PARTY_FAIL ")+s)
	if not x:failures+=1
func key(code:int,down:bool):
	var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down;Input.parse_input_event(e)
func run():
	var game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await frames(4)
	game.start_game(true,false)
	await frames(8)
	var z:=15.0
	game._teleport(Vector3(game.realm.path_x(z),game.realm.road_y(z),z))
	await frames(4)
	var party=game.companions
	var n:int=party.summon(4)
	check(n==4,"Summon four actual rigged members")
	var start:Array[Vector3]=[]
	for m in party.members:
		start.append(m.body.global_position)
		check(m.actor.has_skeleton(),"Skeletal rig: "+str(m.data.name))
		check(m.body.collision_mask==1,"Terrain/wall capsule mask")
	key(KEY_W,true)
	var max_step:=0.0
	var prev:Array[Vector3]=start.duplicate()
	for tick in range(530):
		var p:Vector3=game.player_body.position
		var t:=Vector3(game.realm.path_x(p.z-.8),p.y,p.z-.8)
		var d:Vector3=t-p
		game.camera_yaw=atan2(-d.x,-d.z);game.smooth_yaw=game.camera_yaw
		await physics_frame
		for i in range(party.members.size()):
			var q:Vector3=party.members[i].body.global_position
			max_step=maxf(max_step,q.distance_to(prev[i]));prev[i]=q
	key(KEY_W,false)
	await frames(120)
	var travelling:=0
	var maxdist:=0.0
	for i in range(party.members.size()):
		var pos:Vector3=party.members[i].body.global_position
		if start[i].distance_to(pos)>7.0:travelling+=1
		maxdist=maxf(maxdist,pos.distance_to(game.player_body.position))
		print("member ",i," start ",start[i]," end ",pos," state ",party.members[i].actor.rig.current_state)
	check(travelling==4 and maxdist<9,"All four physically walked with player: "+str(travelling)+" max range "+str(maxdist))
	check(max_step<.5,"No companion teleport in continuous walk: max step "+str(max_step))
	check(game.campaign.kills==0 and game.battle.coins==0,"CHILL party didn't fight")
	# Switch campaign hot and test real damage via existing battle enemy API.
	game.campaign.chill=false
	party.dismiss()
	z=-88
	game._teleport(Vector3(game.realm.path_x(z),game.realm.road_y(z),z))
	await frames(6)
	n=party.summon(1)
	check(n==1,"Combat companion summon")
	if n==1:
		var m:Dictionary=party.members[0]
		var q:Vector3=m.body.global_position+Vector3(0,0,-1.25)
		q.y=game._floor_y(q)
		game.battle.spawn_at("scout",q,120,1.0)
		var e:Node3D=game.battle.enemies[-1]
		var hp:float=e.health
		await frames(210)
		print("Enemy health ",hp," -> ",e.health," party state ",m.actor.rig.current_state)
		check(e.health<hp,"Combat party actually damages hostile")
	party.dismiss()
	await frames(5)
	check(party.active_count()==0,"Dismiss removes party")
	quit(failures)
