extends SceneTree
## Actual normal Player survival: do not depend on debug/Creator flight.
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print("SURVIVAL22_" + ("PASS " if ok else "FAIL ") + label)
 if not ok:failures+=1
func frames(n:int)->void:
 for i in n:await physics_frame
func relocate(g:Node3D,x:float,z:float)->void:
 g._teleport(Vector3(x,g.realm.height_at(x,z),z),true)
 await frames(120)
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 if not is_instance_valid(g.hero) or not is_instance_valid(g.survival):quit(1);return
 check(not g.creator_build and not is_instance_valid(g.creator_editor),"standard Player")
 g.survival.activate();g.start_game(false,false);await frames(50)
 check(g.survival.total_infected()==60 and g.campaign.survival,"60 target campaign")
 var start_visible:=0
 for a in g.battle.enemies:
  if is_instance_valid(a) and a.visible and a.has_meta("survival_id") and not a.dead:start_visible+=1
 check(start_visible>=3,"actual visible and alive infected town enemies at normal start: "+str(start_visible))
 await relocate(g,-154.,-95.)
 var kinds:Dictionary={}
 var sky:int=0
 var ground:int=0
 for a in g.survival.field.loaded.values():
  if not is_instance_valid(a) or a.dead or not a.visible:continue
  kinds[str(a.get_meta("roster_id",""))]=true
  if a.get_meta("survival_sky",false) and (a.position.y-g.realm.height_at(a.position.x,a.position.z)>1.0):sky+=1
  if not a.get_meta("survival_sky",false) and not a.has_meta("flight"):ground+=1
 check(kinds.size()>=3 and ground>=1,"visible diverse wilderness enemies: "+str(kinds.keys()))
 check(sky>=1,"sky patrol visible from ground (no flight privileges)")
 check(g.battle.active_ai.size()<=g.battle.ACTIVE_AI_LIMIT,"performance AI cap enforced")
 await relocate(g,-3354.,-1321.)
 var far:int=0
 for a in g.survival.field.loaded.values():
  if is_instance_valid(a) and a.visible and not a.dead:far+=1
 check(far>=2,"actual distant map visible enemy field: "+str(far))
 check(not g.creator_build and not g.battle.creator_allowed and not is_instance_valid(g.creator_editor),"survival does not activate Creator")
 print("SURVIVAL22_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
