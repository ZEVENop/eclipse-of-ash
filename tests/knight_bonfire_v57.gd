extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("REST57_","PASS" if ok else "FAIL"," ",msg)
 if not ok:failures+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);await physics_frame;g.set_physics_process(false)
 g._select_class("swordsman");await process_frame
 var h:Node3D=g.hero
 var fire:Node3D=g.bonfires[1]
 g._teleport(fire.position+Vector3(1,0,0));await physics_frame
 g.battle.health=20.;g.battle.mana=2.;g.battle.flasks=0
 g._rest_at(fire);await process_frame
 check(g.resting and h.rig.current_state=="rest" and h.rig.skeleton.get_bone_count()==79,"actual Knight seated on retained native skeletal rest clip")
 check(g.battle.health==g.battle.max_health and g.battle.mana==g.battle.max_mana and g.battle.flasks==3,"real HP MP and potion refill at bonfire")
 check(h.sword_sheathed and h.position.distance_to(g.player_body.position)<.1,"sheathed sword and aligned player collider while resting")
 g._end_rest();await process_frame
 check(not g.resting and h.rig.current_state=="idle","actual Knight returns to native standing action")
 print("REST57_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
