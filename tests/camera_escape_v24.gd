extends SceneTree
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("ESCAPE24_","PASS" if ok else "FAIL"," ",msg)
 if not ok:failures+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false)
 var p:=Vector3(g.realm.path_x(-88.),g.realm.road_y(-88.),-88.);g._teleport(p);await physics_frame
 var b:Node3D=g.battle
 var wolf:Node3D=b.spawn_roster("shadow_dire_wolf",g.hero.position+Vector3(1.8,0,1.65))
 b._refresh_active_ai(false)
 check(is_instance_valid(wolf) and wolf.visible,"Real visible authored quadruped")
 if not is_instance_valid(wolf):quit(1);return
 g.first_person=false;g.lock_target=null;g.camera_yaw=0.;g.pitch=0.;g.smooth_yaw=0.;g.smooth_pitch=0.;g.combat_camera_blend=0.;b.guard=false
 wolf.rotation.y=PI*.5
 var escaped:=0;var best_gain:=0.;var max_aim_error:=0.
 for x in [.8,1.05,1.30,1.55,1.80,2.05]:
  wolf.position=g.hero.position+Vector3(x,0,1.65)
  g.camera_avoid_offset=Vector2.ZERO;g.camera_avoid_choice=Vector2.ZERO;g.camera_safe_length=3.15
  g._update_camera(.016)
  var origin:Vector3=g.camera_arm.global_position
  var base:Vector2=g._camera_boom_clearance(origin,Vector3.FORWARD,3.15)
  for i in range(48):g._update_camera(.016)
  var actual:float=g.camera_safe_length
  var cam_dir:Vector3=-g.camera.global_basis.z
  max_aim_error=maxf(max_aim_error,cam_dir.angle_to(Vector3.FORWARD))
  if base.y<1.3 and actual>1.4 and g.hero.visual.visible and actual>base.y+.5:escaped+=1
  best_gain=maxf(best_gain,actual-base.y)
  print("ESCAPE24_METRIC x=",x," base=",base," actual=",actual," offset=",g.camera_avoid_offset," visible=",g.hero.visual.visible)
 check(escaped>0,"Alternative boom retains hero view in real wolf flank obstruction")
 check(max_aim_error<.001,"Camera avoidance does not alter player's viewing/aim direction")
 wolf.position=g.hero.position+Vector3(8,0,1.65)
 for i in range(100):g._update_camera(.016)
 check(g.camera_avoid_offset.length()<.02 and g.hero.visual.visible,"Smooth return to conventional camera after enemy clears")
 var wall:=StaticBody3D.new();wall.collision_layer=2;wall.collision_mask=0
 var shape:=BoxShape3D.new();shape.size=Vector3(6,5,.25)
 var cs:=CollisionShape3D.new();cs.shape=shape;wall.add_child(cs);g.add_child(wall)
 wall.position=g.hero.position+Vector3(.3,1.6,1.0)
 await physics_frame
 for i in range(25):g._update_camera(.016)
 check(g.camera_safe_length<.94 and g.camera_avoid_choice==Vector2.ZERO,"Solid wall still clips exact physical boom")
 print("ESCAPE24_RESULT ",failures," best_gain=",best_gain," max_aim_error=",max_aim_error);g.queue_free();await process_frame;quit(failures)
