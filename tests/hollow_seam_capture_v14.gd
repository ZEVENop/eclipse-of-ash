extends SceneTree
var g:Node3D
var cam:Camera3D
var folder:="res://QA/v14"
func _initialize():call_deferred("run")
func shot(label:String,along:float,across:float,up:float,target:Vector3)->void:
 var door:Vector3=g.lairs.entrances[0]
 var home:Vector3=g.lairs.dragon_points[0]
 var forward:=Vector3(home.x-door.x,0.,home.z-door.z).normalized()
 var side:=forward.cross(Vector3.UP).normalized()
 var at:=door+forward*along+side*across
 at.y=g.realm.height_at(at.x,at.z)+up
 cam.global_position=at;cam.look_at(target)
 g.realm.ensure_world_at(at);g.realm.update_realm(.18,at);g.lairs.update_visibility(at)
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(folder+"/"+label+".png")
 print("HOLLOW_CAPTURE ",label)
func run()->void:
 root.size=Vector2i(960,540)
 g=load("res://main.tscn").instantiate();root.add_child(g);await physics_frame
 g.start_game(true,false);await physics_frame;g.set_physics_process(false)
 g.realm.day_night.set_cycle_enabled(false)
 g.realm.set_time_of_day(12.2)
 g.realm.set_quality("medium")
 g.ui.hide()
 cam=Camera3D.new();root.add_child(cam);cam.fov=65;cam.far=620;cam.make_current()
 var door:Vector3=g.lairs.entrances[0]
 var home:Vector3=g.lairs.dragon_points[0]
 var forward:=Vector3(home.x-door.x,0.,home.z-door.z).normalized()
 var side:=forward.cross(Vector3.UP).normalized()
 g._teleport(door-forward*12.)
 await shot("hollow_01_entry_rock_blend",-28.,-25.,7.,door+forward*12.+Vector3.UP*10.)
 g._teleport(door+forward*30.+side*41.)
 await shot("hollow_02_side_ground_contact",30.,57.,8.,door+forward*30.+side*22.+Vector3.UP*5.)
 g._teleport(door+forward*78.+side*38.)
 await shot("hollow_03_rounded_rear_terrain",82.,42.,12.,door+forward*50.+Vector3.UP*11.)
 g._teleport(door+forward*21.)
 await shot("hollow_04_open_interior",20.,4.,2.9,home+Vector3.UP*4.)
 print("HOLLOW_CAPTURE_RESULT 4")
 quit()
