extends SceneTree
func _initialize()->void:call_deferred("run")
func frames(n:int)->void:
 for i in range(n):await process_frame
func capture(g:Node3D,label:String,q:Vector3,yaw:float,pitch_:float)->void:
 q.y=g.realm.height_at(q.x,q.z);g._teleport(q,true)
 g.camera_yaw=yaw;g.smooth_yaw=yaw;g.pitch=pitch_;g.smooth_pitch=pitch_;g.hero.rotation.y=yaw;g.camera_safe_length=3.15
 g.set_physics_process(true)
 for i in range(5):await physics_frame
 g.set_physics_process(false)
 for i in 32:g.realm.expanse.microdetail.tick(g.hero.position)
 g.realm.terrain_fill.update_visibility(g.hero.position)
 g._update_camera(1.)
 await frames(4);await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("TREE31_OUT")+"/"+label+".png")
 print("TREE31 ",label," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," pos=",g.hero.position)
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.start_game(false,false);await frames(4);g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(15.5)
 await capture(g,"forest",Vector3(g.realm.path_x(-86.),0,-86.),.26,-.08)
 await capture(g,"elder",Vector3(-11.0,0,150.0),.30,-.06)
 await capture(g,"elder_wide",Vector3(-5.0,0,164.0),.36,.09)
 await capture(g,"central_woodland",Vector3(18,0,48),-.32,.03)
 await capture(g,"graveland",Vector3(-3354,0,-1321),PI*.5,-.20)
 g.realm.set_time_of_day(20.5)
 await capture(g,"forest_night",Vector3(g.realm.path_x(-86.),0,-86.),.26,-.08)
 print("TREE31_VIS_RESULT 0");g.queue_free();await process_frame;quit()
