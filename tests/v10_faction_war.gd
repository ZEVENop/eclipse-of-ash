extends SceneTree
class Ground:
 extends Node3D
 func height_at(_x:float,_z:float)->float:return 0.0
var fail:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 print(("WAR_PASS " if ok else "WAR_FAIL ")+label)
 if not ok:fail+=1
func run():
 var ground:=Ground.new();root.add_child(ground)
 var war=preload("res://world/faction_war.gd").new();root.add_child(war);war.setup(ground)
 war.force_event()
 check(war.actors.size()==6,"six actual hostile patrol rigs; visual clans share the same side")
 var first:Vector3=war.actors[0].actor.position
 for i in range(1200):
  war.update(1.0/60,war.origin)
  for a in war.actors:
   if a.actor.rig.player:a.actor.rig.player.advance(1.0/60)
  if i%120==0:print("WAR_FRAME ",i,", melee ",war.melee_events,", fist ",war.punch_events,", spell ",war.spell_events,", casualties ",war.casualties)
 check(war.damage_events==0 and war.casualties==0,"v0.12 request supersedes previous dueling: hostiles no longer fight their own side")
 check(first.distance_to(war.actors[0].actor.position)>.2,"actual restless patrol movement")
 for i in range(4):war.update(.016,war.flyby_center)
 check(war.flybys.size()==4,"living sky patrol: winged knight, witches, large dragon")
 var p:Vector3=war.flybys[0].actor.position
 for i in range(90):war.update(.016,war.flyby_center)
 check(p.distance_to(war.flybys[0].actor.position)>2.0,"real patrol movement")
 print("WAR_RESULT ",war.damage_events," damage / ",war.melee_events," melee / ",war.punch_events," punches / ",war.spell_events," spell / ",war.casualties," casualties")
 quit(fail)
