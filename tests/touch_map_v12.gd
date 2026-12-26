extends SceneTree
## A real Window viewport receives indexed touch events at a map offset,
## rather than calling the pan/zoom functions directly.
const KingdomMap=preload("res://ui/kingdom_map.gd")
var map:Control
var failures:=0
var waypoints:Array[Vector3]=[]
var creator_points:Array[Vector3]=[]
var destinations:Array[String]=[]

class Roads extends Node:
 func world_extent()->float:return 4800.0
 func height_at(x:float,z:float)->float:return (x+z)*.01
 func path_x(_z:float)->float:return 0.0
 func legal_position(_p:Vector3)->bool:return true
 func map_paths()->Array:
  return [PackedVector2Array([Vector2(-800,0),Vector2(800,0)]),PackedVector2Array([Vector2(0,-800),Vector2(0,800)])]
 func get_map_pins()->Array:
  var result:Array=[]
  for i in range(12):result.append({"name":"Goblin Hostiles "+str(i),"x":-100.0+i*4.0,"z":-125.0,"poi":"monster"})
  result.append({"name":"Thornwick · Graveyard","x":60.0,"z":-30.0,"poi":"graveyard"})
  return result

class Hostile extends Node3D:
 var dead:=false
 var kind:="goblin"

func _initialize()->void:call_deferred("run")
func check(ok:bool,title:String)->void:
 print(("MAP12_PASS " if ok else "MAP12_FAIL ")+title)
 if not ok:failures+=1
func global_point(p:Vector2)->Vector2:return map.get_global_transform_with_canvas()*p
func touch(i:int,p:Vector2,down:bool,cancelled:bool=false)->void:
 var event:=InputEventScreenTouch.new()
 event.index=i;event.position=global_point(p);event.pressed=down;event.canceled=cancelled
 Input.parse_input_event(event);Input.flush_buffered_events()
 await process_frame
func drag(i:int,from:Vector2,to:Vector2)->void:
 var event:=InputEventScreenDrag.new()
 event.index=i;event.position=global_point(to);event.relative=global_point(to)-global_point(from)
 Input.parse_input_event(event);Input.flush_buffered_events()
 await process_frame
func tap(i:int,p:Vector2)->void:
 await touch(i,p,true);await touch(i,p,false)
