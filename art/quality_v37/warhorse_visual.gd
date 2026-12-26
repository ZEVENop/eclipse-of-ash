extends SceneTree
const Warhorse:=preload("res://core/knight_warhorse_v37.gd")
func _initialize():call_deferred("run")
func frames(n:int)->void:
 for i in n:await process_frame
func snap(n:String)->void:
 await frames(2);await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("HORSE_VIS_OUT")+"/"+n+".png")
 print("HORSE37_VIS ",n," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(3)
 g.start_game(false,false);await frames(3);g.set_physics_process(false)
 g._select_class("swordsman");await frames(2)
 g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(21.3)
 var z:float=-160.;var x:float=g.realm.path_x(z)
 var site:=Vector3(x,g.realm.road_y(z),z);g._teleport(site,true);await physics_frame
 g.hero.rotation.y=0.;g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=-.09;g.smooth_pitch=-.09
 g.action("mount");await physics_frame
 if not g.riding: print("HORSE37_VIS_FAIL no mount");quit(1);return
 g._physics_process(.016);await frames(2);g._update_camera(1.)
 g.horse.rig.player.pause();g.hero.rig.player.pause()
 var cam:=Camera3D.new();root.add_child(cam);cam.environment=g.camera.environment;cam.fov=42.;cam.far=1200.
 var focus:=site+Vector3.UP*1.45
 for active:bool in [false,true]:
  if not Warhorse.apply(g.horse,active):print("HORSE37_VIS_FAIL variant");quit(2);return
  var prefix:="after_" if active else "before_"
  g.camera.make_current();await snap(prefix+"player")
  cam.make_current()
  cam.position=focus+Vector3(4.8,.75,-3.2);cam.look_at(focus,Vector3.UP);await snap(prefix+"side")
  cam.position=focus+Vector3(1.4,.85,4.8);cam.look_at(focus,Vector3.UP);await snap(prefix+"rear")
 print("HORSE37_VIS_RESULT 0")
 g.queue_free();cam.queue_free();await process_frame;quit()
