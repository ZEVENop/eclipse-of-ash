extends SceneTree
## Verification follows actual v0.13 player entry point, full roster and flyby
## update. Explicitly samples skin bone rotations (not just actor displacement).
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("VISIBLE_FLIGHT_PASS " if ok else "VISIBLE_FLIGHT_FAIL ")+label)
 if not ok:failures+=1
func frames(n:int)->void:
 for i in range(n):await physics_frame
func wing_rotation(a:Node3D)->Quaternion:
 var sk:Skeleton3D=a.rig.skeleton
 return sk.get_bone_pose_rotation(sk.find_bone("wing_upper.L"))
func world_bone(a:Node3D,name:String)->Vector3:
 var sk:Skeleton3D=a.rig.skeleton
 return sk.global_transform*sk.get_bone_global_pose(sk.find_bone(name)).origin
func limb_drop_ratio(a:Node3D,prefix:String,side:String)->float:
 var hip:Vector3=a.to_local(world_bone(a,prefix+"_upper."+side))
 var knee:Vector3=a.to_local(world_bone(a,prefix+"_lower."+side))
 var paw:Vector3=a.to_local(world_bone(a,prefix+"_foot."+side))
 return (hip.y-paw.y)/maxf(.001,hip.distance_to(knee)+knee.distance_to(paw))
func max_paw_drop(a:Node3D)->float:
 var prefixes:=["leg_back"] if a.kind=="dragon_frost" else ["leg_back","leg_front"]
 var ratio:float=0.0
 for prefix in prefixes:
  for side in ["L","R"]:ratio=maxf(ratio,limb_drop_ratio(a,prefix,side))
 return ratio
