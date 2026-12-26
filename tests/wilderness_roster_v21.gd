extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(v:bool,description:String)->void:
 print(("ROSTER21_PASS " if v else "ROSTER21_FAIL ")+description)
 if not v:failures+=1
func run():
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g);await process_frame;g.start_game(false,false);g.set_physics_process(false)
 var b=g.battle;b.creator_allowed=false;b.creator_one_hit=false
 var selected:Dictionary={}
 for i in range(b.wild_camps.size()):
  var c:Dictionary=b.wild_camps[i]
  if c.name=="Roadside mixed patrol" and not selected.has("road"):selected["road"]=i
  if c.name=="Outer graveyard" and not selected.has("grave"):selected["grave"]=i
  if "swamp_troll" in b.wilderness_roster(c) and not selected.has("troll"):selected["troll"]=i
 check(selected.size()==3,"Actual current roster includes roadside, graveyard and troll camp")
 var ids:Dictionary={}
 for family in selected:
  var i:int=selected[family]
  g._teleport(b.wild_camps[i].position);b._sync_wilderness(true)
  for j in 8:b._tick_wild_spawn()
  var actual:Dictionary={}
  for a in b.wild_active.get(i,[]):
   if is_instance_valid(a) and is_instance_valid(a.visual) and not b._safe(a.position):
    actual[str(a.get_meta("roster_id",""))]=true
    ids[str(a.get_meta("roster_id",""))]=true
  print("ROSTER21_ACTUAL ",family," ",actual.keys())
  check(actual.size()>=2,"Real queued roster multiple authored families: "+family)
  if family=="troll":check(actual.has("swamp_troll"),"Actual swamp troll still appears in a true troll camp")
  g._teleport(Vector3(0,g.realm.road_y(5),5));b._sync_wilderness()
 check(ids.size()>=6,"Diverse monster families retained across current regions")
 print("ROSTER21_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
