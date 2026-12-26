extends SceneTree
## State-transition proof for actual authored infected objective GPS and save data.
var fail:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("NAV70_PASS " if ok else "NAV70_FAIL ")+msg)
 if not ok:fail+=1
func frames(n:int):
 for i in range(n):await physics_frame
func pin_for(g:Node3D,name_:String)->Dictionary:
 for pin in g.survival.map_encounter_pins():
  if str(pin.name)==name_:return pin
 return {}
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(8)
 g.ui.request_start(false,true,true);g.ui.confirm_class();await frames(80)
 var name_:="Thornwick Infected"
 var chosen:Dictionary=pin_for(g,name_)
 check(int(chosen.get("remaining",0))==8 and g.survival.total_infected()==60,"existing 8 infected and 60 district count")
 g.ui.full_map.select_pin(chosen)
 var first:Vector3=g.ui.get_waypoint()
 # Choose a nearby actual infected group; normal AI walks/chases.
 var shifted:=false
 for k in range(320):
  await physics_frame
  if k%10!=0:continue
  var pin:=pin_for(g,name_)
  if g.ui.get_waypoint().distance_to(first)>1.0:
   shifted=true
   var expected:Vector3=g.ui.full_map._point_for_pin(pin)
   check(g.ui.get_waypoint().distance_to(expected)<1.25,"tracked selected group GPS agrees with actual living infected")
   break
 check(shifted,"selected infected GPS moved as native actors patrolled")
 var group:Array=[]
 for a in g.survival.loaded[0]:
  if is_instance_valid(a) and not a.dead and str(a.kind)=="zombie":group.append(a)
 check(group.size()==8,"real authored town actors present")
 # Direct battle damage here is isolated state-transition validation only;
 # the separate route test uses ordinary player inputs and no synthetic kills.
 for a in group:g.battle.damage_enemy(a,100000.0)
 await frames(35)
 check(g.survival.defeated.size()==8 and g.campaign.survival_kills==8,"actual battle defeat updates the district count")
 check(int(pin_for(g,name_).get("remaining",-1))==0,"group remaining count reaches zero")
 var listed:=false
 for pin in g.ui.full_map._encounter_pins():
  if str(pin.name)==name_:listed=true
 check(not listed and not g.ui.has_waypoint(),"reclaimed group disappears from hunt list and clears tracked custom GPS")
 check(int(pin_for(g,"Thornwick Graves").get("remaining",-1))==4,"separate grave objective remains authentic")
 var road:Vector3=g.ui.full_map.waypoint_at_world(Vector2(0,-38))
 g.ui.set_waypoint(road,"")
 await frames(28)
 check(g.ui.has_waypoint() and g.ui.get_waypoint().distance_to(road)<.01,"ordinary manually selected road GPS stays fixed")
 var snapshot:Dictionary=g.survival.save_state()
 g.survival.load_state(snapshot);await frames(45)
 check(g.survival.defeated.size()==8 and int(pin_for(g,name_).get("remaining",-1))==0 and g.campaign.survival_target==60,"save-state restore retains cleared group and 60 district target")
 var alive_zombies:=0
 for a in g.survival.loaded.get(0,[]):
  if is_instance_valid(a) and not a.dead and str(a.kind)=="zombie":alive_zombies+=1
 check(alive_zombies==0,"cleared native town actors cannot respawn after restore")
 print("NAV70_RESULT ",fail)
 g.queue_free();await process_frame;quit(fail)
