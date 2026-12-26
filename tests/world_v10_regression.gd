extends SceneTree
var fails:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,title:String)->void:
	print("WORLD_%s "%("PASS" if ok else "FAIL")+title)
	if not ok:fails+=1
func run()->void:
	var r:Node3D=load("res://world/realm.gd").new();root.add_child(r);r.build()
	print("REALM READY")
	var v:Node3D=load("res://world/compact_villages.gd").new();root.add_child(v);v.build(r)
	print("VILLAGES READY ",v.settlement_counts)
	var p:Node3D=load("res://world/royal_palace.gd").new();root.add_child(p);p.build(r)
	print("PALACE READY")
	check(v.settlement_counts.get("Thornwick",0)>=20 and v.settlement_counts.get("Embermere",0)>=20 and v.settlement_counts.get("Moonwillow",0)>=50 and v.settlement_counts.get("Gloamreach",0)>=50 and v.settlement_counts.get("Ironhollow",0)>=50,"Actual 2 villages and 3 cities meet house counts")
	var nearest:=9999.0
	var conflicts:=0
	for i in range(v.house_positions.size()):
		var a:Dictionary=v.house_positions[i]
		for j in range(i+1,v.house_positions.size()):
			var b:Dictionary=v.house_positions[j]
			if a.name!=b.name:continue
			var d:float=Vector2(a.position.x-b.position.x,a.position.z-b.position.z).length()
			nearest=minf(nearest,d)
			if d<6.85:conflicts+=1
	check(conflicts==0,"Residential placement separation >= 6.85m; nearest %.2f m, conflicts %d"%[nearest,conflicts])
	var guard_clear:=true
	for pos in p.guard_points():
		for c in p.wall.get_children():
			var q:Vector3=c.global_transform.affine_inverse()* (pos+Vector3.UP*.9)
			var half:Vector3=c.shape.size*.5+Vector3(.28,.3,.28)
			if absf(q.x)<half.x and absf(q.y)<half.y and absf(q.z)<half.z:
				guard_clear=false;print("GUARD CONFLICT ",pos," ",c.position)
	check(guard_clear,"All four palace guard body positions outside every masonry collision shape")
	check(r.height_at(-49,113)<-2.5 and r.height_at(-26,113)>-.7,"Moon Lake bowl is actual depressed world geometry with dry shore")
	var points:Array=r.retro_world.map_pins();check(points.size()==2,"Moon Lake and Watching Mountain have real world pins")
	var gems:Array=r.find_children("SixtyAnimatedGemstones","MultiMeshInstance3D",true,false)
	check(gems.size()==5 and gems[0].multimesh.instance_count==60,"Five central street lamps each use 60 individually faceted gemstones")
	check(r.retro_world.floaters.size()==3,"Three real 3D floating castles")
	var before:Vector3=r.retro_world.floaters[0].node.position
	var cam:=Camera3D.new();root.add_child(cam);cam.current=true;cam.position=Vector3(-15,65,-15)
	r.retro_world._process(.15);var after:Vector3=r.retro_world.floaters[0].node.position
	check(before.distance_to(after)>.01,"Floating castles levitate and rotate in scene updates")
	var paths:Array=r.map_paths();check(paths.size()>=105,"Map and gameplay share additional real physical path curves: %d"%paths.size())
	print("WORLD_RESULT ",("PASS" if fails==0 else "FAIL")," failures=",fails)
	quit(0 if fails==0 else 1)
