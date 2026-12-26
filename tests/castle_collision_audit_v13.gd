extends SceneTree
var failures:=0
var g:Node3D
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 print(("AUDIT_PASS " if ok else "AUDIT_FAIL ")+label)
 if not ok:failures+=1
func frames(n:int):
 for i in range(n):await physics_frame
func key(code:int,down:bool):
 var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down;Input.parse_input_event(e);Input.flush_buffered_events()
func face(dir:Vector3):
 g.camera_yaw=atan2(-dir.x,-dir.z);g.smooth_yaw=g.camera_yaw
func walk_route(route:Array)->bool:
 var jumps:=0
 var old:Vector3=g.player_body.position
 var levels:Array[float]=[]
 var max_step:float=0.
 key(KEY_CTRL,true);key(KEY_W,true)
 var success:=true
 for i in range(route.size()):
  var target:Vector3=route[i]
  var reached:=false
  for tick in range(220):
   var p:Vector3=g.player_body.position
   var direction:=Vector3(target.x-p.x,0,target.z-p.z)
   if direction.length()<.38:
    reached=true;levels.append(p.y);break
   face(direction)
   await physics_frame
   p=g.player_body.position
   max_step=maxf(max_step,p.distance_to(old))
   if p.distance_to(old)>1.:jumps+=1
   old=p
  if not reached:
   print("AUDIT_STALL ",i," target=",target," actual=",g.player_body.position);success=false;break
 key(KEY_W,false);key(KEY_CTRL,false);await frames(6)
 print("AUDIT_ROUTE levels=",levels," max_step=",max_step," jumps=",jumps)
 return success and jumps==0
func run():
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(5);g.start_game(true,false);await frames(12)
 var c:Node3D=g.castle
 var route:Array=c.walk_route()
 g._teleport(route[0]);await frames(6)
 var start:Vector3=g.player_body.position
 check(await walk_route(route.slice(1)) and g.player_body.position.distance_to(c.boss_point())<.9,"Continuous physical courtyard door, Grand Hall, staircase ascent and throne passage (no teleport within route)")
 check(g.grounded and g.player_body.position.y-start.y>4.5,"Staircase supports 5m physical elevation")
 # Try to walk straight through the sealed back wall, in the existing physical gallery.
 var from:Vector3=g.player_body.position
 face(Vector3(0,0,-1));key(KEY_W,true);key(KEY_CTRL,true);await frames(100);key(KEY_W,false);key(KEY_CTRL,false);await frames(6)
 var back:Vector3=g.player_body.position
 var rear_z:float=c._world(Vector3(0,0,c.Z_REAR)).z
 check(back.z>rear_z+.20 and c.contains_point(back) and g.grounded,"Rear wall blocks real player sprint; no fake exit or cliff clipping")
 route.reverse()
 check(await walk_route(route) and g.player_body.position.distance_to(start)<1.0 and g.grounded,"Continuous physical stair descent and walk out original doorway")
 # Player natural walk measured clear outdoor road on actual input.
 var z:float=95.;var p:=Vector3(g.realm.path_x(z),g.realm.road_y(z),z)
 g._teleport(p);await frames(8)
 face(Vector3(0,0,1));key(KEY_W,true);await frames(20)
 var p0:Vector3=g.player_body.position
 await frames(60);var p1:Vector3=g.player_body.position
 key(KEY_W,false);await frames(5)
 var pace:float=Vector2(p1.x-p0.x,p1.z-p0.z).length()
 print("AUDIT_PACE ",pace," m/s")
 check(pace>1.5 and pace<2.25,"Actual default unmounted normal walking speed is natural ~1.85m/s")
 var shop:Node3D=g.realm.find_child("SolidShopOrProp",true,false)
 check(shop is StaticBody3D and (shop.collision_layer & 1)!=0,"Shop has actual player-layer static collision")
 if shop is StaticBody3D:
  var center:Vector3=shop.global_position
  var side:float=1.0 if center.x>g.realm.path_x(center.z) else -1.0
  var approach:=Vector3(center.x-side*2.65,g.realm.height_at(center.x-side*2.65,center.z)+.07,center.z)
  g._teleport(approach);await frames(5)
  var before:Vector3=g.player_body.position
  var col:KinematicCollision3D=g.player_body.move_and_collide(Vector3(side*4.,0,0))
  check(col!=null and absf(g.player_body.position.x-before.x)<3.5,"Player capsule physical sweep cannot pass through shop wall")
 var camp:Node3D=g.bonfires[1]
 g._teleport(camp.seats[0]);await frames(8)
 g.action("talk");await frames(30)
 check(g.resting and g.hero.rig.current_state=="rest","Existing approach bonfire TALK adopts real seated animation")
 key(KEY_W,true);await frames(12);key(KEY_W,false)
 check(not g.resting and g.hero.rig.current_state!="rest","Movement naturally stands up and releases seat")
 print("AUDIT_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
