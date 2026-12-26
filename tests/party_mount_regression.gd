extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):for i in range(n):await physics_frame
func check(ok:bool,label:String):
	print(("MOUNT_PASS " if ok else "MOUNT_FAIL ")+label)
	if not ok:failures+=1
func key(code:int,down:bool):
	var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down;Input.parse_input_event(e)
func run():
	var g=load("res://main.tscn").instantiate();root.add_child(g);await frames(4);g.start_game(true,false);await frames(8)
	var z:=44.0
	g._teleport(Vector3(g.realm.path_x(z),g.realm.road_y(z),z));await frames(6)
	var party=g.companions
	check(party.summon(4)==4,"Four physical companions summoned")
	g.action("mount");await frames(12)
	check(g.riding,"Player mount engaged")
	var start:Vector3=g.player_body.position
	var prev:Array[Vector3]=[]
	for m in party.members:
		prev.append(m.body.global_position)
		check(is_instance_valid(m.horse) and m.horse.visible and m.horse.has_skeleton(),"Rigged horse "+str(m.data.name))
		check(m.actor.rig.current_state=="mount","Seated animation "+str(m.data.name))
	key(KEY_W,true);key(KEY_CTRL,true)
	var maxstep:=0.0
	for i in range(490):
		var p:Vector3=g.player_body.position
		var q:=Vector3(g.realm.path_x(p.z-1.2),p.y,p.z-1.2)
		var d:=q-p
		g.camera_yaw=atan2(-d.x,-d.z);g.smooth_yaw=g.camera_yaw
		await physics_frame
		for j in range(party.members.size()):
			var pos:Vector3=party.members[j].body.global_position
			maxstep=maxf(maxstep,pos.distance_to(prev[j]));prev[j]=pos
		if g.player_body.position.z<-40.0:break
	key(KEY_W,false);key(KEY_CTRL,false)
	await frames(100)
	var maxdist:=0.0
	for m in party.members:
		var pos:Vector3=m.body.global_position
		maxdist=maxf(maxdist,pos.distance_to(g.player_body.position))
		print("Rider ",m.data.name," p=",pos," floor=",g._floor_y(pos)," anim=",m.actor.rig.current_state)
		check(absf(pos.y-g._floor_y(pos))<.8,"Grounded horse "+str(m.data.name))
	var traveled:=start.distance_to(g.player_body.position)
	print("Traveled ",traveled," maxDist ",maxdist," step ",maxstep)
	check(traveled>50,"Long mounted route >50m")
	# Four horses occupy spaced trail slots up to 19.3m behind the rider.
	# Allow one obstacle-avoidance radius; verify actual distance to each slot.
	var max_trail_error:=0.0
	for i in range(party.members.size()):
		var slot:Vector3=party._trail_target(5.5+float(i)*4.6)
		max_trail_error=maxf(max_trail_error,party.members[i].body.global_position.distance_to(slot))
	check(party.active_count()==4 and maxdist<22.5 and max_trail_error<4.5,"All four mounted followers catch up to spaced trail slots")
	check(maxstep<.48,"No companion sky launch or teleport during ride")
	g.action("mount")
	await frames(25)
	for m in party.members:
		check(not m.horse.visible and not m.mounted and absf(m.actor.position.y)<.01,"Dismount returns rider to ground")
		check(m.actor.rig.current_state!="mount","Dismount animation resets")
	quit(failures)
