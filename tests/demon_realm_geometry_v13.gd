extends SceneTree
const Region=preload("res://world/demon_realm_v13.gd")
const Map=preload("res://ui/kingdom_map.gd")
var failures:=0
class StubRealm extends Node3D:
 var district_paths:Array=[]
 var map_pins:Array=[]
 func height_at(_x:float,_z:float)->float:return 0
 func castle_bypass_route()->Array:
  return [Vector3(0,0,-201),Vector3(12,0,-205),Vector3(40,0,-265)]
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("DEMON_GEOM_PASS " if ok else "DEMON_GEOM_FAIL ")+label)
 if not ok:failures+=1
func run()->void:
 var realm:=StubRealm.new();root.add_child(realm)
 var demon:=Region.new();root.add_child(demon);demon.build(realm);demon.set_active(true)
 await physics_frame;await physics_frame
 check(demon.entry_world==Vector3(40,0,-265) and realm.map_pins.size()==1 and realm.district_paths.size()==1,"Surface portal registers real rear route and map marker")
 check(demon.entry_point().distance_to(demon.boss_point())>100 and demon.safe_zone(demon.entry_point()) and not demon.safe_zone(demon.boss_point()),"Bounded entrance sanctuary distinct from arena")
 var legal:=true
 for p in demon.spawn_points():legal=legal and demon.legal_position(p) and not demon.safe_zone(p)
 check(demon.spawn_points().size()==16 and legal,"Sixteen actual legal spawn locations outside sanctuary")
 var solid:=true
 for z in [22.0,-15.0]:
  for x in [-35.0,0.0,35.0]:
   var q:Vector3=demon._p(x,z)
   var ray:=PhysicsRayQueryParameters3D.create(q+Vector3.UP*3,q-Vector3.UP*3,4)
   var hit:=root.world_3d.direct_space_state.intersect_ray(ray)
   solid=solid and not hit.is_empty() and absf(hit.position.y-140.0)<.03 and demon.legal_position(q)
 check(solid,"All six stone bridges have physical layer-4 floor and legal route")
 check(not demon.legal_position(demon._p(10,22)) and not demon.legal_position(demon._p(10,-15)) and not demon.legal_position(demon._p(75,0)),"Lava fissures and far edges reject unsafe movement")
 var map:Control=Map.new();map.compact=false;root.add_child(map);map.size=Vector2(616,405)
 map.set_route(demon.boss_point(),demon.return_point(),demon)
 check(map.is_pocket_map and map.realm_center==demon.map_center_world() and map.extent==70.0,"Local atlas uses pocket coordinates, not 9600m surface texture")
 check(map.path_connected and map.active_route.size()>1 and map.route_distance>100 and map.route_distance<160,"Real yellow GPS graph connects boss to return portal")
 var legal_route:=true
 for v in map.active_route:legal_route=legal_route and demon.legal_position(Vector3(v.x,140,v.y))
 check(legal_route,"GPS points stay on valid bridge routes")
 var tap:Vector3=map.waypoint_at(map.project(Vector2(demon.return_point().x,demon.return_point().z)))
 check(tap.distance_to(demon.return_point())<3.0,"Return marker tap maps to the actual physical return portal")
 if DisplayServer.get_name()!="headless":
  var cam:=Camera3D.new();root.add_child(cam);cam.environment=demon.environment;cam.current=true
  cam.position=demon._p(0,54,3.2);cam.look_at(demon._p(0,-25,3.0));map.hide()
  await process_frame;await process_frame;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("res://QA/v12/demon-realm-view.png")
  cam.position=demon._p(7,30,5.0);cam.look_at(demon._p(0,-35,5.5))
  await process_frame;await process_frame;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("res://QA/v12/demon-realm-lava-city.png")
  cam.position=demon._p(0,-25,3.6);cam.look_at(demon._p(0,-46,7.5))
  await process_frame;await process_frame;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("res://QA/v12/demon-realm-citadel.png")
  map.show();root.disable_3d=true;await process_frame;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("res://QA/v12/demon-realm-atlas.png")
 print("DEMON_GEOM_RESULT ",failures)
 quit(failures)
