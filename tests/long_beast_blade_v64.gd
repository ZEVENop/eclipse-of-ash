extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("BEAST64_","PASS" if ok else "FAIL"," ",msg)
 if not ok:failures+=1
func attack(b:Node3D,w:Node3D,h:Node3D)->void:
 var hp:float=w.health
 b._cancel_melee();b.cool=0.;b.melee_combo_index=0;b.health=b.max_health;b.invulnerability=0.;b.campaign.chill=false
 h.rotation.y=0.;w.rotation.y=PI;b._refresh_active_ai(false)
 b.strike("strike");b._melee_tick(.10)
 check(w.health==hp,"no damage during windup")
 for i in range(55):b._melee_tick(.016)
 print("BEAST64_METRIC ",w.kind," hp=",hp," -> ",w.health," at ",w.position.distance_to(h.position)," contact=",b.melee_contact_position)
 check(w.health<hp,"native long-body target receives actual sword contact before body overlap")
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);await physics_frame
 var p:=Vector3(218.,g.realm.height_at(218.,-118.),-118.);g._teleport(p,true);await physics_frame
 var b:Node3D=g.battle;var w:Node3D=b.spawn_roster("shadow_dire_wolf",p+Vector3(0.,0.,-1.96))
 if not is_instance_valid(w):print("BEAST64_FAIL no wolf");quit(1);return
 await attack(b,w,g.hero)
 var old:float=w.health
 w.position=p+Vector3(0.,0.,-5.2);w.dead=false
 b._cancel_melee();b.cool=0.;b.strike("strike")
 for i in range(55):b._melee_tick(.016)
 check(w.health==old,"no phantom hit beyond normal attack reach")
 g._activate_demon_realm();await physics_frame
 var dp:Vector3=g.demon_realm.spawn_points()[0];g._teleport(dp+Vector3(0.,0.,1.96));await physics_frame
 var h:Node3D=b.spawn_roster("hellhound",dp)
 if not is_instance_valid(h):print("BEAST64_FAIL no hound");quit(1);return
 await attack(b,h,g.hero)
 print("BEAST64_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
