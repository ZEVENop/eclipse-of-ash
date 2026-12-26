extends SceneTree
var failed:=0
func _initialize():call_deferred("run")
func frames(n:int):for i in range(n):await physics_frame
func check(x:bool,name:String):
	print(("CURSE_PASS " if x else "CURSE_FAIL ")+name)
	if not x:failed+=1
func run():
	var r=load("res://world/realm.gd").new();root.add_child(r);r.build()
	var c=load("res://world/cursed_colossi.gd").new();root.add_child(c);c.build(r)
	await frames(4)
	check(c.colossi.size()==2 and c.lava_patches.size()>=4,"Two distinct statue actors and lava patches")
	for i in range(2):
		var a:Node3D=c.colossi[i].actor
		check(a.has_skeleton() and a.get_meta("galaxy_mantle_count",0)>0,"Real skeletal rig and galaxy mantle "+str(i))
		check(c.colossi[i].stone and not a.rig.player.is_playing(),"Initial frozen stone "+str(i))
		check(a.global_position.distance_to(c.origins[i])<.01,"Exact plinth anchoring "+str(i))
	check(c.origins[0].distance_to(c.origins[1])>10.0 and c.origins[0].z<-244.9 and c.origins[1].z<-244.9,"Opposite distinct abyss ledges behind private castle")
	r.day_night.day_count=0;r.day_night.set_hour(22.7)
	c.update(.016,Vector3.ZERO,r.day_night)
	check(not c.active,"No distant spawn event")
	c.update(.016,c.view_center+Vector3(0,4,10),r.day_night)
	check(c.active and c.first_duel_done and c.event_count==1,"First visible approach starts duel")
	var live_materials:=true
	for x in c.colossi:live_materials=live_materials and not x.stone
	check(live_materials,"Actual original materials restored")
	var seen:Array[int]=[]
	var attack_seen:=false
	var melee_seen:=false
	for i in range(1460):
		c.update(1.0/60,c.view_center,r.day_night)
		await physics_frame
		if c.active:
			if c.stage not in seen:seen.append(c.stage)
			for x in c.colossi:
				if x.actor.rig.current_state in ["attack","heavy","hit"]:attack_seen=true
			if c.blade_clashes>0:melee_seen=true
	check(not c.active and seen.size()>=9 and melee_seen and attack_seen and c.combat_separation<20.0 and c.punch_impacts>=2 and c.spell_impacts>=2,"Actual 24s close skeletal melee, punch contact, and travelling spells")
	for i in range(2):
		check(c.colossi[i].stone and c.colossi[i].actor.global_position.distance_to(c.origins[i])<.01,"Returns to original stone plinth "+str(i))
	r.day_night.day_count=89;c.update(.016,c.view_center,r.day_night)
	check(not c.active,"No repeat at day89")
	r.day_night.day_count=90;r.day_night.set_hour(23.0);c.update(.016,c.view_center,r.day_night)
	check(c.active and c.event_count==2,"Repeat after ninety days")
	var saved:Dictionary=c.save_state()
	c.load_state(saved)
	check(not c.active and c.first_duel_done and c.next_duel_day>179.0,"Persistent schedule resumes stone")
	quit(failed)
