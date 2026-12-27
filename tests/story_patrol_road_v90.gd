extends SceneTree
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String):
 print(("PATROL90_PASS " if ok else "PATROL90_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.start_game(false,false);g.set_physics_process(false);await frames(4)
 var scouts:Array=[]
 var originals:Dictionary={}
 for a in g.battle.enemies:
  if a.has_meta("original_scout_home"):
   scouts.append(a);originals[a.get_meta("story_patrol")]=a.home
 check(scouts.size()==3,"Original three authored scout patrols present")
 var sun:Node3D=g.realm.sun;var moon:Node3D=g.realm.moon
 g.campaign.story.guided_start=true;g.start_game(false,false);g.set_physics_process(false);await frames(6)
 for a in scouts:
  var p:Vector3=a.position
  var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*2.5,p-Vector3.UP*2.5,1)
  var floor_hit:Dictionary=g.get_world_3d().direct_space_state.intersect_ray(ray)
  var road:Vector3=Vector3(g.realm.path_x(p.z),g.realm.road_y(p.z)+.95,p.z)
  var los:=PhysicsRayQueryParameters3D.create(road,p+Vector3.UP*.85,1)
  var obstruction:Dictionary=g.get_world_3d().direct_space_state.intersect_ray(los)
  print("PATROL90_METRIC ",a.get_meta("story_patrol")," position ",p," physical floor ",floor_hit.get("position")," obstruction ",obstruction.get("collider"))
  check(a.get_meta("guided_scout_route",false) and absf(p.x-g.realm.path_x(p.z))<1.0 and p.z>-90. and p.z<-79.5 and g.realm.legal_position(p),"Same authored scout physically inside guided forest lane")
  check(not floor_hit.is_empty() and absf(floor_hit.position.y-p.y)<.25 and obstruction.is_empty(),"Scout physical floor and open line from actual road verified")
  var across:Vector3=Vector3(g.realm.path_x(p.z)+2.8,p.y,p.z)
  check(not g.battle._can_enemy_step(a,across),"Guided scout cannot patrol across original rail into unreachable side")
 check(g.realm.sun==sun and g.realm.moon==moon and g.campaign.scouts==0,"Original celestial objects and campaign counters untouched")
 g.campaign.story.guided_start=false;g.start_game(false,false);g.set_physics_process(false);await frames(3)
 for a in scouts:
  check(a.home==originals[a.get_meta("story_patrol")] and not a.get_meta("guided_scout_route",true),"Legacy exact authored home restored")
 print("PATROL90_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
