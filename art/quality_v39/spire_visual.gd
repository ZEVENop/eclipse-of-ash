extends SceneTree
func _initialize():call_deferred("run")
func frames(n:int)->void:
 for i in n:await process_frame
func snap(n:String)->void:
 await frames(2);await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("SPIRE_VIS_OUT")+"/"+n+".png")
 print("SPIRE39_VIS ",n," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(3)
 g.start_game(false,false);await frames(3);g.set_physics_process(false)
 g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(21.3)
 var cam:=Camera3D.new();root.add_child(cam);cam.environment=g.camera.environment;cam.fov=48.;cam.far=800.;cam.make_current()
 var pos:Vector3=g.realm.keep_node.global_position
 var focus:=pos+Vector3(0,19,-9)
 cam.position=focus+Vector3(25,4,54);cam.look_at(focus,Vector3.UP)
 g.realm.update_realm(.25,cam.global_position);await snap("keep_night")
 var castle:Node3D=g.realm.retro_world.floaters[0].node
 focus=castle.global_position+Vector3(0,12,0)
 cam.position=focus+Vector3(28,4,58);cam.look_at(focus,Vector3.UP)
 g.realm.update_realm(.25,cam.global_position);await snap("sky_citadel_night")
 g.realm.set_time_of_day(15.0);await frames(2);await snap("sky_citadel_day")
 print("SPIRE39_VIS_RESULT 0");g.queue_free();cam.queue_free();await process_frame;quit()
