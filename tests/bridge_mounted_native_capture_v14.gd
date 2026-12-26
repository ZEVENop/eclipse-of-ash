extends SceneTree
func _initialize():call_deferred("run")
func frames(n:int):
 for i in range(n):await physics_frame
func run():
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g)
 await frames(4);g.start_game(true,false);await frames(7)
 g.realm.day_night.set_hour(10.5)
 var z:float=-61.0
 var x:float=g.realm.path_x(z)
 var p:=Vector3(x,g.realm.road_y(z)+.10,z)
 g._teleport(p);await frames(6);g.action("mount");await frames(5)
 print("BRIDGE_MOUNT_CAPTURE actual_riding=",g.riding," grounded=",g.grounded," pos=",g.player_body.position)
 if not g.riding:quit(1);return
 g.hero.rotation.y=0
 g.message_timer=0.
 g.set_physics_process(false)
 var cam:=Camera3D.new();cam.fov=66.;cam.near=.08;cam.far=650.;root.add_child(cam);cam.current=true
 cam.position=Vector3(x+4.0,5.0,z+3.2)
 cam.look_at(Vector3(x-6.,-.8,z-1.2))
 g.realm.update_realm(.25,cam.position)
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://QA/v14/01_Heliac_mounted_river_view.png")
 print("BRIDGE_MOUNT_CAPTURE PASS")
 quit()
