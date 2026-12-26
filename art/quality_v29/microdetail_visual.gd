extends SceneTree
## Native normal-Player rendering, same exact world, camera and light.
## Baseline is the existing scene with only new cosmetic batch hidden.
func _initialize()->void:call_deferred("run")
func frames(n:int)->void:
 for i in range(n):await process_frame
func sample(g:Node3D,n:String)->void:
 await frames(3);await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("MICRO29_OUT")+"/"+n+".png")
 print("MICRO29_VIS ",n," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," pos=",g.hero.position)
func inspect(g:Node3D,label:String,q:Vector3,yaw:float,pitch_:float)->void:
 q.y=g.realm.height_at(q.x,q.z);g._teleport(q,true)
 g.camera_yaw=yaw;g.smooth_yaw=yaw;g.pitch=pitch_;g.smooth_pitch=pitch_
 g.hero.rotation.y=yaw;g.camera_safe_length=3.15
 g.set_physics_process(true)
 for i in range(5):await physics_frame
 g.set_physics_process(false)
 var m:Node3D=g.realm.expanse.microdetail
 for i in 32:m.tick(g.hero.position)
 g._update_camera(1.)
 print("MICRO29_FIELD ",label," ",m.stats())
 m.hide();await sample(g,label+"_before");m.show();await sample(g,label+"_after")
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.start_game(false,false);await frames(4);g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(15.5)
 await inspect(g,"wilderness",Vector3(-470,0,-180),0.,-.25)
 var p:Vector3=Vector3(-3354,0,-1321);await inspect(g,"graveland",p,PI*.5,-.24)
 print("MICRO29_VIS_RESULT 0");g.queue_free();await process_frame;quit()
