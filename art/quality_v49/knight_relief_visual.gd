extends SceneTree
var g:Node3D
var camera:Camera3D
func _initialize():call_deferred("run")
func frames(n:int)->void:
 for i in range(n):await process_frame
func snap(n:String)->void:
 await frames(2);await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("RELIEF_OUT")+"/"+n+".png")
 print("RELIEF49_VIS ",n," draw=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
func run()->void:
 root.size=Vector2i(960,540)
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(3);g.start_game(false,false);await frames(3);g.set_physics_process(false)
 g._select_class("swordsman");await frames(2)
 g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(11.8)
 var z:float=-160.;var x:float=g.realm.path_x(z);var site:=Vector3(x,g.realm.road_y(z),z)
 g._teleport(site,true);await physics_frame
 var h:Node3D=g.hero;h.rotation.y=0.;g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=-.09;g.smooth_pitch=-.09
 h.sword_sheathed=false;h._update_weapon_visibility(false)
 h.rig.release_action();h.rig.play_state("idle",0.,0.,true);h.rig.player.advance(.15);h.rig.player.pause()
 var body:MeshInstance3D=h.visual.find_child("ForgedHeroBody",true,false)
 print("RELIEF49_BODY surfaces=",body.mesh.get_surface_count())
 for s in body.mesh.get_surface_count():
  var m:Material=body.get_active_material(s)
  var a:Array=body.mesh.surface_get_arrays(s)
  print("RELIEF49_SURFACE ",s," ",m.resource_name," vertices=",a[Mesh.ARRAY_VERTEX].size()," tris=",a[Mesh.ARRAY_INDEX].size()/3)
 camera=Camera3D.new();root.add_child(camera);camera.environment=g.camera.environment;camera.fov=34.;camera.far=1200.
 var focus:=site+Vector3.UP*1.28
 camera.position=focus+Vector3(.16,.07,-1.55);camera.look_at(focus,Vector3.UP);camera.make_current()
 await snap("front_idle")
 camera.position=focus+Vector3(.60,.11,-1.45);camera.look_at(focus,Vector3.UP)
 await snap("oblique_idle")
 # Actual native walk pose (not an unskinned display).
 h.rig.player.play();h.rig.release_action();h.rig.play_state("walk",1.,0.,true);h.rig.player.advance(.30);h.rig.player.pause()
 await snap("walk_pose")
 print("RELIEF49_VIS_RESULT 0")
 g.queue_free();camera.queue_free();await process_frame;quit()
