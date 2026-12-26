extends SceneTree
## Normal Player only: moderate falls cost HP, never cause instant death;
## genuine void recovery must put player on a physical safe checkpoint.
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print("FALL22_"+("PASS " if ok else "FAIL ")+label)
 if not ok:failures+=1
func frames(n:int)->void:
 for i in n:await physics_frame
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 if not is_instance_valid(g.battle):quit(1);return
 g.start_game(false,false);await frames(12)
 check(not g.creator_build and not g.battle.creator_allowed and not is_instance_valid(g.creator_editor),"normal Player")
 var p:=Vector3(g.realm.path_x(12.),0.,12.)
 p.y=g.realm.height_at(p.x,p.z)
 g.battle.health=g.battle.max_health
 g._teleport(p+Vector3.UP*9.,true);await frames(20)
 check(g.battle.health==g.battle.max_health and g.fall_death_timer==0.,"moderate drop never damages in midair")
 await frames(75)
 check(g.grounded and g.battle.health<g.battle.max_health and g.battle.health>0. and g.fall_death_timer==0.,"real 9m physical landing costs HP without death")
 g.battle.health=2.;g._apply_fall_impact(7.)
 check(g.battle.health>=1. and g.fall_death_timer==0.,"moderate drop cannot instantly kill wounded hero")
 var cp:Vector3=g.saved_checkpoint
 g._die_from_fall();await frames(180)
 check(g.fall_death_timer==0. and g.battle.health==g.battle.max_health and g.hero.position.distance_to(cp)<2.,"actual void death returns to safe saved checkpoint")
 check(not g.creator_build and not g.battle.creator_allowed,"normal death/landing not using Creator")
 print("FALL22_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
