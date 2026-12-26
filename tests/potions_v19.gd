extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("POTION_PASS " if ok else "POTION_FAIL ")+msg)
 if not ok:failures+=1
func run():
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false)
 var e:Node3D=g.economy
 for item in e.ITEMS:
  check(is_instance_valid(e.ui_panel.item_icon(item)),"texture loads: "+item)
 g._select_class("monster");await process_frame
 e._add("health_potion",2)
 e.open_bag()
 check(e.ui_panel.visible,"bag opens")
 var icon:Node=e.ui_panel.find_child("Icon_health_potion",true,false)
 check(is_instance_valid(icon) and is_instance_valid(icon.get_node("ItemImage").texture),"bag health item has 3D icon")
 var prior:int=e.count("health_potion")
 g.battle.health=20.
 e.use_item("health_potion")
 check(e.count("health_potion")==prior-1 and is_equal_approx(g.battle.health,80.),"consumes once and heals existing 60hp")
 check(not e.ui_panel.visible,"bag closes so bottle is visible")
 var p:Node3D=e.drink_presentation
 p.set_process(false)
 check(p.active and is_instance_valid(p.bottle) and p.bottle.visible,"actual bottle shown")
 check(is_instance_valid(p.skeleton),"monster rig skeleton")
 p.advance_drink(.52)
 check(p.bottle.get_node("Cork").visible and p.bottle.get_node("Cork").position.y>.101,"actual cork lifts")
 check(p.last_bone_targets.has("L") and p.last_bone_targets.has("R"),"both monster arms posed")
 p.advance_drink(.65)
 check(p.uncorked and not p.bottle.get_node("Cork").visible,"cork removed")
 var neck:Vector3=p.bottle.global_position+p.bottle.global_basis.y*.095
 var mouth:Vector3=p._bone_world("Head")-g.hero.global_basis.z.normalized()*.11-Vector3.UP*.015
 print("POTION_MOUTH_DISTANCE ",neck.distance_to(mouth)," bone ",p._bone_world("Wrist.R")," bottle ",p.bottle.global_position," head ",p._bone_world("Head"))
 check(neck.distance_to(mouth)<.20 and p.reached_mouth,"bottle neck brought to mouth")
 check(e.count("health_potion")==prior-1 and is_equal_approx(g.battle.health,80.),"animation never heals twice")
 g.first_person=true;p.advance_drink(.03)
 check(p.fpp_bottle.visible and not p.bottle.visible,"first-person drink model appears")
 p.advance_drink(1.)
 check(not p.active and p.overrides.is_empty() and p.bottle==null,"animation completes and pose cleared")
 print("POTION_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
