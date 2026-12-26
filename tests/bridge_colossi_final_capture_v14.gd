extends SceneTree
var realm:Node3D
var cam:Camera3D
func _initialize():call_deferred("run")
func shot(title:String,p:Vector3,target:Vector3):
 cam.global_position=p;cam.look_at(target);realm.update_realm(.30,p)
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://QA/v14/"+title+".png")
 print("COLOSSI_FINAL_CAPTURE ",title)
func run():
 root.size=Vector2i(960,540)
 realm=load("res://world/realm.gd").new();root.add_child(realm);realm.quality="medium";realm.build()
 var giants:Node3D=load("res://world/cursed_colossi.gd").new();root.add_child(giants);giants.build(realm)
 cam=Camera3D.new();root.add_child(cam);cam.current=true;cam.far=650;cam.near=.08;cam.fov=64.
 realm.day_night.set_hour(10.5);realm.set_quality("medium")
 await shot("06_colossi_east_approach",Vector3(75.,28.,-256.),Vector3(52.,21.,-290.))
 await shot("07_colossi_west_approach",Vector3(-58.,28.,-257.),Vector3(-34.,21.,-290.))
 cam.fov=74.
 await shot("08_both_original_colossi_and_passage",Vector3(78.,55.,-221.),Vector3(8.,23.,-287.))
 print("COLOSSI_FINAL_RENDER_RESULT 0")
 quit()
