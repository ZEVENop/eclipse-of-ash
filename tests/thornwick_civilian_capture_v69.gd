extends SceneTree
func _initialize():call_deferred("run")
func run()->void:
 RenderingServer.render_loop_enabled=false
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g)
 for i in range(8):await physics_frame
 g.start_game(false,false)
 for i in range(12):await physics_frame
 g.set_physics_process(false)
 var r:Node3D=g.realm
 r.set_quality("medium");r.day_night.set_cycle_enabled(false);r.set_time_of_day(14.)
 g.ui.hide()
 g._teleport(Vector3(r.path_x(-9.),r.road_y(-9.),-9.))
 for i in range(4):await physics_frame
 var c:=Camera3D.new();root.add_child(c);c.fov=55.;c.far=140.;c.make_current()
 c.global_position=Vector3(3.0,3.8,1.0);c.look_at(Vector3(-3.5,1.1,-15.))
 r.time=0.
 r.update_realm(.21,c.global_position)
 var out:=OS.get_environment("TOWN_CAPTURE_OUT")
 var updated:bool="central_villager_life" in r
 var people:Array=r.villagers
 for v in people:
  if updated and v.get("route",[]).size()>1:
   v.index=4;v.next=4+int(v.direction);v.wait=.2+.4*int(v.variant);v.pace_actual=0.
   v.node.position=v.route[4]
   var d:Vector3=v.route[int(v.next)]-v.node.position
   v.node.rotation.y=atan2(-d.x,-d.z)
 for frame in range(361):
  if frame%120==0:
   RenderingServer.render_loop_enabled=true
   for i in range(3):
    await process_frame;await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png(out+"/town_%02d.png"%(frame/30))
   RenderingServer.render_loop_enabled=false
   var positions:Array=[]
   for v in people:positions.append({"position":v.node.position,"animation":v.rig.current_state})
   print("TOWN69_CAPTURE time=",frame/30.," ",positions)
  if frame==360:break
  r.time+=1./30.
  if updated:r._update_ambient_props(1./30.)
  else:r._update_ambient_props()
  for v in people:
   if v.node.visible and v.rig.is_skeletal():v.rig.player.advance(1./30.)
 print("TOWN69_CAPTURE_RESULT 0")
 quit()
