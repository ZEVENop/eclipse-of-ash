extends SceneTree
var realm:Node3D
var castle:Node3D
var cam:Camera3D
func _initialize():call_deferred("run")
func capture(label:String,local:Vector3,target:Vector3):
 cam.position=castle._world(local);cam.look_at(castle._world(target))
 realm.update_realm(.016,cam.position)
 castle.set_active(true)
 RenderingServer.render_loop_enabled=true
 for i in range(3):
  await process_frame
  await RenderingServer.frame_post_draw
 var im:=root.get_texture().get_image()
 im.save_png(ProjectSettings.globalize_path("res://QA/v12/"+label+".png"))
 print("CASTLE_CAPTURE ",label," ",im.get_size())
 RenderingServer.render_loop_enabled=false
func run():
 root.size=Vector2i(960,540);RenderingServer.render_loop_enabled=false
 realm=preload("res://world/realm.gd").new();root.add_child(realm);realm.build();realm.set_quality("medium")
 realm.day_night.set_cycle_enabled(false);realm.day_night.set_hour(16.0)
 castle=preload("res://world/obsidian_interior.gd").new();root.add_child(castle);castle.build(realm)
 cam=Camera3D.new();root.add_child(cam);cam.fov=70;cam.far=180;cam.make_current()
 await capture("obsidian-castle-door-v13",Vector3(0,2.8,19),Vector3(0,4.5,-1))
 await capture("obsidian-grand-hall-stair-v13",Vector3(0,2.7,-5),Vector3(0,3.2,-39))
 await capture("obsidian-throne-gallery-v13",Vector3(0,7.3,-50),Vector3(0,7.0,-67))
 quit()
