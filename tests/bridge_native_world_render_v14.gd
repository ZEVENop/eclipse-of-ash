extends SceneTree
var realm:Node3D
var cam:Camera3D
func _initialize():call_deferred("run")
func shot(name_:String,p:Vector3,target:Vector3):
 cam.global_position=p;cam.look_at(target)
 realm.update_realm(.3,p)
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://QA/v14/"+name_+".png")
 print("BRIDGE_WORLD_CAPTURE ",name_)
func run():
 root.size=Vector2i(960,540)
 realm=load("res://world/realm.gd").new();root.add_child(realm)
 realm.quality="medium"
 realm.build()
 print("BRIDGE_WORLD_REAL_REALM_READY")
 cam=Camera3D.new();root.add_child(cam);cam.current=true;cam.far=650;cam.near=.08
 realm.day_night.set_hour(10.5)
 realm.set_quality("medium")
 var x:float=realm.path_x(-61.)
 await shot("01_Heliac_river_view",Vector3(x+1.20,6.8,-56.5),Vector3(-66.,-4.6,-63.))
 await shot("02_Heliac_long_view_full_railings",Vector3(x+1.5,5.8,-39.),Vector3(x,-.4,-79.))
 await shot("03_Heliac_wide_ravine_continuity",Vector3(28.,24.,-36.),Vector3(-74.,-7.,-69.))
 await shot("04_castle_descent_from_court",Vector3(17.,22.,-199.),Vector3(35.,10.,-244.))
 await shot("05_castle_descent_supported",Vector3(67.,30.,-238.),Vector3(21.,13.,-228.))
 var giants:Node3D=load("res://world/cursed_colossi.gd").new();root.add_child(giants);giants.build(realm)
 var at:Vector3=realm.bridge_water_v14.colossi_lookouts[0]
 await shot("06_colossi_east_approach",Vector3(75.,28.,-256.),Vector3(52.,21.,-290.))
 var west:Vector3=realm.bridge_water_v14.colossi_lookouts[1]
 await shot("07_colossi_west_approach",Vector3(-58.,28.,-257.),Vector3(-34.,21.,-290.))
 await shot("08_both_original_colossi_and_passage",Vector3(78.,55.,-221.),Vector3(8.,23.,-287.))
 quit()
