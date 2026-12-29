extends SceneTree
## Actual atlas graph, real original terrain/rocks and original player capsule.
## Controlled setup only; independent gameplay proof starts from an earned save.
var fails:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("EAST161_PASS " if ok else "EAST161_FAIL ")+msg)
 if not ok:fails+=1
func run():
 root.size=Vector2i(960,540)
 var capture_dir:=OS.get_environment("NPC_CAPTURE_DIR")
 var real_gl:=not capture_dir.is_empty()
 if real_gl:RenderingServer.render_loop_enabled=false
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(5)
 g._activate_demon_realm();await frames(5)
 var d:Node3D=g.demon_realm
 var a:Vector3=d._p(0,8);var b:Vector3=d._p(35,-27)
 g.ui.set_navigation(a,b,d)
 var map:Control=g.ui.full_map
 var route:PackedVector2Array=map.active_route
 print("EAST161_ROUTE ",route," count ",route.size()," distance ",map.route_distance)
 check(map.path_connected and route.size()>5,"Live atlas finds connected road to original Soul Reaper")
 var east_points:=0;var bad:=0;var old_blocked:=false
 var space:=g.get_world_3d().direct_space_state
 var q:=PhysicsRayQueryParameters3D.create(d._p(0,-29,.85),d._p(35,-29,.85),1,[g.player_body.get_rid()])
 var hit:Dictionary=space.intersect_ray(q)
 old_blocked=not hit.is_empty() and hit.collider==d.spire_physics
 check(old_blocked and d.spire_transforms.size()==138 and d.spire_faces==12420,"Original blocked crossroad, all 138 physical spires and 12420 triangles remain")
 for i in range(route.size()-1):
  var p:Vector2=route[i];var n:Vector2=route[i+1]
  var steps:=maxi(1,ceili(p.distance_to(n)/.25))
  for j in range(steps+1):
   var v:Vector2=p.lerp(n,float(j)/steps);var local:Vector2=v-d.CENTER
   if local.x<3. or local.x>32.:continue
   east_points+=1
   if absf(local.y+23.)>1.:bad+=1
   var shape:=PhysicsShapeQueryParameters3D.new()
   shape.shape=g.rider_capsule;shape.transform=Transform3D(Basis.IDENTITY,Vector3(v.x,140.875,v.y));shape.collision_mask=1
   shape.exclude=[g.player_body.get_rid()]
   for result:Dictionary in space.intersect_shape(shape,16):
    if result.collider==d.spire_physics:bad+=1
   if not d.legal_position(Vector3(v.x,140.,v.y)):bad+=1
 check(east_points>100 and bad==0,"Generated east path follows dry -23 corridor with real capsule clearance")
 g.ui.set_navigation(b,a,d)
 check(map.path_connected and map.active_route.size()>5,"Reverse route to refuge is connected")
 g.ui.set_navigation(d._p(-35,8),d._p(-35,-29),d)
 check(map.path_connected,"Original west lane remains connected")
 g.ui.set_navigation(d._p(0,-29),d.boss_point(),d)
 check(map.path_connected,"Original central citadel approach remains connected")
 g.ui.set_navigation(d.entry_point(),d.camp_point(),d)
 check(map.path_connected,"Original entry/refuge route remains connected")
 if real_gl:
  RenderingServer.render_loop_enabled=true;await process_frame;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png(capture_dir+"/00_original_start.png")
 print("EAST161_RESULT ",fails," east samples ",east_points," blocked ",bad)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(fails)
