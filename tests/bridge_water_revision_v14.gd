extends SceneTree
var failures:=0
var g:Node3D
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("BRIDGE_V14_PASS " if ok else "BRIDGE_V14_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in range(n):await physics_frame
func key(code:int,down:bool):
 var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down
 Input.parse_input_event(e);Input.flush_buffered_events()
func traverse(points:Array[Vector3],mounted:bool)->bool:
 var reached:=0
 var start:Vector3=g.player_body.position
 var max_dist:=0.
 var failure:=false
 key(KEY_W,true)
 for j in range(1,points.size()):
  var target:Vector3=points[j]
  var ok:=false
  for tick in range(180):
   var p:Vector3=g.player_body.position
   var direction:=Vector3(target.x-p.x,0,target.z-p.z)
   if direction.length()<.60:
    reached+=1;ok=true;break
   g.camera_yaw=atan2(-direction.x,-direction.z);g.smooth_yaw=g.camera_yaw
   await physics_frame
   if not g.grounded and absf(g.player_body.position.y-target.y)>2.4:
    failure=true;break
  if not ok or failure:
   print("BRIDGE_ROUTE_STALL ",j," target ",target," at ",g.player_body.position," mounted ",mounted," grounded ",g.grounded)
   failure=true;break
  max_dist=maxf(max_dist,g.player_body.position.distance_to(start))
 key(KEY_W,false);await frames(8)
 print("BRIDGE_ROUTE_METRICS reached ",reached,"/",points.size()-1," mounted ",mounted," dist ",max_dist," at ",g.player_body.position)
 return not failure and reached==points.size()-1 and g.grounded
func deck_sample(r:Node3D,p:Vector3)->bool:
 var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.1,p-Vector3.UP*1.5,4)
 q.collide_with_bodies=true;q.collide_with_areas=false
 var hit:=g.get_world_3d().direct_space_state.intersect_ray(q)
 return not hit.is_empty() and absf(float(hit.position.y)-p.y)<.20
func run():
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(6)
 g.start_game(true,false);await frames(10)
 var r:Node3D=g.realm;var terrain:Node3D=r.terrain_fill;var bridge:Node3D=r.bridge_water_v14
 print("BRIDGE_STATS ",bridge.bridge_stats," wet_area ",bridge.wet_area," width ",bridge.river_length)
 check(bridge.wet_area>6500. and bridge.river_length>280.,"Ravine water no longer 70x18 short rectangle: more than 6,500 square metres of wet terrain and >280m span")
 var contin:=true
 for x in range(-148,149,4):
  var z:float=r.ravine_center(x)
  contin=contin and r.ravine_water_contains(x,z)
 check(contin,"Wet physical channel continuous across 296m along its centerline")
 var covered:=true
 var widths:Array[float]=[]
 for x in [-140.,-100.,-50.,0.,50.,100.,140.]:
  var z:float=r.ravine_center(x)
  var w:float=r.ravine_half_width(x)
  widths.append(w*2.)
  for sign_ in [-1.,1.]:
   var bank:float=r.water_bed_at(x,z+float(sign_)*w*1.34)
   if bank<r.HELIAC_RIVER_LEVEL-.10:print("BRIDGE_BANK_LOW ",x," ",sign_," ",bank)
   covered=covered and bank>r.HELIAC_RIVER_LEVEL-.10
 print("BRIDGE_RIVER_WIDTHS ",widths)
 check(covered,"Both riverbanks intersect terrain above water; outer surface boundaries buried")
 var hs:Dictionary=bridge.bridge_stats.HeliacBridge
 var cs:Dictionary=bridge.bridge_stats.CastleColossiDescent
 check(int(hs.rail_segments)==2*(int(hs.segments)-2) and int(hs.piers)>1 and int(hs.slabs)>120,"Heliac bridge has complete both-side colliding rail courses, supporting piers and individual slabs")
 check(int(cs.rail_segments)==2*(int(cs.segments)-5) and int(cs.piers)>5 and int(cs.slabs)>500,"Castle descent has continuous rail courses, real supports and galaxy paving")
 check(bridge.colossi_lookouts.size()==2 and g.cursed_colossi.colossi.size()==2,"Both endpoints approach the original two dueling Cursed Colossi")
 var path_found:=false;var pin_found:=false
 for path in r.map_paths():
  if path.size()>10 and Vector2(path[-1]).distance_to(Vector2(-82,-298))<2.:path_found=true
 for pin in r.map_pins:
  if str(pin.name)=="Cursed Demon Knight Approach":pin_found=true
 check(path_found and pin_found,"New physical route also wired into actual map GPS path and Cursed Colossi pin")
 var hel:Array[Vector3]=[]
 for i in range(13):
  var z:float=-45.0-float(i)*2.8
  hel.append(Vector3(r.path_x(z),r.road_y(z),z))
 var all_deck:=true
 for p in hel:all_deck=all_deck and deck_sample(r,p)
 check(all_deck,"Heliac actual GROUND-layer deck ray hits all sampled points, above real river")
 var route:Array[Vector3]=r.castle_bypass_route()
 var slope_ok:=true;all_deck=true
 for i in range(route.size()):
  if i%3==0:all_deck=all_deck and deck_sample(r,route[i])
  if i>0:
   var delta:Vector3=route[i]-route[i-1]
   slope_ok=slope_ok and absf(delta.y)/maxf(.01,Vector2(delta.x,delta.z).length())<.35
 check(all_deck and slope_ok,"Castle descent actual connected physical deck and natural grade (under 35%)")
 g._teleport(hel[0]+Vector3.UP*.08);await frames(10)
 check(await traverse(hel,false),"Player continuously walks full Heliac bridge without teleport/fall")
 g._teleport(hel[5]+Vector3.UP*.08);await frames(10)
 g.action("mount");await frames(6)
 check(g.riding,"Mounted horse uses real player-body mount on bridge")
 var before:Vector3=g.player_body.position
 var wall_hit:KinematicCollision3D=g.player_body.move_and_collide(Vector3(5.,0,0))
 check(wall_hit!=null and g.player_body.position.x-before.x<2.9,"Actual mounted hull collides with full Heliac rail before horse passes edge")
 g._teleport(hel[0]+Vector3.UP*.08);await frames(8)
 check(await traverse(hel,true),"Actual mounted horse traverses full Heliac deck")
 if g.riding:g.action("mount")
 var sparse:Array[Vector3]=[]
 for i in range(0,route.size(),2):sparse.append(route[i])
 if sparse[-1].distance_to(route[-1])>.1:sparse.append(route[-1])
 g._teleport(sparse[0]+Vector3.UP*.10);await frames(8)
 check(await traverse(sparse,false),"Player walks real castle exterior descending route to colossi approaches")
 g._teleport(sparse[0]+Vector3.UP*.10);await frames(10)
 g.action("mount");await frames(6)
 check(g.riding and await traverse(sparse,true),"Mounted horse traverses complete connected downhill route to colossi approaches")
 print("BRIDGE_V14_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
