extends SceneTree
var g:Node3D
func _initialize():call_deferred("run")
func frames(n:int)->void:
 for i in range(n):await physics_frame
func key(code:int,down:bool)->void:
 var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down
 Input.parse_input_event(e);Input.flush_buffered_events()
func snap(label:String)->void:
 if DisplayServer.get_name()!="headless":
  await process_frame;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("res://QA/v14/"+label+".png")
 print("HOLLOW_HUD_CAPTURE ",label," pos=",g.player_body.position)
func run()->void:
 root.size=Vector2i(960,540)
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.start_game(true,false);await frames(10)
 g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(13.0)
 g.realm.set_quality("medium")
 var door:Vector3=g.lairs.entrances[0];var home:Vector3=g.lairs.dragon_points[0]
 var forward:=Vector3(home.x-door.x,0.,home.z-door.z).normalized()
 var side:=forward.cross(Vector3.UP).normalized()
 var middle:=door+forward*29.
 var start:=middle+side*47.0
 g._teleport(start)
 g.camera_yaw=atan2(side.x,side.z);g.smooth_yaw=g.camera_yaw
 await frames(12)
 g.action("mount");await frames(10)
 print("HOLLOW_HUD_MOUNTED ",g.riding)
 await snap("hollow_05_mounted_wall_before")
 key(KEY_W,true)
 var hit_rock:=false
 for i in range(100):
  await physics_frame
  for j in range(g.player_body.get_slide_collision_count()):
   var c:Object=g.player_body.get_slide_collision(j).get_collider()
   if c is Node and c.name=="SolidLairRock":hit_rock=true
 var at:Vector3=g.player_body.position
 print("HOLLOW_HUD_BLOCK pos=",at," side_distance=",(at-middle).dot(side)," hit_rock=",hit_rock)
 await snap("hollow_06_mounted_wall_blocked")
 for i in range(35):await physics_frame
 key(KEY_W,false)
 await frames(5)
 print("HOLLOW_HUD_FINAL pos=",g.player_body.position," hit_rock=",hit_rock," outside=",(g.player_body.position-middle).dot(side)>25.0," riding=",g.riding)
 await snap("hollow_07_mounted_wall_still_outside")
 # Rear scene after the vegetation footprint fix: actual world geometry.
 g.set_physics_process(false);g.ui.hide()
 var cam:=Camera3D.new();root.add_child(cam);cam.fov=65;cam.far=620;cam.make_current()
 var p:=door+forward*82.+side*42.;p.y=g.realm.height_at(p.x,p.z)+12.
 cam.position=p;cam.look_at(door+forward*50.+Vector3.UP*11.)
 g.realm.update_realm(.18,p);g.lairs.update_visibility(p)
 if DisplayServer.get_name()!="headless":
  await process_frame;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("res://QA/v14/hollow_03_rounded_rear_terrain.png")
 print("HOLLOW_HUD_RESULT ",0 if hit_rock and g.riding and (g.player_body.position-middle).dot(side)>25.0 else 1)
 quit(0 if hit_rock and g.riding and (g.player_body.position-middle).dot(side)>25.0 else 1)
