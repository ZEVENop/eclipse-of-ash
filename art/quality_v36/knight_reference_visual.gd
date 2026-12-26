extends SceneTree
func _initialize():call_deferred("run")
func frames(n:int)->void:
 for i in range(n):await process_frame
func snap(n:String)->void:
 await frames(2);await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("KNIGHT_VIS_OUT")+"/"+n+".png")
 print("KNIGHT36_VIS ",n," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(3)
 g.start_game(false,false);await frames(3);g.set_physics_process(false)
 g._select_class("swordsman");await frames(2)
 g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(21.3)
 var z:float=-160.;var x:float=g.realm.path_x(z)
 var site:=Vector3(x,g.realm.road_y(z),z);g._teleport(site,true);await physics_frame
 var h:Node3D=g.hero;h.rotation.y=0.;g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=-.09;g.smooth_pitch=-.09
 h.sword_sheathed=false;h._update_weapon_visibility(false)
 h.rig.release_action();h.rig.play_state("idle",0.,0.,true);h.rig.player.advance(.15);h.rig.player.pause()
 g._update_camera(1.);await snap("normal_player")
 var cam:=Camera3D.new();root.add_child(cam);cam.environment=g.camera.environment;cam.fov=42.;cam.far=1200.
 var focus:=site+Vector3.UP*.98
 cam.position=focus+Vector3(2.4,.25,-2.8);cam.look_at(focus,Vector3.UP);cam.make_current()
 await snap("front_armor")
 cam.position=focus+Vector3(1.1,.28,3.2);cam.look_at(focus,Vector3.UP)
 await snap("back_cape")
 g.camera.make_current();g.first_person=true;g._update_camera(1.);await snap("fpp_blade")
 g.first_person=false;g._update_camera(1.);h.rig.player.play()
 g.action("mount");await physics_frame
 if g.riding:
  g._physics_process(.016);await frames(2);g._update_camera(1.);await snap("mounted")
  cam.make_current()
  var rider_focus:Vector3=g.hero.position+Vector3.UP*1.7
  cam.position=rider_focus+Vector3(1.5,.8,4.6);cam.look_at(rider_focus,Vector3.UP);await snap("mounted_cape")
 print("KNIGHT36_VIS_RESULT 0 mounted=",g.riding," source=",h.visual.scene_file_path)
 g.queue_free();cam.queue_free();await process_frame;quit()
