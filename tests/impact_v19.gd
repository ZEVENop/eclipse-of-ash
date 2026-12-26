extends SceneTree
var fails:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("IMPACT19_PASS " if ok else "IMPACT19_FAIL ")+label)
 if not ok:fails+=1
func frames(n:int):
 for i in n:await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 await frames(5);g.start_game(false,false);await frames(12)
 var p:=Vector3(g.realm.path_x(12),0,12)
 p.y=g.realm.height_at(p.x,p.z)
 g.creator_build=false;g.battle.creator_allowed=false
 g.battle.health=g.battle.max_health
 g._teleport(p+Vector3.UP*9.0,true)
 await frames(20)
 check(g.battle.health==g.battle.max_health and g.fall_death_timer==0,"No instantaneous death or damage in midair on moderate drop")
 await frames(75)
 check(g.grounded and g.battle.health<g.battle.max_health and g.battle.health>0 and g.fall_death_timer==0,"Real 9m landing costs HP, no death or respawn")
 var low:float=2.0
 g.battle.health=low;g._apply_fall_impact(7.0)
 check(g.battle.health>=1.0 and g.fall_death_timer==0.0,"Moderate landing never instantly kills low-HP player")
 g.creator_build=true;g.battle.creator_allowed=true;g.battle.health=g.battle.max_health
 g._teleport(p+Vector3.UP*10.0,true)
 await frames(100)
 check(g.grounded and g.battle.health==g.battle.max_health and g.hero.position.distance_to(p)<1.5,"Creator drops physically without HP loss or teleport")
 var before:Vector3=g.hero.position
 g._die_from_fall()
 check(g.battle.health==g.battle.max_health and g.fall_death_timer==0.0,"True void checkpoint recovery remains safe")
 g.creator_editor.toggle_flight();await frames(3)
 g.battle.cool=0.0;g.action("strike");await frames(4)
 check(g.battle.melee_phase()>=0.0 and g.creator_editor.flying,"Actual Creator flight ATTACK initiates timed swing")
 g.queue_free();await process_frame
 print("IMPACT19_RESULT ",fails);quit(fails)
