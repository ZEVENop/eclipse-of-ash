extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):for i in range(n):await physics_frame
func check(ok:bool,s:String):
	print(("FORT_PASS " if ok else "FORT_FAIL ")+s)
	if not ok:failures+=1
func key(code:int,down:bool):
	var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down;Input.parse_input_event(e)
func walk(g:Node,route:Array[Vector3])->bool:
	g._teleport(route[0])
	await frames(8)
	key(KEY_W,true)
	var old:Vector3=g.player_body.position
	for i in range(1,route.size()):
		var target:Vector3=route[i]
		var reached:=false
		for frame in range(320):
			var p:Vector3=g.player_body.position
			var d:=Vector3(target.x-p.x,0,target.z-p.z)
			if d.length()<.45:reached=true;break
			g.camera_yaw=atan2(-d.x,-d.z);g.smooth_yaw=g.camera_yaw
			await physics_frame
			if g.player_body.position.distance_to(old)>.8:
				key(KEY_W,false)
				print("Unexpected step ",i," ",g.player_body.position," ",old)
				return false
			old=g.player_body.position
		if not reached:
			key(KEY_W,false)
			print("STUCK ",i," ",g.player_body.position," -> ",target)
			return false
	key(KEY_W,false)
	return true
func run():
	var g=load("res://main.tscn").instantiate();root.add_child(g);await frames(4);g.start_game(true,false);await frames(5)
	var palace=g.get("palace")
	if not is_instance_valid(palace):
		palace=load("res://world/royal_palace.gd").new();g.add_child(palace);palace.build(g.realm)
	var fort=g.get("dark_fortress")
	if not is_instance_valid(fort):
		fort=load("res://world/dark_fortress.gd").new();g.add_child(fort);fort.build(g.realm)
	await frames(8)
	check(palace.npcs.size()==5,"King and four guards")
	for n in palace.npcs:check(n.has_skeleton(),"Rigged "+n.kind)
	print("palace route ",palace.walk_route())
	print("fort route ",fort.walk_route())
	check(await walk(g,palace.walk_route()),"Physical palace entry gate, courtyard, hall, and king")
	check(palace.interact(g.hero.position).begins_with("KING"),"King actual dialogue at reachable point")
	check(await walk(g,fort.walk_route()),"Physical fortress entry gate, courtyard and boss arena")
	check(g.player_body.position.distance_to(fort.boss_point())<1.2,"Boss coordinate reachable")
	var a:Vector3=g.castle.boss_point()
	var q:=PhysicsRayQueryParameters3D.create(a+Vector3.UP,a+Vector3.UP+Vector3(0,0,-7.2),1)
	var hit:Dictionary=g.get_world_3d().direct_space_state.intersect_ray(q)
	check(not hit.is_empty(),"Private home rear solid")
	quit(failures)
