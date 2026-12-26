extends SceneTree
var fails:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("FRAME67_","PASS" if ok else "FAIL"," ",msg)
 if not ok:fails+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 root.size=Vector2i(1280,720)
 g.start_game(false,false);g.set_physics_process(false);await physics_frame
 var p:=Vector3(218.,g.realm.height_at(218.,-118.),-118.);g._teleport(p,true);await physics_frame
 var b:Node3D=g.battle;var w:Node3D=b.spawn_roster("shadow_dire_wolf",p+Vector3(0.,0.,-2.0))
 if not is_instance_valid(w):print("FRAME67_FAIL no wolf");quit(1);return
 w.rotation.y=PI;b._refresh_active_ai(false);g.hero.rotation.y=0.;g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=0.;g.smooth_pitch=0.
 var sk:Skeleton3D=w.rig.skeleton
 var nose:Vector3=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Socket_Mouth")).origin
 var chest:Vector3=g.hero.position+Vector3.UP*1.20
 for i in range(60):g._update_camera(.016)
 var before:float=absf(g.camera.unproject_position(nose).x-g.camera.unproject_position(chest).x)
 var baseline_arm:float=g.camera_arm.spring_length
 var torso:Vector3=w.position+Vector3.UP*.84
 var body_before:float=absf(g.camera.unproject_position(torso).x-g.camera.unproject_position(chest).x)
 var old:Vector3=g.camera_arm.global_position;b.guard=true
 for i in range(60):g._update_camera(.016)
 var after:float=absf(g.camera.unproject_position(nose).x-g.camera.unproject_position(chest).x)
 var body_after:float=absf(g.camera.unproject_position(torso).x-g.camera.unproject_position(chest).x)
 var forward:Vector3=-g.camera.global_basis.z.normalized()
 print("FRAME67_METRIC projected_px=",before,"->",after," body_px=",body_before,"->",body_after," pivot=",old,"->",g.camera_arm.global_position," arm=",g.camera_arm.spring_length)
 check(g.beast_camera_blend>.98 and g.camera_arm.global_position.x>old.x+.45 and after>before+5. and body_after>body_before+20.,"actual native camera opens a clearer sightline to wolf")
 check(forward.dot(Vector3.FORWARD)>.9999 and is_zero_approx(g.camera_yaw) and is_zero_approx(g.hero.rotation.y),"camera-only framing does not steal player aim or movement")
 var wall:=StaticBody3D.new();wall.collision_layer=2;wall.collision_mask=0
 var sh:=BoxShape3D.new();sh.size=Vector3(.15,4.,4.)
 var col:=CollisionShape3D.new();col.shape=sh;wall.add_child(col);g.add_child(wall);wall.position=g.hero.position+Vector3(.70,1.6,0.)
 await physics_frame
 for i in range(20):g._update_camera(.016)
 check(g.camera_arm.global_position.x-g.hero.position.x<.65,"actual side wall clips lateral shoulder before solid geometry")
 wall.queue_free();await physics_frame
 g.first_person=true;g._update_camera(.016)
 check(g.beast_camera_blend==0. and g.camera_arm.spring_length==0. and not g.hero.visual.visible,"normal FPP switching remains exact")
 g.first_person=false;b.guard=false;b.guard_input=false
 for i in range(60):g._update_camera(.016)
 check(g.beast_camera_blend<.02 and absf(g.camera_arm.spring_length-baseline_arm)<.10,"exploration view recovers original framing")
 print("FRAME67_RESULT ",fails)
 g.queue_free();await process_frame;quit(fails)