func run()->void:
 root.size=Vector2i(960,540)
 var realm:=Roads.new();root.add_child(realm)
 map=KingdomMap.new();map.compact=false;map.position=Vector2(172,76);map.size=Vector2(616,405)
 root.add_child(map)
 map.waypoint_selected.connect(func(p:Vector3):waypoints.append(p))
 map.world_point_selected.connect(func(p:Vector3):creator_points.append(p))
 map.destination_selected.connect(func(p:Vector3,n:String):waypoints.append(p);destinations.append(n))
 map.set_route(Vector3.ZERO,Vector3(150,1.5,0),realm)
 map._switch_page(2)
 await process_frame
 await process_frame
 var center:Vector2=map._map_center()
 var start:=center+Vector2(22,-35)
 var start_world:Vector2=map._unproject(start)
 var moved:=start+Vector2(40,32)
 await touch(3,start,true)
 await drag(3,start,moved)
 await touch(3,moved,false)
 check(map.view_manually_controlled and map._unproject(moved).distance_to(start_world)<.1,"One finger pans the actual world transform")
 check(waypoints.is_empty() and creator_points.is_empty(),"Pan release does not set GPS/Creator target")
 check(map.project(start_world).distance_to(moved)<.1,"Relief, roads and pins share inverse projection")
 var zoom_before:float=map._map_span()
 var midpoint:=center+Vector2(15,10)
 var anchor:Vector2=map._unproject(midpoint)
 var a:=midpoint+Vector2(-30,0);var b:=midpoint+Vector2(30,0)
 var aa:=midpoint+Vector2(-60,0);var bb:=midpoint+Vector2(60,0)
 await touch(4,a,true);await touch(7,b,true)
 await drag(4,a,aa);await drag(7,b,bb)
 check(absf(map._map_span()-zoom_before*.5)<.2,"Two indexed fingers pinch to double scale")
 check(map._unproject(midpoint).distance_to(anchor)<.2,"Pinch preserves the off-center world anchor")
 await touch(4,aa,false)
 var bb2:=bb+Vector2(14,7)
 var surviving_anchor:Vector2=map._unproject(bb)
 await drag(7,bb,bb2)
 check(map._unproject(bb2).distance_to(surviving_anchor)<.2,"Remaining finger continues panning after pinch")
 await touch(7,bb2,false)
 check(waypoints.is_empty() and creator_points.is_empty(),"Neither finger release in a pinch selects anything")
 var middle_before:float=map._map_span()
 var c:=center+Vector2(10,15);a=c+Vector2(-70,0);b=c+Vector2(70,0)
 aa=c+Vector2(-35,0);bb=c+Vector2(35,0)
 await touch(1,a,true);await touch(2,b,true)
 await drag(1,a,aa);await drag(2,b,bb)
 await touch(1,aa,false);await touch(2,bb,false)
 check(absf(map._map_span()-middle_before*2.0)<.3,"Pinch inward zooms back out continuously")
 check(waypoints.is_empty(),"Pinch-in is never a waypoint tap")
 # Deliberate ordinary blank tap chooses a snapped road GPS target and
 # publishes the separate raw world point for the Creator button only.
 var p:Vector2=map.project(Vector2(55,70))
 var expected:Vector3=map.waypoint_at(p)
 await tap(8,p)
 check(waypoints.size()==1 and waypoints[0].distance_to(expected)<.01,"Ordinary touch selects the actual connected road target")
 check(creator_points.size()==1 and Vector2(creator_points[0].x,creator_points[0].z).distance_to(Vector2(55,70))<.2,"Creator point is separate from road GPS selection")
 var count:=waypoints.size()
 await touch(5,center,true);await drag(5,center,center+Vector2(40,0));await drag(5,center+Vector2(40,0),center);await touch(5,center,false)
 check(waypoints.size()==count,"Returning a dragged finger to start still cannot set GPS")
 await touch(5,center,true);await touch(5,center,false,true)
 check(waypoints.size()==count,"OS-canceled touch cannot set GPS")
 var side:Rect2=map._sidebar_rect();p=side.position+Vector2(45,100)
 await touch(6,p,true);await drag(6,p,p-Vector2(0,66));await touch(6,p-Vector2(0,66),false)
 check(map.sidebar_scroll>0 and waypoints.size()==count,"Hostile index scrolls without selecting a destination")
 # Canceled or lost touches are dropped on closing a map modal.
 await touch(1,center,true)
 map.hide();await process_frame
 map.show();await process_frame
 check(map.pointers.is_empty(),"Hidden/reopened modal discards previous pointer capture")
 var before:=waypoints.size()
 await touch(1,center,false)
 check(waypoints.size()==before,"The old release after modal reopen is ignored")
 var enemy:=Hostile.new();root.add_child(enemy);enemy.position=Vector3(19,0,25);enemy.hide()
 var killed:=Hostile.new();root.add_child(killed);killed.dead=true
 map.set_hostiles([enemy,killed])
 check(map.hostile_positions.size()==1 and map.hostile_positions[0]==Vector2(19,25),"Real living enemy location retained despite render culling; killed excluded")
 map._switch_page(2)
 await process_frame
 await tap(10,map.project(Vector2(19,25)))
 check(not destinations.is_empty() and destinations[-1]=="Active Goblin" and Vector2(waypoints[-1].x,waypoints[-1].z)==Vector2(19,25),"Touching a real hostile dot guides toward its actual position")
 map.set_hostiles([]);check(map.hostile_positions.is_empty(),"Peaceful mode has no live hostile dots")
 for pin in map.pins:
  if map._pin_kind(pin)=="graveyard":
   map.select_pin(pin)
   check(destinations[-1]=="Thornwick Graveyard" and Vector2(waypoints[-1].x,waypoints[-1].z)==Vector2(60,-30),"Graveyard has a distinct destination name and real GPS point")
   break
 # Return to the normal atlas shortcut without destroying map graph.
 map.set_overview(true)
 check(not map.view_manually_controlled and map._map_span()==9600.0 and map.graph.get_point_count()>0,"Recenter/realm resets viewport but preserves GPS graph")
 map.queue_free();realm.queue_free();await process_frame
 print("MAP12_RESULT ",failures)
 quit(failures)
