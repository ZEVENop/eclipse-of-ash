extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in range(n):await physics_frame
func check(ok:bool,label:String):
 print(("INVASION_PASS " if ok else "INVASION_FAIL ")+label)
 if not ok:failures+=1
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 g.start_game(true,false);await frames(12)
 g.set_physics_process(false)
 var invasion:Node3D=g.demon_invasion
 print("INVASION_SITE ",invasion.center," APPROACH ",invasion.approach)
 check(invasion.center.is_finite() and invasion.approach.is_finite(),"Actual low-slope field reachable from authored road")
 if not invasion.center.is_finite():quit(1);return
 check(not g.battle._safe(invasion.center) and g.realm.legal_position(invasion.center),"Raid field outside every protected zone and legal surface")
 var before:int=g.battle.enemies.size()
 invasion.visited_demon=true
 g._teleport(invasion.center);await frames(5)
 g.battle.update(.2)
 check(not invasion.active() and invasion.reserved_ai_slots()==0 and invasion.units.is_empty(),"CHILL mode strictly prevents mobilization")
 g.campaign.chill=false;g.battle.invulnerability=999.
 g.battle.update(.2)
 check(invasion.active() and invasion.reserved_ai_slots()==8,"Reserves all eight slots prior to first rig construction")
 var cap_ok:=true
 for i in range(10):
  g.battle.update(.18);await frames(1)
  var live:=0
  for row in invasion.units:
   if is_instance_valid(row.actor) and not row.actor.dead:live+=1
  cap_ok=cap_ok and live<=invasion.reserved_ai_slots() and invasion.reserved_ai_slots()<=8 and g.battle.active_ai.size()+invasion.reserved_ai_slots()-invasion.active_demon_ids().size()<=10
 check(cap_ok and invasion.units.size()==8 and invasion.active_demon_ids().size()==4 and invasion.active_demon_actors().size()==4,"Actual four guards plus four demons, staged and within reserved slots")
 var valid:=true
 for row in invasion.units:
  valid=valid and not g.battle._safe(row.actor.position) and g.realm.legal_position(row.actor.position)
  if row.team==1:valid=valid and row.actor in g.battle.enemies and bool(row.actor.get_meta("invasion_actor",false))
 check(valid,"Demons registered with real Battle and all units outside protected zones")
 # Integrated controller uses global shared battle budget.
 var hostile:Node3D=invasion.active_demon_actors()[0]
 check(g.battle.is_active_enemy(hostile),"Player can target actual registered raid demon in shared AI set")
 var before_hp:float=hostile.health;g.battle.damage_enemy(hostile,1.0)
 check(hostile.health<before_hp,"Player can actually damage the active raid demon")
 # Advance at native frame time proving opposing combat.
 for i in range(520):
  g.battle.update(1./60.)
  await physics_frame
  if invasion.human_hits>0 and invasion.demon_hits>0:break
 print("INVASION_HITS human=",invasion.human_hits," demon=",invasion.demon_hits," player=",invasion.player_hits)
 check(invasion.human_hits>0 and invasion.demon_hits>0,"Real opposing AI attacks damage both armies")
 check(invasion.reserved_ai_slots()<=8 and g.battle.active_ai.size()+invasion.reserved_ai_slots()-invasion.active_demon_ids().size()<=10,"Combat reservation and ordinary AI share cap ten")
 g.campaign.chill=true;g.battle.update(.2);await frames(3)
 check(invasion.units.is_empty() and invasion.active_demon_ids().is_empty() and invasion.reserved_ai_slots()==0,"CHILL transition immediately removes all raid combatants")
 check(g.battle.enemies.filter(func(a):return is_instance_valid(a) and bool(a.get_meta("invasion_actor",false))).is_empty(),"No invasion actors remain registered after cleanup")
 print("INVASION_RESULT ",failures," baseline_enemy_count ",before)
 g.queue_free();await process_frame;quit(failures)
