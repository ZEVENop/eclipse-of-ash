extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("V22_CAMERA_PASS " if ok else "V22_CAMERA_FAIL ")+label)
 if not ok:failures+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);await process_frame
 var b:Node3D=g.battle;var h:Node3D=g.hero
 g._select_class("swordsman");await process_frame
 var z:float=8.;var x:float=g.realm.path_x(z)
 g._teleport(Vector3(x,g.realm.height_at(x,z),z));await physics_frame
 g.first_person=false;g.lock_target=null;g.camera_yaw=1.2;g.pitch=.12
 var results:Array[Vector3]=[]
 for steps in [[1./60.],[1./30.],[1./80.,1./40.,1./50.,1./28.]]:
  g.smooth_yaw=0.;g.smooth_pitch=0.;g.combat_camera_blend=0.;b.guard=true
  var t:=0.;var i:=0
  while t<.6-.0001:
   var dt:float=minf(float(steps[i%steps.size()]),.6-t)
   g._update_camera(dt);t+=dt;i+=1
  results.append(Vector3(g.smooth_yaw,g.smooth_pitch,g.combat_camera_blend))
 check(results[0].distance_to(results[1])<.0003 and results[0].distance_to(results[2])<.0003,"Yaw/pitch/combat shoulder interpolation invariant at 30/60/variable dt")
 print("V22_CAMERA_METRIC smoothing ",results)
 g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=0.;g.smooth_pitch=0.;g.combat_camera_blend=0.;b.guard=false
 for i in range(45):g._update_camera(.016)
 var wide:float=g.camera_arm.spring_length
 b.guard=true
 for i in range(45):g._update_camera(.016)
 var close:float=g.camera_arm.spring_length
 check(close<=wide+.02 and g.combat_camera_blend>.9,"Combat over-shoulder smoothly closes while traversal remains wide")
 var wall:=StaticBody3D.new();wall.collision_layer=2;wall.collision_mask=0
 var shape:=BoxShape3D.new();shape.size=Vector3(5.0,4.0,.25)
 var cs:=CollisionShape3D.new();cs.shape=shape;wall.add_child(cs);g.add_child(wall)
 wall.position=h.position+Vector3(.3,1.6,1.0)
 await physics_frame
 for i in range(8):g._update_camera(.016)
 check(g.camera_arm.spring_length<.94,"Actual wall collider clips combat camera before obstacle")
 print("V22_CAMERA_METRIC wide=",wide," combat=",close," clipped=",g.camera_arm.spring_length)
 g.first_person=true;h.sword_sheathed=false;g._update_camera(.016)
 check(g.camera_arm.spring_length==0. and g.view_weapon.visible and not h.visual.visible,"FPP hides player body and uses actual weapon")
 g.first_person=false;g._update_camera(.016)
 check(g.camera_arm.spring_length<.94 and not h.visual.visible and not g.view_weapon.visible,"TPP switch clips wall and hides body while camera is too close")
 wall.queue_free();await physics_frame
 for i in range(50):g._update_camera(.016)
 check(h.visual.visible and g.camera_arm.spring_length>1.15,"Body restores after camera clears wall")
 b.guard=false;b.guard_input=false;g.camera_yaw=0.;g.smooth_yaw=0.;h.rotation.y=0.
 g.ui.joystick.axis=Vector2(0.,-.72);g.ui.joystick.active_pointer=-1
 var start:Vector3=h.position
 var count_before:int=h.foot_plant.contact_count
 g.set_physics_process(true)
 for i in range(48):await physics_frame
 g.set_physics_process(false)
 var walk_dist:float=h.position.distance_to(start)
 check(walk_dist>.65 and h.rig.current_state=="walk" and h.foot_plant.contact_count>count_before,"Actual joystick walk moves physics body and live post-animation foot lock")
 g.ui.joystick.axis=Vector2(0.,-1.);g.ui.joystick.active_pointer=101
 var run_start:Vector3=h.position
 g.set_physics_process(true)
 for i in range(48):await physics_frame
 g.set_physics_process(false)
 var run_dist:float=h.position.distance_to(run_start)
 check(run_dist>walk_dist*1.7 and h.rig.current_state=="run","Actual joystick sprint advances farther with real run clip")
 print("V22_CAMERA_METRIC walk_m=",walk_dist," run_m=",run_dist," live_contacts=",h.foot_plant.contact_count)
 g.ui.joystick.reset()
 b._refresh_active_ai(false)
 var visible_tags:=0;var all_tags:=0
 for a in b.enemies:
  for child in a.get_children():
   if child is Label3D:all_tags+=1;visible_tags+=int(child.visible)
 check(all_tags>20 and visible_tags==0,"All world enemy labels hidden, names retained for selected-target HUD")
 print("V22_CAMERA_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
