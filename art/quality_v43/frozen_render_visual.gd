extends SceneTree
func _initialize():call_deferred("run")
func frames(n:int)->void:
 for i in n:await process_frame
func snap(n:String)->void:
 await frames(2);await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("FROZEN_VIS_OUT")+"/"+n+".png")
 print("FROZEN43_VIS ",n," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(3)
 g.start_game(false,false);await frames(3);g.set_physics_process(false)
 g.realm.mobile_scene=true;g.realm.set_quality("medium");g.realm.perf_30_hold=true
 g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(21.3)
 var cc:Node3D=g.cursed_colossi
 cc.visible=true
 var cam:=Camera3D.new();root.add_child(cam);cam.environment=g.camera.environment;cam.fov=54.;cam.far=600.;cam.make_current()
 var focus:Vector3=cc.view_center+Vector3.UP*32.
 cam.position=focus+Vector3(21.,30.,123.);cam.look_at(focus,Vector3.UP)
 g.realm.update_realm(.25,cam.global_position)
 for c in cc.colossi:cc._restore_frozen_render(c)
 await snap("original_pair")
 for c in cc.colossi:
  for m in c.frozen_render.sources:m.hide()
  c.frozen_render.node.show()
 await snap("batched_pair")
 var c:Dictionary=cc.colossi[0]
 var target:Vector3=c.actor.position+Vector3.UP*33.
 cam.position=target+Vector3(45.,14.,49.);cam.look_at(target,Vector3.UP)
 cc._restore_frozen_render(c);await snap("original_knight")
 for m in c.frozen_render.sources:m.hide()
 c.frozen_render.node.show();await snap("batched_knight")
 print("FROZEN43_VIS_RESULT 0");g.queue_free();cam.queue_free();await process_frame;quit()
