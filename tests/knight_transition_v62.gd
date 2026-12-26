extends SceneTree
var fails:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("TRANSITION62_","PASS" if ok else "FAIL"," ",msg)
 if not ok:fails+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);await physics_frame;g.set_physics_process(false);g._select_class("swordsman");await process_frame
 var h:Node3D=g.hero;var m=h.weighted_melee;var sk:Skeleton3D=h.rig.skeleton
 check(m.valid and m.knight_long_blade,"native Knight long sword")
 var states:Array[String]=["idle","walk","run"]
 for mode in range(3):
  h.rig.release_action();h.rig.play_state(states[mode],2.2 if mode==1 else (5.5 if mode==2 else 0.),0.,true);h.rig.player.seek(.13,true);sk.force_update_all_bone_transforms()
  var before:Array[Quaternion]=[];var positions:=PackedVector3Array()
  for i in range(sk.get_bone_count()):before.append(sk.get_bone_pose_rotation(i));positions.append(sk.get_bone_pose_position(i))
  check(m.start(mode),"actual authored mode "+str(mode)+" starts")
  var jump:=0.;var posjump:=0.
  for i in range(sk.get_bone_count()):jump=maxf(jump,before[i].angle_to(sk.get_bone_pose_rotation(i)));posjump=maxf(posjump,positions[i].distance_to(sk.get_bone_pose_position(i)))
  check(jump<.012 and posjump<.001,"zero input pose pop in actual "+states[mode]+" stance")
  var before_line:PackedVector3Array=m.line();m.seek(m.duration_for(mode)*.5)
  var contact_line:PackedVector3Array=m.line();var contact_move:float=contact_line[1].distance_to(before_line[1])
  check(contact_move>.35,"real native blade still moves through contact")
  m.seek(m.duration_for(mode));var endjump:=0.
  for i in range(sk.get_bone_count()):endjump=maxf(endjump,before[i].angle_to(sk.get_bone_pose_rotation(i)))
  check(endjump<.012,"recovery returns to actual previous stance")
  print("TRANSITION62_METRIC mode=",mode," entry_rad=",jump," contact_tip_m=",contact_move," recovery_rad=",endjump)
  m.finish()
 print("TRANSITION62_RESULT ",fails)
 g.queue_free();await process_frame;quit(fails)
