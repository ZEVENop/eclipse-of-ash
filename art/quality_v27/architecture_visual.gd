extends SceneTree
func _initialize()->void:call_deferred("run")
func frames(n:int)->void:
 for i in n:await process_frame
func aim(g:Node3D,target:Vector3)->void:
 var delta:Vector3=target-(g.hero.position+Vector3.UP*1.6)
 g.camera_yaw=atan2(-delta.x,-delta.z);g.smooth_yaw=g.camera_yaw
 g.pitch=clampf(atan2(delta.y,Vector2(delta.x,delta.z).length()),-.8,.95);g.smooth_pitch=g.pitch
 g.camera_safe_length=3.15;g.hero.rotation.y=g.camera_yaw;g._update_camera(1.0)
func save_shot(g:Node3D,name_:String)->void:
 await frames(10)
 print("ARCH27_METRIC ",name_," pos=",g.hero.position," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("ARCH27_OUT")+"/"+name_+".png")
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.start_game(false,false);await frames(4);g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(20.5)
 g.set_physics_process(false)
 var z:float=-160.;g._teleport(Vector3(g.realm.path_x(z),g.realm.road_y(z),z),true)
 var lamp:Vector3=g.realm._ascent_edge(-163.,1.)+Vector3.UP*3.16
 aim(g,lamp);await save_shot(g,"ascent_lamp")
 var gate:Dictionary=g.sky_waygates.gates[0]
 g._teleport(gate.ground,true);await frames(5);g.action("talk");await frames(6)
 if not g.sky_waygates.is_visiting():print("ARCH27_FAIL gate interaction");quit(1);return
 var castle:Node3D=gate.castle
 var near:Vector3=castle.to_global(Vector3(0,.1,4.))
 g._teleport(near,true);await frames(5)
 if g.hero.position.distance_to(near)>1.5:print("ARCH27_FAIL nave positioning ",g.hero.position," wanted ",near);quit(1);return
 aim(g,castle.to_global(Vector3(0,5.6,-11.5)));await save_shot(g,"citadel_nave")
 aim(g,castle.to_global(Vector3(7.6,4.1,-4.6)));await save_shot(g,"citadel_wall")
 print("ARCH27_RESULT 0");g.queue_free();await process_frame;quit()