func mesh_facing(a:Node3D,knight:bool=false)->Vector3:
 var f:Vector3
 if knight:
  f=world_bone(a,"Head")-(world_bone(a,"WingUpper.L")+world_bone(a,"WingUpper.R"))*.5
 else:
  f=world_bone(a,"jaw_upper")-world_bone(a,"tail1")
 f.y=0.;return f.normalized()
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g)
 await frames(3);g.start_game(false,false);await frames(3)
 g.set_physics_process(false)
 var b:Node3D=g.battle
 b.creator_allowed=false;b.creator_one_hit=false
 for a in b.enemies:
  if not b._is_dragon(a) or not a.has_meta("flight"):continue
  var f:RefCounted=a.get_meta("flight")
  check(a.rig.has("fly") and a.rig.has("fly_attack") and a.rig.animation_for("fly")!=a.rig.animation_for("walk"),a.kind+" separate imported flight/winged attack rather than ground walk")
  a.rig.release_action();a.rig.play_state("idle",0.0,0.0,true);a.rig.player.advance(.4)
  var ground_drop:=max_paw_drop(a)
  a.rig.release_action();a.rig.play_state("fly",0.0,0.0,true);a.rig.player.advance(.4)
  var air_drop:=max_paw_drop(a)
  check(ground_drop>.65 and air_drop<.52 and air_drop<ground_drop*.65,a.kind+" actual hip/knee/paw bones tuck into body while airborne and ground idle fully extends")
  print("VISIBLE_LEG_METRIC ",a.kind," ground_drop=",ground_drop," tucked_air_drop=",air_drop)
  var scout:Vector3=f.entrance+f.outward*120.0;scout.y=g.realm.height_at(scout.x,scout.z);g._teleport(scout)
  var q0:=Quaternion.IDENTITY
  var got_pose:=false;var angular_span:=0.0;var peak_bank:=0.0;var peak_pitch:=0.0;var flying_time:=0.0;var actual_distance:=0.0;var min_head_dot:=1.0;var min_upright:=1.0;var forward_samples:=0;var attack_samples:=0
  var p0:Vector3=a.position
  for i in range(310):
   b.update(.1)
   if a.rig.player.active:a.rig.player.advance(.1)
   if f.airborne and a.rig.player.active and a.visible:
    if a.rig.current_state=="fly":
     var q:=wing_rotation(a)
     if not got_pose:q0=q;got_pose=true
     angular_span=maxf(angular_span,rad_to_deg(q0.angle_to(q)))
    var velocity:Vector3=a.position-p0;velocity.y=0.
    actual_distance+=velocity.length()
    if velocity.length()>.04:
     forward_samples+=1
     if a.rig.current_state=="fly_attack":attack_samples+=1
     min_head_dot=minf(min_head_dot,mesh_facing(a).dot(velocity.normalized()))
     min_upright=minf(min_upright,a.global_transform.basis.y.normalized().dot(Vector3.UP))
    flying_time+=.1
    peak_bank=maxf(peak_bank,absf(a.rotation.z));peak_pitch=maxf(peak_pitch,absf(a.rotation.x))
   p0=a.position
   if i%24==0:await process_frame
  check(got_pose and angular_span>23.,a.kind+" actual upper wing changes at least 23deg while flying")
  check(flying_time>1.0 and actual_distance>20.,a.kind+" wing-powered flight actually travels, not a fixed airborne prop")
  check(peak_bank>.08 and peak_pitch>.055,a.kind+" rolling bank and climbing/diving pitch")
  check(forward_samples>20 and min_head_dot>.55 and min_upright>.7,a.kind+" actual skinned jaw leads every active movement sample; never reversed or upside down")
  # The combat windup must continue to move the wings while the jaw attack
  # plays. Sample the generated attack clip's actual Skeleton3D pose.
  # The distant scouting patrol may have just crossed the visibility cap;
  # sample its same rig with AnimationPlayer explicitly enabled, not frozen.
  print("VISIBLE_ATTACK_BEFORE ",a.kind," active=",a.rig.player.active," visible=",a.visible," clip=",a.rig.player.current_animation)
  a.rig.player.active=true
  a.rig.release_action();a.rig.dragon_airborne=true;a.trigger_anim("attack")
  a.rig.player.advance(.10);var attack_q:=wing_rotation(a)
  var wing_attack_span:=0.0
  for i in range(10):
   a.rig.player.advance(.1);wing_attack_span=maxf(wing_attack_span,rad_to_deg(attack_q.angle_to(wing_rotation(a))))
  print("VISIBLE_ATTACK_AFTER ",a.kind," active=",a.rig.player.active," playback=",a.rig.player.current_animation," time=",a.rig.player.current_animation_position)
  check(a.rig.current_state=="fly_attack" and wing_attack_span>20.,a.kind+" real wing strokes continue during aerial jaw attack")
  check(max_paw_drop(a)<.55,a.kind+" paws remain tucked during real airborne jaw attack")
  print("VISIBLE_FLIGHT_METRIC ",a.kind," wing_deg=",angular_span," attack_wing_deg=",wing_attack_span," path_m=",actual_distance," bank_deg=",rad_to_deg(peak_bank)," pitch_deg=",rad_to_deg(peak_pitch)," min_head_dot=",min_head_dot," min_upright=",min_upright," forward_samples=",forward_samples," attack_samples=",attack_samples)
  var far:Vector3=f.entrance+f.outward*280.;far.y=g.realm.height_at(far.x,far.z);g._teleport(far)
  for i in range(250):b.update(.12)
  check(f.state=="rest" and not f.airborne,a.kind+" lands and returns to grounded idle")
  a.rig.player.active=true;a.rig.release_action();a.rig.dragon_locomotion(false,0.0);a.rig.player.advance(.4)
  check(max_paw_drop(a)>.66,a.kind+" after landing actual foot bones extend for sword vulnerability")
 # Same sky flyby objects visible from player bonfire, not fabricated meshes.
 var w:Node3D=b.faction_war
 for i in range(5):w._ensure_flybys()
 check(w.flybys.size()==4,"four sky flyers retained")
 var knight:Node3D=w.flybys[0].actor
 var sky:Node3D=w.flybys[3].actor
 check(sky.get_meta("sky_model","").ends_with("b05_31_black_onyx_dragon.glb") and w.flybys[3].wing==null and sky.rig.has("fly"),"sky dragon uses authored rig without fake secondary wings")
 check(knight.get_meta("sky_model","").ends_with("b05_28_hollow_winged_knight.glb") and knight.get_meta("authored_sky_flight",false) and w.flybys[0].wing==null,"sky Knight uses approved plate-armored winged rig, real bone flight")
 var sky_wing_q:=Quaternion.IDENTITY;var knight_wing_q:=Quaternion.IDENTITY;var got_sky:=false
 var sky_span:=0.0;var min_x_gap:=9999.0;var min_separation:=9999.0
 var knight_wing_span:=0.0;var min_dragon_dot:=1.0;var min_knight_dot:=1.0;var min_sky_upright:=1.0
 var sky_path:=0.0;var knight_path:=0.0;var last_sky:=sky.position;var last_knight:=knight.position
 var min_dragon_bone_y:=INF;var sky_max_paw_drop:=0.0
 var sky_skeleton:Skeleton3D=sky.rig.skeleton
 for i in range(600):
  w.update(.1,w.flyby_center)
  for e in w.flybys:
   if e.actor.rig and e.actor.rig.player.active:e.actor.rig.player.advance(.1)
  if i>2:
   var q:=wing_rotation(sky)
   var sk:Skeleton3D=knight.rig.skeleton
   var kq:Quaternion=sk.get_bone_pose_rotation(sk.find_bone("WingUpper.L"))
   if not got_sky:sky_wing_q=q;knight_wing_q=kq;got_sky=true
   sky_span=maxf(sky_span,rad_to_deg(sky_wing_q.angle_to(q)))
   knight_wing_span=maxf(knight_wing_span,rad_to_deg(knight_wing_q.angle_to(kq)))
   var dv:Vector3=sky.position-last_sky;dv.y=0.
   var kv:Vector3=knight.position-last_knight;kv.y=0.
   if dv.length()>.01:min_dragon_dot=minf(min_dragon_dot,mesh_facing(sky).dot(dv.normalized()))
   if kv.length()>.01:min_knight_dot=minf(min_knight_dot,mesh_facing(knight,true).dot(kv.normalized()))
   min_sky_upright=minf(min_sky_upright,minf(sky.global_transform.basis.y.normalized().dot(Vector3.UP),knight.global_transform.basis.y.normalized().dot(Vector3.UP)))
   if sky.rig.player.current_animation_position>.22:
    sky_max_paw_drop=maxf(sky_max_paw_drop,max_paw_drop(sky))
   for bone_idx in range(sky_skeleton.get_bone_count()):
    var bone_world:Vector3=sky_skeleton.global_transform*sky_skeleton.get_bone_global_pose(bone_idx).origin
    min_dragon_bone_y=minf(min_dragon_bone_y,bone_world.y)
   min_x_gap=minf(min_x_gap,knight.position.x-sky.position.x)
   min_separation=minf(min_separation,knight.position.distance_to(sky.position))
   sky_path+=sky.position.distance_to(last_sky);knight_path+=knight.position.distance_to(last_knight)
  last_sky=sky.position;last_knight=knight.position
  if i%60==0:await process_frame
 check(sky_span>23. and knight_wing_span>45.,"sky dragon and Knight actual skinned wings both visibly flap")
 check(min_dragon_dot>.75 and min_knight_dot>.65 and min_sky_upright>.7,"actual models' heads/chests lead every sky-travel sample; no reversed or upside-down flight")
 check(min_x_gap>50. and min_separation>50.,"sky dragon and Knight remain in different nonintersecting air sectors for 60 seconds")
 check(sky_path>90. and knight_path>90.,"each sky model independently travels a real patrol")
 check(min_dragon_bone_y>w.mountain_peak_y+10.,"entire animated dragon skeleton clears actual giant Watching Mountain spire mesh AABBs")
 check(sky_max_paw_drop<.55,"actual castle sky dragon keeps paws tucked throughout flight")
 print("VISIBLE_SKY_METRIC wing_deg=",sky_span," knight_wing_deg=",knight_wing_span," dragon_min_head_dot=",min_dragon_dot," knight_min_face_dot=",min_knight_dot," min_sky_upright=",min_sky_upright," sky_max_paw_drop=",sky_max_paw_drop," mountain_peak_y=",w.mountain_peak_y," lowest_dragon_bone_y=",min_dragon_bone_y," min_horizontal_gap_m=",min_x_gap," min_separation_m=",min_separation," dragon_path_m=",sky_path," knight_path_m=",knight_path)
 print("VISIBLE_FLIGHT_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
