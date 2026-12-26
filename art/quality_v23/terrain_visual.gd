extends SceneTree
func _initialize()->void:call_deferred("run")
func frames(n:int)->void:
 for i in n:await process_frame
func sample(g:Node3D,name_:String,position:Vector3,hour:float,yaw:float,pitch_:float)->void:
 g.realm.set_time_of_day(hour);g._teleport(position,true)
 g.camera_yaw=yaw;g.smooth_yaw=yaw;g.pitch=pitch_;g.smooth_pitch=pitch_
 await frames(12)
 var start:=Time.get_ticks_usec();var times:Array[float]=[]
 for i in 16:
  await process_frame;var now:=Time.get_ticks_usec();times.append(float(now-start)/1000.);start=now
 times.sort();print("TERRAIN23_METRIC ",name_," p50=",times[8]," p95=",times[15]," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
 await RenderingServer.frame_post_draw
 var img:Image=root.get_texture().get_image();img.save_png(OS.get_environment("TERRAIN23_OUT")+"/"+name_+".png")
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.start_game(false,false);await frames(3);g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false)
 g.battle.invulnerability=9999.
 await sample(g,"lair",Vector3(-325.5,g.realm.height_at(-325.5,122),122),20.5,0.,-.25)
 await sample(g,"forest",Vector3(g.realm.path_x(-91.)+2.,g.realm.height_at(g.realm.path_x(-91.)+2.,-91.),-91.),15.5,0.,-.22)
 var q:=Vector3(-470,0,-180);q.y=g.realm.height_at(q.x,q.z)
 await sample(g,"wilderness",q,15.5,0.,-.22)
 print("TERRAIN23_RESULT 0");g.queue_free();await process_frame;quit()
