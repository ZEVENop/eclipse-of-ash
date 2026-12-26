extends SceneTree
## Verify the actual mini map entry point, frozen world/controls, and HUD GPS
## after indexed touch input in the complete game scene.
var failures:=0
func _initialize()->void:call_deferred("run")
func verify(ok:bool,label:String)->void:
 print(("MAPGAME12_PASS " if ok else "MAPGAME12_FAIL ")+label)
 if not ok:failures+=1
func frames(n:int)->void:
 for i in range(n):await physics_frame
func touch(i:int,p:Vector2,down:bool)->void:
 var event:=InputEventScreenTouch.new()
 event.index=i;event.position=p;event.pressed=down
 Input.parse_input_event(event);Input.flush_buffered_events()
 await process_frame
func drag(i:int,from:Vector2,to:Vector2)->void:
 var event:=InputEventScreenDrag.new()
 event.index=i;event.position=to;event.relative=to-from
 Input.parse_input_event(event);Input.flush_buffered_events()
 await process_frame
func local_point(control:Control,p:Vector2)->Vector2:return control.get_global_transform_with_canvas()*p
func tap_on(control:Control,p:Vector2,i:int)->void:
 var actual:=local_point(control,p)
 await touch(i,actual,true);await touch(i,actual,false)
func run()->void:
 root.size=Vector2i(960,540)
 var game:Node3D=load("res://main.tscn").instantiate()
 root.add_child(game)
 await frames(6)
 if not game.has_method("start_game"):
  verify(false,"Main game script is loadable")
  quit(1);return
 game.start_game(false,false)
 await frames(22)
 var ui:CanvasLayer=game.ui
 var mini:Control=ui.mini_map
 var point:Vector2=mini.size*.5
 await tap_on(mini,point,0)
 verify(ui.modal=="map","Actual minimap touch opens full atlas")
 if ui.modal!="map":ui.open_overlay("map")
 await frames(3)
 var map:Control=ui.full_map
 verify(map.is_visible_in_tree() and map.graph==mini.graph and map.graph.get_point_count()>0,"Full map has shared real road graph")
 verify(map.hostile_positions.size()>0,"Active normal-mode battle publishes living spawn locations")
 verify(not ui.controls_layer.visible and ui.move_axis()==Vector2.ZERO,"Gameplay controls suppressed during map interaction")
 map._switch_page(2)
 await process_frame
 var before:Vector3=game.hero.position
 var yaw:float=game.camera_yaw
 var midpoint:Vector2=map._map_center()+Vector2(25,7)
 var anchor:Vector2=map._unproject(midpoint)
 var a:=local_point(map,midpoint-Vector2(30,0))
 var b:=local_point(map,midpoint+Vector2(30,0))
 var aa:=local_point(map,midpoint-Vector2(50,0))
 var bb:=local_point(map,midpoint+Vector2(50,0))
 var span:float=map._map_span()
 await touch(1,a,true);await touch(2,b,true)
 await drag(1,a,aa);await drag(2,b,bb)
 await touch(1,aa,false);await touch(2,bb,false)
 verify(absf(map._map_span()-span*.6)<.3 and map._unproject(midpoint).distance_to(anchor)<.3,"Full game pinch zoom anchors same kingdom coordinate")
 verify(not ui.has_waypoint() and before.distance_to(game.hero.position)<.01 and absf(game.camera_yaw-yaw)<.001,"Pinch neither sets route nor moves hero/camera")
 # Choose a real blank area with a road-snapped waypoint; avoid illustrated
 # pin hit boxes so this separately verifies a raw Creator coordinate.
 var hero_world:=Vector2(before.x,before.z)
 var tap_p:=Vector2.ZERO
 var goal:=Vector3.ZERO
 var raw:=Vector2.ZERO
 for offset in [Vector2(24,48),Vector2(-25,52),Vector2(55,-34),Vector2(-42,-35),Vector2(36,22),Vector2(-35,22)]:
  var at:Vector2=map.project(hero_world+offset)
  if not map._inside(at):continue
  var occupied:=false
  for hit in map.pin_hit_regions:
   if Rect2(hit.rect).has_point(at):occupied=true;break
  if occupied:continue
  var candidate:Vector3=map.waypoint_at(at)
  if candidate.distance_to(before)<6.0 or candidate.distance_to(before)>84.0:continue
  tap_p=at;goal=candidate;raw=map._unproject(at);break
 verify(tap_p!=Vector2.ZERO,"Nearby real blank tap can resolve to a road destination")
 if tap_p!=Vector2.ZERO:
  await tap_on(map,tap_p,3)
  verify(ui.has_waypoint() and ui.get_waypoint().distance_to(goal)<.02,"Touch selection updates the actual HUD waypoint")
  verify(mini.path_connected and mini.active_route.size()>1 and ui.map_destination_label.text.contains("VIA ROAD"),"Minimap and HUD expose real road GPS path")
  if game.creator_build:
   var raw_expected:=Vector3(raw.x,game.realm.height_at(raw.x,raw.y),raw.y)
   verify(ui.get_creator_warp_target().distance_to(raw_expected)<.2 and ui.creator_warp_button.visible,"Creator's raw target remains separate and explicit")
  else:
   verify(not ui.creator_warp_button.visible,"Ordinary player cannot see Creator warp action")
  ui.close_overlay()
  await frames(18)
  verify(game.hero.position.distance_to(before)<.5 and game.navigation_marker.position.distance_to(goal)<.02 and game.navigation_marker.visible,"Closing map activates guidance beam, not teleport")
 game.queue_free();await process_frame
 print("MAPGAME12_RESULT ",failures)
 quit(failures)
