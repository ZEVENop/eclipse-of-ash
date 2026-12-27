extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("TRAFFIC100_PASS " if ok else "TRAFFIC100_FAIL ")+msg)
 if not ok:failures+=1
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(6)
 var t:Node3D=g.travelers;var r:Node3D=g.realm
 t.set_physics_process(false)
 var n:int=0;var left:int=0;var right:int=0;var min_lane:float=99.;var max_lane:float=0.;var rail_collisions:=0;var off_changed:=0;var hulls:=true
 var sp:=g.get_world_3d().direct_space_state
 for c in t.carts:
  hulls=hulls and is_instance_valid(c.horse.get_node_or_null("TrafficCollision")) and is_instance_valid(c.wagon.get_node_or_null("TrafficCollision"))
 # Current real caravan traffic crosses only a short portion of Heliac
 # at the north gate. Exercise both directions across the complete
 # actual authored bridge centerline as a controlled native lane case.
 var actual_crossings:int=0
 for c in t.carts:
  var d:float=0.
  while d<float(c.length):
   if t._point(c,d).distance_to(t._bridge_lane_point(c,d))>.1:actual_crossings+=1
   d+=1.
 var raw:=PackedVector2Array()
 for z in range(-32,-95,-2):
  raw.append(Vector2(r.path_x(z),z))
 var loop:PackedVector2Array=t._make_loop(raw)
 var lens:=PackedFloat32Array([0.])
 for i in range(1,loop.size()):lens.append(lens[-1]+loop[i-1].distance_to(loop[i]))
 var routes:Array=t.carts.duplicate();routes.append({"points":loop,"lens":lens,"length":lens[-1]})
 for c in routes:
  var dist:float=0.
  while dist<float(c.length):
   var original:Vector2=t._point(c,dist);var p:Vector2=t._bridge_lane_point(c,dist)
   if original.y>=r.HELIAC_NORTH or original.y<=r.HELIAC_SOUTH:
    if original.distance_to(p)>.00001:off_changed+=1
   if p.y>r.HELIAC_SOUTH+6. and p.y<r.HELIAC_NORTH-6. and absf(original.x-r.path_x(original.y))<=2.15:
    var dir:Vector2=t._point(c,dist+.4)-t._point(c,dist-.4)
    if absf(dir.y)>=absf(dir.x)*.7:
     n+=1;var d:float=p.x-r.path_x(p.y);min_lane=minf(min_lane,absf(d));max_lane=maxf(max_lane,absf(d))
     if d<0:left+=1
     else:right+=1
     var here:Vector3=t._at(c,dist);var forward:Vector3=t._at(c,dist+.66)-t._at(c,dist-.66)
     if forward.length_squared()>.001:
      var sh:=BoxShape3D.new();sh.size=Vector3(1.55,1.65,2.)
      var q:=PhysicsShapeQueryParameters3D.new();q.shape=sh;q.transform=Transform3D(Basis.looking_at(forward.normalized(),Vector3.UP),here+Vector3.UP*.93);q.collision_mask=2
      var hits:=sp.intersect_shape(q)
      for hit in hits:
       if str(hit.collider.name)=="StructuralRailAndPierColliders":
        rail_collisions+=1;print("TRAFFIC100_RAIL_HIT ",p," ",hit.collider)
   dist+=3.0
 print("TRAFFIC100_METRIC samples ",n," sides ",left,"/",right," lane ",min_lane," to ",max_lane," rail hits ",rail_collisions," off changes ",off_changed)
 check(actual_crossings>0 and n>=12 and left>0 and right>0,"Actual mapped cart crosses widened lane; full authored bridge controlled case verifies both directions")
 check(min_lane>=1.70 and max_lane<=1.74,"Actual 1.72m lane offsets leave 1.89m center corridor around real wagon hulls")
 check(rail_collisions==0,"Exact physical wagon hull samples clear original bridge rail")
 check(off_changed==0,"No route changes anywhere outside Heliac Bridge")
 check(hulls,"All physical cart and horse collision bodies retained")
 print("TRAFFIC100_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
