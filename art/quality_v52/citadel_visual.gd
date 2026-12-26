extends SceneTree
# Actual normal Player realm, same camera positions for baseline and candidate.
func _initialize():call_deferred("run")
func frames(n:int)->void:
 for i in range(n):await process_frame
func snap(n:String)->void:
 RenderingServer.render_loop_enabled=true
 await frames(2);await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image();img.save_png(OS.get_environment("CITADEL52_OUT")+"/"+n+".png")
 print("CITADEL52_VIS ",n," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
 RenderingServer.render_loop_enabled=false
func run():
 RenderingServer.render_loop_enabled=false
 root.size=Vector2i(1280,720)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(3)
 g.start_game(false,false);await frames(3);g.set_physics_process(false);g.ui.hide()
 g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(23.)
 var retro:Node3D=g.realm.retro_world
 if retro.has_method("update_castle_lighting"):retro.update_castle_lighting(1.)
 var cam:=Camera3D.new();root.add_child(cam);cam.environment=g.camera.environment;cam.fov=48.;cam.far=800.;cam.make_current()
 var castle:Node3D=retro.floaters[0].node
 var focus:Vector3=castle.global_position+Vector3(0,7,0)
 cam.position=focus+Vector3(31,-9,75);cam.look_at(focus,Vector3.UP)
 g.realm.update_realm(.25,cam.global_position);await snap("sky_castle_night")
 var pos:Vector3=g.realm.keep_node.global_position
 focus=pos+Vector3(0,18,-9)
 cam.position=focus+Vector3(25,4,54);cam.look_at(focus,Vector3.UP)
 g.realm.update_realm(.25,cam.global_position);await snap("keep_night")
 g.realm.set_time_of_day(15.)
 if retro.has_method("update_castle_lighting"):retro.update_castle_lighting(0.)
 focus=castle.global_position+Vector3(0,7,0);cam.position=focus+Vector3(31,-9,75);cam.look_at(focus,Vector3.UP)
 g.realm.update_realm(.25,cam.global_position);await snap("sky_castle_day")
 print("CITADEL52_VIS_RESULT 0");quit()
