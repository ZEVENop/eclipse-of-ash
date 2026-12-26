extends SceneTree
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("V19_COMBAT_PASS " if ok else "V19_COMBAT_FAIL ")+label)
 if not ok:failures+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);await process_frame
 var b:Node3D=g.battle;var h:Node3D=g.hero
 b.creator_allowed=true;b.creator_one_hit=false
 h.rotation.y=0.0
 var pos:Vector3=h.position
 var target:Node3D=b.spawn_creator_monster("obsidian_gargoyle","V19Target",Transform3D(Basis.IDENTITY,pos+Vector3(0,0,-2)),"surface")
 var high:Node3D=b.spawn_creator_monster("obsidian_gargoyle","V19High",Transform3D(Basis.IDENTITY,pos+Vector3(0,9,-2)),"surface")
 var sky:Node3D=b.spawn_creator_monster("obsidian_gargoyle","V19Sky",Transform3D(Basis.IDENTITY,pos+Vector3(0,10,-65)),"surface")
 check(is_instance_valid(target) and is_instance_valid(high) and is_instance_valid(sky),"Actual authored roster winged monsters spawn")
 if not is_instance_valid(sky) or not is_instance_valid(target) or not is_instance_valid(high):quit(1);return
 b._refresh_active_ai(false)
 var hp:float=target.health;var high_hp:float=high.health
 b.cool=0.;b.strike("strike");b._melee_tick(.10)
 check(target.health==hp and b.melee_phase()>0.,"Actual sword swing begins before contact")
 b._melee_tick(.05)
 check(target.health<hp and high.health==high_hp and b.melee_fx.visible,"Timed sword damage, visible trail and vertical clearance gate")
 hp=target.health
 b._melee_tick(.12);b._melee_tick(.40)
 check(target.health==hp and not b.melee_fx.visible and b.melee_phase()<0.,"Single contact; arc clears after recovery")
 b.cool=0.;b.stamina=100.;b.strike("heavy")
 check(b.melee_duration>.7 and b.melee_impact>.2,"Heavy slash uses long windup")
 b._melee_tick(.23)
 check(target.health<hp and b.hitstop>=.1,"Heavy contact and hitstop")
 check(b.visual_sky.has(sky.get_instance_id()) and sky.visible and sky.get_meta("ai_suspended") and b.active_ai.size()<=10 and b.visual_sky.size()<=3,"Winged skyline visible 65m away, excluded from combat budget")
 var before:Vector3=sky.position
 b._visual_sky_tick(sky,.5)
 check(sky.position.distance_to(before)>.01,"Winged skyline animates in air")
 print("V19_COMBAT_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
