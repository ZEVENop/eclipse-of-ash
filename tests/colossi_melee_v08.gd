extends SceneTree
class Terrain:
	extends Node3D
	func height_at(x:float,z:float)->float:return -28.0
	func road_y(z:float)->float:return 17.55
	func path_x(z:float)->float:return 8.77
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	print(("DUEL_PASS " if ok else "DUEL_FAIL ")+label)
	if not ok:failures+=1
func run():
	var r:=Terrain.new();root.add_child(r)
	var c=load("res://world/cursed_colossi.gd").new();root.add_child(c);c.build(r)
	for i in range(4):await process_frame
	check(c.colossi.size()==2 and c.origins[0].z<-244.9 and c.origins[1].z<-244.9,"Both rear anchored statues")
	for i in range(2):
		check(c.colossi[i].actor.has_skeleton() and c.colossi[i].stone,"Skeletal statue "+str(i))
		var seg:PackedVector3Array=c._sword_segment(i);print("BLADE ",i," ",seg)
		check(seg.size()==2,"Actual weapon mesh segment "+str(i))
	c.force_event()
	for i in range(1460):
		c.update(1.0/60,c.view_center)
		await process_frame
		if i%60==0:print("FRAME ",i," phase ",c.stage," dist ",c.combat_separation," sword ",c.closest_blade_distance," clashes ",c.blade_clashes," state ",c.colossi[0].actor.rig.current_state,"/",c.colossi[1].actor.rig.current_state)
	check(c.combat_separation<20.0,"Actual colossi approach each other for melee")
	check(c.closest_blade_distance<4.5 and c.blade_clashes>0,"Actual 3D sword contact detected")
	check(not c.active and c.colossi[0].stone and c.colossi[1].stone,"Both return to stone")
	print("FINAL ",c.combat_separation," ",c.closest_blade_distance," ",c.blade_clashes)
	quit(failures)
