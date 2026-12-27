extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("PORTAL94_PASS " if ok else "PORTAL94_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(4);g.set_physics_process(false)
 var r:Node3D=g.realm
 var end:Vector3=r.castle_bypass_route()[-1]
 g.ui.set_navigation(g.beacon.position,g.demon_realm.entry_world,r)
 var map:Control=g.ui.full_map
 check(map.path_connected and map.active_route.size()>25,"Real beacon GPS connects to surface portal")
 var nearest:float=INF
 for v in map.active_route:nearest=minf(nearest,v.distance_to(Vector2(end.x,end.z)))
 print("PORTAL94_END_DIST ",nearest," route nodes ",map.active_route.size())
 check(nearest<1.15,"Physical rail end is included before joining the outer road")
 var old_a:=Vector2(-79.6851,-296.3067);var old_b:=Vector2(-75.55334,-299.0347)
 # The actual outer loop was rerouted; nearest graph nodes to the
 # obsolete coordinates can now legitimately be the same new point.
 # Assert that the actual route never takes the original blocked edge.
 var old_edge:=false
 for i in range(map.active_route.size()-1):
  var a:Vector2=map.active_route[i];var b:Vector2=map.active_route[i+1]
  if (a.distance_to(old_a)<.4 and b.distance_to(old_b)<.4) or (b.distance_to(old_a)<.4 and a.distance_to(old_b)<.4):old_edge=true
 check(not old_edge,"Former actual cross-rail route edge absent")
 var fromp:=Vector3(-78.18475,9.104752,-296.71)
 var top:=Vector2(-75.55334,-299.0347)
 var to:=Vector3(top.x,r.height_at(top.x,top.y)+.8,top.y)
 var q:=PhysicsRayQueryParameters3D.create(fromp,to,2)
 var obstruction:Dictionary=g.get_world_3d().direct_space_state.intersect_ray(q)
 check(not obstruction.is_empty() and is_instance_valid(obstruction.get("collider")) and obstruction.collider.name=="StructuralRailAndPierColliders","Original solid protective rail unchanged")
 var crossing_hits:=0
 for i in range(map.active_route.size()-1):
  var a:Vector2=map.active_route[i];var b:Vector2=map.active_route[i+1]
  if a.distance_to(Vector2(end.x,end.z))>12. and b.distance_to(Vector2(end.x,end.z))>12.:continue
  var aa:=Vector3(a.x,r.height_at(a.x,a.y)+.8,a.y)
  var bb:=Vector3(b.x,r.height_at(b.x,b.y)+.8,b.y)
  var ray:=PhysicsRayQueryParameters3D.create(aa,bb,2)
  var hit:Dictionary=g.get_world_3d().direct_space_state.intersect_ray(ray)
  if not hit.is_empty() and is_instance_valid(hit.get("collider")) and hit.collider.name=="StructuralRailAndPierColliders":
   crossing_hits+=1;print("PORTAL94_RAIL_HIT ",a," to ",b)
 check(crossing_hits==0,"Real plotted route near rail end avoids solid railing")
 # The old south loop also crossed the giant cursed colossus rock.
 # Preserve both actual structures and validate the path south of them.
 var rock_hits:=0;var maxgrade:=0.
 for i in range(map.active_route.size()-1):
  var a:Vector2=map.active_route[i];var b:Vector2=map.active_route[i+1]
  if a.x<-76. or a.x>99. or a.y>-280.:continue
  var aa:=Vector3(a.x,r.height_at(a.x,a.y),a.y)
  var bb:=Vector3(b.x,r.height_at(b.x,b.y),b.y)
  maxgrade=maxf(maxgrade,absf(aa.y-bb.y)/maxf(.01,a.distance_to(b)))
  var ray:=PhysicsRayQueryParameters3D.create(aa+Vector3.UP*.8,bb+Vector3.UP*.8,2)
  var hit:Dictionary=g.get_world_3d().direct_space_state.intersect_ray(ray)
  if not hit.is_empty() and is_instance_valid(hit.get("collider")) and str(hit.collider.name).begins_with("CursedPinnacleRock"):
   rock_hits+=1;print("PORTAL94_ROCK_HIT ",a," to ",b)
 check(rock_hits==0,"Actual southern road avoids both original solid colossus pinnacles")
 print("PORTAL94_SOUTH_GRADE ",maxgrade)
 print("PORTAL94_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
