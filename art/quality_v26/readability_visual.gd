extends SceneTree
func _initialize()->void:call_deferred("run")
func frames(n:int)->void:
 for i in n:await process_frame
func sample(g:Node3D,name_:String,hero_class:String,hour:float)->void:
 g._select_class(hero_class);await frames(6)
 g.realm.set_time_of_day(hour)
 var z:float=-30.;var x:float=g.realm.path_x(z)+17.
 g._teleport(Vector3(x,g.realm.height_at(x,z),z),true)
 g.hero.rotation.y=PI;g.first_person=false;g.lock_target=null;g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=-.11;g.smooth_pitch=-.11;g.camera_safe_length=3.15
 g._update_camera(1.0);await frames(8)
 print("READABLE26_METRIC ",name_," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)," ambient=",g.realm.atmosphere.ambient_light_energy)
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("READABLE26_OUT")+"/"+name_+".png")
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.start_game(false,false);await frames(3);g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false)
 g.set_physics_process(false)
 await sample(g,"night_knight","swordsman",20.5)
 await sample(g,"night_dwarf","dwarf",20.5)
 await sample(g,"day_knight","swordsman",13.0)
 print("READABLE26_RESULT 0");g.queue_free();await process_frame;quit()
