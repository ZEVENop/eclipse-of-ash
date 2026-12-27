extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("ROAD93_PASS " if ok else "ROAD93_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(4);g.set_physics_process(false)
 var realm:Node3D=g.realm
 var z:float=-96.;var x:float=realm.path_x(z)
 var paths:Array=realm.map_paths()
 for side in [-1.,1.]:
  var line:PackedVector2Array
  for raw in paths:
   var p:=PackedVector2Array(raw)
   if p.size()==45 and p[0].distance_to(Vector2(x,z))<.01 and p[-1].distance_to(Vector2(x+side*22.,z))<.01:line=p;break
  check(line.size()==45,"Actual authored forest entrance track registered, side "+str(side))
  if line.is_empty():continue
  var legal:=true;var maxgrade:=0.;var prev:=Vector3(line[0].x,realm.height_at(line[0].x,line[0].y),line[0].y)
  for v in line:
   var p:=Vector3(v.x,realm.height_at(v.x,v.y),v.y)
   legal=legal and realm.legal_position(p) and not is_finite(realm.water_surface_at(p.x,p.z))
   if p.distance_to(prev)>.001:maxgrade=maxf(maxgrade,absf(p.y-prev.y)/maxf(.01,Vector2(p.x-prev.x,p.z-prev.z).length()))
   prev=p
  var a:=Vector3(line[0].x,realm.height_at(line[0].x,z)+.9,z)
  var b:=Vector3(line[-1].x,realm.height_at(line[-1].x,z)+.9,z)
  var q:=PhysicsRayQueryParameters3D.create(a,b,2)
  check(legal and maxgrade<.5 and g.get_world_3d().direct_space_state.intersect_ray(q).is_empty(),"Physical dry traversable terrain, no solid obstacle, max grade %.3f"%maxgrade)
 # Sample the actual physical terrain profile on the original authored
 # western branch. The old averaged slope could exceed horse floor angle.
 var branch:PackedVector2Array
 for raw in paths:
  var p:=PackedVector2Array(raw)
  if p.size()>80 and p[0].distance_to(Vector2(x-22.,z))<.01:branch=p;break
 check(not branch.is_empty(),"Original western road endpoints retained, den bypass authored")
 if not branch.is_empty():
  var maxg:=0.;var steep:=0
  for i in range(branch.size()-1):
   var a:Vector2=branch[i];var b:Vector2=branch[i+1]
   var steps:int=maxi(1,ceili(a.distance_to(b)/.45))
   var prev:=Vector3(a.x,realm.height_at(a.x,a.y),a.y)
   for j in range(1,steps+1):
    var v:=a.lerp(b,float(j)/steps)
    var p:=Vector3(v.x,realm.height_at(v.x,v.y),v.y)
    var grade:float=absf(p.y-prev.y)/maxf(.001,Vector2(p.x-prev.x,p.z-prev.z).length())
    maxg=maxf(maxg,grade)
    if grade>1.:
     steep+=1
     print("ROAD93_STEEP ",i," from ",prev," to ",p," grade ",grade," ravine ",realm.ravine_ratio(p.x,p.z))
    prev=p
  print("ROAD93_WEST_GRADE ",maxg," steep_samples ",steep)
  check(maxg<1.1 and steep<3,"Physical western road keeps bounded traversable slope")
 # Explicit solid-cave collision check around revised north-side bend.
 var solid_hits:=0
 if not branch.is_empty():
  for i in range(branch.size()-1):
   var a:Vector2=branch[i];var b:Vector2=branch[i+1]
   if a.x>-135. or a.x<-172.:continue
   for h in [.8,1.6]:
    var p:=Vector3(a.x,realm.height_at(a.x,a.y)+h,a.y)
    var q:=Vector3(b.x,realm.height_at(b.x,b.y)+h,b.y)
    var ray:=PhysicsRayQueryParameters3D.create(p,q,2)
    var hit:Dictionary=g.get_world_3d().direct_space_state.intersect_ray(ray)
    if not hit.is_empty():print("ROAD93_DEN_SOLID ",a," -> ",b," collider ",str(hit.get("collider")));solid_hits+=1
 check(solid_hits==0,"Actual north-side trail passes around solid Goblin Den instead of through it")
 var target:Vector3=g.arenas.boss_points()[0]
 g.ui.set_navigation(g.beacon.position,target,realm)
 check(g.ui.mini_map.path_connected and g.ui.full_map.path_connected and g.ui.full_map.active_route.size()>20,"Actual beacon to Warden GPS route connected")
 var route:PackedVector2Array=g.ui.full_map.active_route
 print("ROAD93_ROUTE points ",route.size()," distance ",g.ui.full_map.route_distance)
 var uses_crossing:=false
 for p in route:
  if absf(p.y-z)<2.0 and p.x<x-3. and p.x>x-22.5:uses_crossing=true
 check(uses_crossing,"Yellow route uses physical western entrance track")
 var app:Array=g.arenas.approach_points("marrow")
 check(not app.is_empty() and Vector2(app[-1].x,app[-1].z).distance_to(Vector2(target.x,target.z))<.1,"Exact original arena center and real gate approach retained")
 var near_gate:=false
 for p in route:
  if p.distance_to(Vector2(app[0].x,app[0].z))<4.2:near_gate=true
 check(near_gate,"GPS passes actual arena approach instead of crossing perimeter")
 check(g.beacon.position.z==-196. and g.realm.moon!=null and g.realm.sun!=null,"Original beacon and celestial objects retained")
 print("ROAD93_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
