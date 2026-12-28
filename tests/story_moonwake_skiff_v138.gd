extends SceneTree
var g:Node3D
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("SKIFF138_PASS " if ok else "SKIFF138_FAIL ")+msg)
 if not ok:failures+=1
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true;await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func tap(b:Control):
 var e=InputEventScreenTouch.new();e.index=21;e.position=root.get_final_transform()*b.get_global_rect().get_center();e.pressed=true
 root.push_input(e,false);await frames(3);e.pressed=false;root.push_input(e,false);await frames(5)
func steer(axis:Vector2):
 g.ui.joystick.axis=axis;g.ui.joystick.active_pointer=-1
func stop():
 g.ui.joystick.reset()
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(6)
 check(not is_instance_valid(g.moonwake),"Legacy does not instantiate the new boat")
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(20)
 # Controlled existing Moon Lake dry-bank fixture; following 6 m entirely physical.
 var r=g.realm
 var start=Vector3(-19.,r.height_at(-19.,132.),132.)
 g._teleport(start);await frames(12)
 check(is_instance_valid(g.moonwake),"Real Moon Lake skiff successfully configured")
 if not is_instance_valid(g.moonwake):await finish();return
 var b=g.moonwake
 check(b._wet_transform(b.body.global_transform) and b.last_shore.is_finite(),"Actual wet-depth hull and dry berth verified")
 g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(15.5)
 g.camera_yaw=PI*.5;g.smooth_yaw=g.camera_yaw
 steer(Vector2(0,-.68))
 for i in range(420):
  if b.can_board():break
  await physics_frame
 stop();await frames(12)
 print("SKIFF138_BOARD_APPROACH ",start.distance_to(g.player_body.position)," ",g.player_body.position)
 check(b.can_board() and g.ui.action_buttons["talk"].visible and start.distance_to(g.player_body.position)>3.,"Physical dry approach reveals actual raw Talk")
 if not b.can_board():await finish();return
 var old_layer=g.player_body.collision_layer;var old_mask=g.player_body.collision_mask
 await capture("01_berth")
 await tap(g.ui.action_buttons["talk"]);await frames(80)
 check(b.onboard and g.player_body.collision_layer==0 and not g.swimming and g.ui.action_buttons["talk"].visible,"Raw Talk boards and seats player, native controls restricted")
 if not b.onboard:await finish();return
 var initial=b.body.position
 steer(Vector2(0,-1))
 var worst:float=0.;var foot_error:float=0.;var alignment:float=1.
 for i in range(300):
  await physics_frame
  if i>60 and is_instance_valid(b.rowing_pose):
   if i%30==0:print("SKIFF138_DIAG ",i," errors ",b.rowing_pose.grip_errors," excess ",b.rowing_pose.excess," shoulders ",b.rowing_pose.shoulder_relative," target ",b.rowing_pose.target_relative)
   worst=maxf(worst,maxf(b.rowing_pose.grip_errors[0],b.rowing_pose.grip_errors[1]))
   foot_error=maxf(foot_error,maxf(b.rowing_pose.planted_errors[0],b.rowing_pose.planted_errors[1]))
   alignment=minf(alignment,minf(b.rowing_pose.axis_alignment[0],b.rowing_pose.axis_alignment[1]))
 print("SKIFF138_GRIP worst ",worst," alignment ",alignment," samples ",b.rowing_pose.samples if is_instance_valid(b.rowing_pose) else 0)
 check(is_instance_valid(b.rowing_pose) and b.rowing_pose.samples>50 and worst<.075 and alignment>.9,"Actual both hands follow the moving oar handles")
 print("SKIFF138_FEET ",foot_error)
 check(foot_error<.08,"Actual planted feet follow boat floor during seated row")
 var sk=g.hero.rig.skeleton
 var hip=b.body.to_local(sk.to_global(sk.get_bone_global_pose(sk.find_bone("Hips")).origin))
 print("SKIFF138_PELVIS ",hip)
 check(hip.y>.23 and hip.y<.45,"Actual seated hips remain above bench, not submerged")
 await capture("02a_active_stroke")
 # Native camera orbit, no rendered pose replacement.
 var oldyaw=g.camera_yaw
 g.camera_yaw=oldyaw+PI*.5;g.smooth_yaw=g.camera_yaw;await frames(12)
 await capture("02b_side_stroke")
 g.camera_yaw=oldyaw;g.smooth_yaw=oldyaw
 stop();await frames(60)
 print("SKIFF138_TRAVEL ",b.body.position.distance_to(initial)," wet ",b._wet_transform(b.body.global_transform)," player ",g.player_body.position," hull ",b.body.position)
 check(b.body.position.distance_to(initial)>10. and b._wet_transform(b.body.global_transform) and g.hero.position.distance_to(b.body.position)<.6,"Actual native joystick crosses continuous wet lake, hero follows hull")
 await capture("02_rowing")
 await tap(g.ui.action_buttons["talk"]);await frames(15)
 check(b.onboard,"Cannot leave mid-water")
 var save_ok=g._save_checkpoint()
 var save_path=load("res://core/checkpoint_slots.gd").read_path(false,true)
 var file=FileAccess.open(save_path,FileAccess.READ)
 var saved=JSON.parse_string(file.get_as_text()) if file else {}
 var dry_saved:Vector3=Vector3(float(saved.get("x",999)),float(saved.get("y",999)),float(saved.get("z",999)))
 check(save_ok and dry_saved.distance_to(b.last_shore)<.15 and not is_finite(r.water_surface_at(dry_saved.x,dry_saved.z)),"Native save while afloat records last legal dry shore, not lake")
 check(b.row_cycles>=3 and is_instance_valid(b.row_sound) and b.row_sound.stream.data.size()>1000,"Original rowing water foley follows physical strokes")
 var yaw0=b.body.rotation.y
 steer(Vector2(1,0));await frames(135);stop();await frames(30)
 var turn=absf(angle_difference(yaw0,b.body.rotation.y))
 check(turn>1.2 and turn<2.3 and b._wet_transform(b.body.global_transform),"Actual joystick steers the real hull over 70 degrees")
 steer(Vector2(-1,0));await frames(135);stop();await frames(30)
 print("SKIFF138_TURN ",turn," restored yaw difference ",absf(angle_difference(yaw0,b.body.rotation.y)))
 check(absf(angle_difference(yaw0,b.body.rotation.y))<.12,"Opposite steering returns original heading")
 # Reverse along the actual same connected water to the original berth.
 steer(Vector2(0,1))
 for i in range(1200):
  if b.body.position.distance_to(initial)<.16:break
  await physics_frame
 stop();await frames(90)
 print("SKIFF138_MOOR ",b.body.position," shore ",b._find_shore())
 check(b._find_shore().is_finite(),"Physical reverse returns beside verified dry bank")
 await tap(g.ui.action_buttons["talk"]);await frames(95)
 check(not b.onboard and g.player_body.collision_layer==old_layer and g.player_body.collision_mask==old_mask and not g.swimming and g.grounded,"Raw Talk exits onto dry bank, native collider and grounded walking restored")
 await capture("03_dry_exit")
 await finish()
func finish():
 print("SKIFF138_RESULT ",failures)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
