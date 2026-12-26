extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("V22_CLASSES_PASS " if ok else "V22_CLASSES_FAIL ")+label)
 if not ok:failures+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);await process_frame
 var b:Node3D=g.battle;var h:Node3D=g.hero
 b.creator_allowed=true;b.creator_one_hit=false
 for cls in ["monster","dwarf"]:
  g._select_class(cls);h.rotation.y=0.;b.cool=0.
  check(h.weighted_melee!=null and h.weighted_melee.valid,cls+" real original weapon binding")
  if h.weighted_melee==null:continue
  b.strike("strike")
  var sk:Skeleton3D=h.rig.skeleton
  var chest:=sk.find_bone("Chest");var hips:=sk.find_bone("Hips");var knee:=sk.find_bone("LowerLeg.L")
  var q0:=sk.get_bone_pose_rotation(chest);var h0:=sk.get_bone_pose_rotation(hips);var k0:=sk.get_bone_pose_rotation(knee)
  var front:=0.;var chest_span:=0.;var hips_span:=0.;var knee_span:=0.
  for i in range(38):
   b._melee_tick(.016)
   var line:PackedVector3Array=h.weighted_melee.line()
   if line.size()==2:front=minf(front,(line[1]-h.position).z)
   chest_span=maxf(chest_span,rad_to_deg(q0.angle_to(sk.get_bone_pose_rotation(chest))))
   hips_span=maxf(hips_span,rad_to_deg(h0.angle_to(sk.get_bone_pose_rotation(hips))))
   knee_span=maxf(knee_span,rad_to_deg(k0.angle_to(sk.get_bone_pose_rotation(knee))))
  print("V22_CLASSES_METRIC ",cls," chest_deg=",chest_span," hips_deg=",hips_span," knee_deg=",knee_span," front=",front)
  check(chest_span>15.0 and hips_span>9. and knee_span>5. and front<-.75,cls+" weapon, chest, hips, knee actually moving")
  b._cancel_melee()
  g.first_person=true;g._update_camera(.016);check(g.fpp_melee.visible and g.view_weapon.visible,cls+" FPP original class weapon and armored hand")
  g.first_person=false
 g._select_class("mage")
 check(h.weighted_melee==null,"Class change removes old skeleton binding; ranged class stays safe")
 g._select_class("monster");h.anim(.016,true,1.,true,1.7)
 b.cool=0.;b.strike("strike")
 check(h.using_mount_pose and not b.melee_live and h.rig.current_state=="mounted_attack","Mounted attack remains native seated motion")
 b._cancel_melee();h.anim(.016,false,1.,false,0.)
 if is_instance_valid(g.creator_editor):
  g.creator_editor.flying=true
  b.cool=0.;b.strike("strike")
  for i in range(4):g.creator_editor.flight_tick(.016)
  check(b.melee_phase()>0. and h.rig.current_state.begins_with("melee_"),"Creator flight runs real attack progression")
 print("V22_CLASSES_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
