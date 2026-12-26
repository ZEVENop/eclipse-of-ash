extends SceneTree
func _initialize():call_deferred("run")
func frames(n:int):
 for i in range(n):await physics_frame
func key(code:int,down:bool):
 var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down;Input.parse_input_event(e)
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g)
 await frames(5)
 g.start_game(true,false);await frames(6)
 var r:Node3D=g.realm
 var start:=Vector3(r.path_x(6),r.road_y(6),6)
 g._teleport(start);await frames(6)
 g.action("mount");await frames(6)
 key(KEY_W,true);key(KEY_CTRL,true)
 var last:Vector3=g.player_body.position
 var max_step:float=0
 for i in range(360):
  var p:Vector3=g.player_body.position
  var d:=Vector3(r.path_x(p.z-1.0)-p.x,0,-1)
  g.camera_yaw=atan2(-d.x,-d.z);g.smooth_yaw=g.camera_yaw
  await physics_frame
  max_step=maxf(max_step,g.player_body.position.distance_to(last));last=g.player_body.position
  if last.z< -40.0:break
 key(KEY_W,false);key(KEY_CTRL,false);await frames(3)
 var ok:bool=g.riding and g.player_body.position.z< -39.5 and max_step<.6 and g.fall_death_timer<=0.0
 print("ROAD_MOUNT_ROUTE ","PASS" if ok else "FAIL"," z=",g.player_body.position.z," max_step=",max_step," riding=",g.riding," stats=",r.road_visual_stats)
 quit(0 if ok else 1)
