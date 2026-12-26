extends SceneTree
## Same real route and geometry before/after reference shader refinement.
var realm:Node3D
var cam:Camera3D
func _initialize():call_deferred("run")
func shot(label:String,hour:float,p:Vector3,target:Vector3):
 realm.day_night.set_hour(hour)
 cam.global_position=p;cam.look_at(target)
 realm.update_realm(.30,p)
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://QA/v14/"+label+".png")
 print("REFERENCE_MATERIAL_CAPTURE ",label," daylight=",realm.day_night.daylight)
func run():
 root.size=Vector2i(1280,720)
 realm=load("res://world/realm.gd").new();root.add_child(realm)
 realm.quality="medium";realm.build()
 cam=Camera3D.new();cam.near=.08;cam.far=650;cam.fov=70.;root.add_child(cam);cam.current=true
 realm.set_quality("medium")
 var z:float=-61.
 var x:float=realm.path_x(z)
 var bridge_camera:=Vector3(x+.65,2.9,-55.8)
 var bridge_target:=Vector3(x-.75,.45,-68.)
 await shot("09_Refined_Heliac_cobbles_day",10.5,bridge_camera,bridge_target)
 await shot("10_Refined_Heliac_cobbles_night",23.0,bridge_camera,bridge_target)
 var river_camera:=Vector3(x+.65,4.8,-56.8)
 var river_target:=Vector3(-56.,-5.,-63.)
 await shot("11_Refined_Heliac_river_day",10.5,river_camera,river_target)
 await shot("12_Refined_Heliac_river_night",23.0,river_camera,river_target)
 var route:Array[Vector3]=realm.castle_bypass_route()
 var at:Vector3=route[23]
 var p:Vector3=at+Vector3(0.,2.5,2.)
 var target:Vector3=route[33]
 await shot("13_Refined_Obsidian_descent_day",10.5,p,target)
 await shot("14_Refined_Obsidian_descent_night",23.0,p,target)
 print("REFERENCE_MATERIAL_RENDER_RESULT 0")
 quit()
