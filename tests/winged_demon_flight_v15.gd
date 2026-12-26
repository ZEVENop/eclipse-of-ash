extends SceneTree
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("DEMON_WING_PASS " if ok else "DEMON_WING_FAIL ")+label)
 if not ok:failures+=1
func bone(a:Node3D,n:String)->Vector3:
 var sk:Skeleton3D=a.rig.skeleton
 return sk.global_transform*sk.get_bone_global_pose(sk.find_bone(n)).origin
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);g._activate_demon_realm();await process_frame
 var b:Node3D=g.battle;var p:Vector3=g.demon_realm.spawn_points()[0]
 var a:Node3D=b.spawn_roster("obsidian_gargoyle",p)
 check(is_instance_valid(a) and a.get_meta("authored_winged_flight",false) and a.get_meta("roster_id","")=="obsidian_gargoyle","Actual flying roster Gargoyle retains authored model/ID with powered cycle")
 if not is_instance_valid(a):quit(1);return
 var sk:Skeleton3D=a.rig.skeleton;var wing_idx:=sk.find_bone("wing.L")
 g._teleport(p+Vector3(8.,0.,0.));a.cooldown=99.0
 b._roster_flight_tick(a,.1,8.);a.rig.player.advance(.1);var q:=sk.get_bone_pose_rotation(wing_idx)
 var wing_span:=0.0;var prev:Vector3=a.position;var path:=0.0;var min_dot:=1.0
 for i in range(30):
  var dist:float=a.position.distance_to(g.hero.position)
  b._roster_flight_tick(a,.1,dist);a.rig.player.advance(.1)
  wing_span=maxf(wing_span,rad_to_deg(q.angle_to(sk.get_bone_pose_rotation(wing_idx))))
  var v:Vector3=a.position-prev;v.y=0.
  if v.length()>.04:
   path+=v.length()
   var d:=bone(a,"head")-bone(a,"tail.1");d.y=0.
   min_dot=minf(min_dot,d.normalized().dot(v.normalized()))
  prev=a.position
 check(wing_span>40. and path>1.5 and min_dot>.5 and absf(a.rotation.x)>.15,"Gargoyle visibly flaps and advances forward with lean, not ground walk")
 a.rig.release_action();a.trigger_anim("attack");a.rig.player.advance(.10)
 q=sk.get_bone_pose_rotation(wing_idx);var attack_span:=0.
 for i in range(6):
  a.rig.player.advance(.1);attack_span=maxf(attack_span,rad_to_deg(q.angle_to(sk.get_bone_pose_rotation(wing_idx))))
 check(a.rig.current_state=="fly_attack" and attack_span>30.,"Gargoyle keeps actual skinned wings in motion throughout strike")
 var knight:Node3D=b.spawn_roster("abyssal_knight",p+Vector3(2.,0.,3.))
 check(is_instance_valid(knight) and not knight.has_meta("authored_winged_flight"),"Grounded Abyssal Knight and roster ID untouched")
 print("DEMON_WING_METRIC wing_deg=",wing_span," attack_deg=",attack_span," path_m=",path," min_face_dot=",min_dot)
 print("DEMON_WING_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
