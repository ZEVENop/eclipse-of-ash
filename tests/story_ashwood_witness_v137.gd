extends SceneTree
var g:Node3D
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("WITNESS137_PASS " if ok else "WITNESS137_FAIL ")+msg)
 if not ok:failures+=1
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func tap(b:Control):
 var e=InputEventScreenTouch.new();e.index=21;e.position=root.get_final_transform()*b.get_global_rect().get_center();e.pressed=true
 root.push_input(e,false);await frames(3);e.pressed=false;root.push_input(e,false);await frames(5)
func go(target:Vector2,limit:int=360,stop:float=1.2):
 for i in range(limit):
  var p:Vector3=g.player_body.position
  var d=target-Vector2(p.x,p.z)
  if d.length()<stop:break
  var world=Vector3(d.x,0.,d.y).normalized()
  g.camera_yaw=atan2(-world.x,-world.z);g.smooth_yaw=g.camera_yaw
  g.ui.joystick.axis=Vector2(0,-.82);g.ui.joystick.active_pointer=-1
  await physics_frame
 g.ui.joystick.reset();await frames(8)
 print("WITNESS137_ROUTE ",target," actual ",g.player_body.position)
func aim(w:Node3D,h:float):
 var p:Vector3=w.global_position+Vector3.UP*h-g.hero.global_position
 g.camera_yaw=atan2(-p.x,-p.z);g.smooth_yaw=g.camera_yaw
 g.pitch=clampf(atan2(p.y-1.5,Vector2(p.x,p.z).length()),-.8,.9);g.smooth_pitch=g.pitch
 await frames(12)
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(6)
 check(not is_instance_valid(g.ashwood_witness),"Legacy mode untouched before Simple selection")
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(15)
 if not is_instance_valid(g.ashwood_witness):
  check(false,"Real single Chill witness is configured");await finish();return
 var w=g.ashwood_witness
 check(w.built and w.route_verified and w.active and w.meshes.size()==3 and w.skeleton.get_bone_count()==20,"Original actual world route has one valid animated witness")
 var spawn=g.player_body.position
 print("WITNESS137_START ",spawn," giant ",w.position)
 await aim(w,12.);await capture("01_distant")
 check(not g.camera.is_position_behind(w.position+Vector3.UP*12) and g.camera.is_position_in_frustum(w.position+Vector3.UP*12),"Player camera sees actual distant giant")
 g.action("mount");await frames(12)
 check(g.riding,"Real mount aboard on existing roads")
 await go(Vector2(0,36),480)
 g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(15.5)
 await aim(w,10.);await capture("02a_daylight_mounted")
 await go(Vector2(9,36),240)
 await go(Vector2(14,36),240)
 for i in 3:
  if w.near_stopped:break
  await go(Vector2(15,w.position.z),200)
 await aim(w,11.);await capture("02_horse_approach")
 print("WITNESS137_TRAVEL ",g.player_body.position.distance_to(spawn)," giant travelled ",w.travelled," distance ",w.position.distance_to(g.hero.position)," near ",w.near_stopped)
 check(g.player_body.position.distance_to(spawn)>18. and w.travelled>1.5,"Actual horse travelled toward moving giant on original terrain")
 check(w.near_stopped and w.clip=="Witness_Idle","Near player colossus stops, does not push horse")
 g.action("mount");await frames(20)
 check(not g.riding,"Actual dismount")
 var leg:AnimatableBody3D=w.colliders[1].body
 var other:AnimatableBody3D=w.colliders[3].body
 if other.global_position.distance_to(g.player_body.position)<leg.global_position.distance_to(g.player_body.position):leg=other
 var center=leg.global_position
 var from=center+Vector3(-2.,0.,0.);var to=center
 var q=PhysicsRayQueryParameters3D.create(from,to,3,[])
 var hit=g.get_world_3d().direct_space_state.intersect_ray(q)
 check(not hit.is_empty() and hit.collider==leg,"Actual foot collider blocks native obstacle mask, no ground layer")
 var before=g.player_body.position
 await go(Vector2(center.x,center.z),220,.10)
 var after=g.player_body.position
 var remain=Vector2(after.x-center.x,after.z-center.z).length()
 print("WITNESS137_FOOT_APPROACH ",before.distance_to(after)," remaining ",remain," center ",center," player ",after)
 check(before.distance_to(after)>2. and remain>.48 and remain<3.0,"Actual on-foot input approaches but cannot pass through giant root")
 await aim(w,9.);await capture("03_near")
 check(w.lod==0 and w.pose_samples>100,"Near mesh and actual animated poses")
 g.campaign.story.simple_knight=false
 await frames(8)
 check(not w.visible and not w.active and w.colliders[0].body.collision_layer==0,"Legacy modes never gain a hidden blocking giant")
 await finish()
func finish():
 print("WITNESS137_RESULT ",failures)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
