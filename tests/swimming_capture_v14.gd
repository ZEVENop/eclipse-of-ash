extends SceneTree
func _initialize()->void:call_deferred("run")
func frames(n:int)->void:
 for i in range(n):await physics_frame
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g)
 await frames(5);g.start_game(true,false);await frames(12)
 var r:Node3D=g.realm
 r.day_night.set_hour(12.0)
 r.day_night.set_cycle_enabled(false)
 r.set_quality("low")
 # Visual staging at a point well inside the actual Moon Lake. Independent
 # swimming_v14 test proves entry/exit on the physical banks without teleport.
 var p:=Vector3(-50.,r.water_bed_at(-50.,132.) if r.has_method("water_bed_at") else r.height_at(-50.,132.),132.)
 g._teleport(p)
 g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=-.20;g.smooth_pitch=-.20
 await frames(90)
 g.ui.joystick.axis=Vector2(-1,0)
 await frames(75)
 RenderingServer.force_draw(false,0.0)
 RenderingServer.force_sync()
 root.get_texture().get_image().save_png("res://QA/v13/swimming-v14-side.png")
 print("SWIM_CAPTURE motion=",g.swimming," bones=",g.swimmer.bone_indices.size()," player=",g.player_body.position," surface=",g.swim_surface)
 g.ui.joystick.axis=Vector2.ZERO
 await frames(80)
 RenderingServer.force_draw(false,0.0)
 RenderingServer.force_sync()
 root.get_texture().get_image().save_png("res://QA/v13/swimming-v14-treading.png")
 print("SWIM_CAPTURE treading=",g.swimming," lean=",g.swimmer.lean)
 g.queue_free();await process_frame;quit(0)
