extends SceneTree
var failed:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in range(n):await physics_frame
func key(code:int,down:bool):
 var event:=InputEventKey.new();event.keycode=code;event.physical_keycode=code;event.pressed=down
 Input.parse_input_event(event)
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g)
 await frames(5);g.start_game(true,false);await frames(5)
 for name_ in ["Moonbridge Inner Pass","Hollowthorn Inner Pass"]:
  var index:int=g.realm.expanse.path_names.find(name_)
  if index<0:failed+=1;continue
  var path:PackedVector2Array=g.realm.expanse.paths[index]
  var start_i:=path.size()/2
  var start:=path[start_i]
  var start3:=Vector3(start.x,g.realm.height_at(start.x,start.y),start.y)
  if g.riding:g.action("mount")
  g._teleport(start3);await frames(8)
  g.action("mount");await frames(4)
  var next_i:=start_i+1
  var max_floor_error:=0.0
  var max_road_error:=0.0
  key(KEY_W,true)
  for i in range(300):
   var pos:Vector3=g.player_body.position
   var p:=Vector2(pos.x,pos.z)
   if p.distance_to(path[next_i])<1.0:next_i=mini(next_i+1,path.size()-1)
   var f:Vector2=(path[next_i]-p).normalized()
   g.camera_yaw=atan2(-f.x,-f.y);g.smooth_yaw=g.camera_yaw
   await physics_frame
   pos=g.player_body.position
   max_floor_error=maxf(max_floor_error,absf(pos.y-g._floor_y(pos)))
   max_road_error=maxf(max_road_error,g.realm.expanse._road_info(pos.x,pos.z).x)
  key(KEY_W,false);await frames(3)
  var end:Vector3=g.player_body.position
  var distance:=Vector2(end.x,end.z).distance_to(start)
  var ok:bool=g.riding and distance>30.0 and max_floor_error<0.6 and max_road_error<2.2
  print(("ROUTE_PASS " if ok else "ROUTE_FAIL ")+name_+" actual mounted travel %.2fm, max floor error %.2fm, road error %.2fm"%[float(distance),max_floor_error,max_road_error])
  if not ok:failed+=1
 g.queue_free();await process_frame
 print("ROUTE_RESULT ",failed);quit(failed)
