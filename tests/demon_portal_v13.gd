extends SceneTree
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("DEMON_PORTAL_PASS " if ok else "DEMON_PORTAL_FAIL ")+label)
 if not ok:failures+=1
func frames(n:int)->void:
 for i in range(n):await physics_frame
func key(code:int,down:bool)->void:
 var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down
 Input.parse_input_event(e);Input.flush_buffered_events()
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g);await frames(5)
 if not g.has_method("start_game"):check(false,"Main script loads");quit(1);return
 g.start_game(false,false);await frames(20)
 var d:Node3D=g.demon_realm
 check(is_instance_valid(d) and not d.active and not d.pocket.visible and d.gate_surface.visible,"Surface portal visible; remote region dormant")
 var pin:Dictionary=d.surface_pin();g.ui.open_overlay("map");await frames(2)
 var map:Control=g.ui.full_map
 check(pin in map.pins and pin in map._encounter_pins(),"Actual surface atlas and hunt list contain portal marker")
 map.select_pin(pin);await frames(2)
 check(g.ui.has_waypoint() and g.ui.get_waypoint().distance_to(d.entry_world)<1.0 and g.ui.mini_map.path_connected,"Surface GPS selects actual portal and connected road route")
 g.ui.close_overlay()
 var start:Vector3=d.surface_approach
 start.y=g.realm.height_at(start.x,start.z)
 check(g.realm.legal_position(start) and g.realm.legal_position(d.entry_world),"Rear road approach and portal point are legal ground")
 g._teleport(start);g.battle.invulnerability=999.0;await frames(8)
 print("DEMON_APPROACH_START ",start," actual=",g.hero.position," goal=",d.entry_world," floor=",g._floor_y(g.hero.position))
 var dir:Vector3=d.entry_world-g.hero.position
 g.camera_yaw=atan2(-dir.x,-dir.z);g.smooth_yaw=g.camera_yaw
 key(KEY_W,true)
 for i in range(260):
  if d.near_surface(g.hero.position):break
  await physics_frame
 key(KEY_W,false);await frames(6)
 print("DEMON_APPROACH_END ",g.hero.position," distance=",g.hero.position.distance_to(d.entry_world)," grounded=",g.grounded," input=",g.input_axis())
 check(d.near_surface(g.hero.position),"Real CharacterBody walks to portal from rear road")
 if not d.near_surface(g.hero.position):g._teleport(d.entry_world);await frames(5)
 g.action("talk");await frames(12)
 check(d.active and d.pocket.visible and g.hero.position.distance_to(d.entry_point())<1.0,"Actual TALK enters Demon Realm on physical safe floor")
 check(g.grounded and absf(g._floor_y(g.hero.position)-140.0)<.03 and g.battle._safe(g.hero.position),"Portal sanctuary grounded and hostile-safe")
 check(g.camera.environment==d.environment and g.ui.mini_map.is_pocket_map and g.ui.mini_map.map_realm==d,"Demon atmosphere and independent minimap active")
 check(not g.ui.has_waypoint(),"Previous surface waypoint cleared for region story GPS")
 g.ui.open_overlay("map");await frames(4)
 var return_pin:Dictionary={}
 for row in g.ui.full_map.pins:
  if str(row.name)=="Return Portal":return_pin=row;break
 check(not return_pin.is_empty(),"Local atlas includes exact return marker")
 if not return_pin.is_empty():
  g.ui.full_map.select_pin(return_pin)
  check(g.ui.has_waypoint() and g.ui.get_waypoint().distance_to(d.return_point())<.04 and g.ui.mini_map.path_connected,"Return marker sets connected yellow route")
 g.ui.close_overlay()
 # Physical walk across first molten channel along real central stone bridge.
 g._teleport(d._p(0,27));await frames(6)
 g.battle.invulnerability=999.0
 g.camera_yaw=0.0;g.smooth_yaw=0.0
 key(KEY_W,true);key(KEY_CTRL,true)
 await frames(130)
 key(KEY_W,false);key(KEY_CTRL,false);await frames(4)
 check(g.hero.position.z<d.CENTER.y+19.2 and g.grounded and absf(g._floor_y(g.hero.position)-140.0)<.05,"CharacterBody crosses recessed lava via solid bridge")
 # Return portal actual TALK; no Creator warp used for the transition.
 g._teleport(d.entry_point());await frames(6)
 g.action("talk");await frames(45)
 print("DEMON_RETURN_END actual=",g.hero.position," expected=",d.surface_return," grounded=",g.grounded," active=",d.active," floor=",g._floor_y(g.hero.position))
 check(not d.active and not d.pocket.visible and g.hero.position.distance_to(d.surface_return)<1.0 and g.grounded,"Actual TALK returns safely to physical surface road")
 check(g.camera.environment!=d.environment and g.ui.mini_map.map_realm==g.realm and not g.ui.mini_map.is_pocket_map,"Original atmosphere and surface minimap restored")
 g.queue_free();await process_frame;await process_frame
 print("DEMON_PORTAL_RESULT ",failures)
 quit(failures)
