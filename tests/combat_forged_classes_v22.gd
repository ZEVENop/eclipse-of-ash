extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("V22_FORGED_PASS " if ok else "V22_FORGED_FAIL ")+label)
 if not ok:failures+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);await process_frame
 var b:Node3D=g.battle;var h:Node3D=g.hero
 b.creator_allowed=false;b.creator_one_hit=false;b.campaign.chill=false
 var z:float=-87.;var x:float=g.realm.path_x(z)
 g._teleport(Vector3(x,g.realm.height_at(x,z),z));await physics_frame
 var pos:Vector3=h.position
 for cls in ["swordsman","dwarf","mage","elf"]:
  g._select_class(cls);await process_frame
  h.rotation.y=0.;b.cool=0.;b.stamina=100.;b.mana=b.max_mana;b.health=b.max_health
  check(h.visual.scene_file_path.contains("/player_v22/"),cls+" exact newly authored model in main game")
  g.first_person=true;g._update_camera(.016)
  check(is_instance_valid(g.view_weapon) and g.view_weapon.has_meta("authored_weapon") and g.view_weapon.visible and g.fpp_melee.visible,cls+" exact authored weapon visible with FPP arm rig")
  check(g.fpp_melee.get_meta("authentic_hand_parts",0)==2,cls+" both FPP hands derived from actual authored body skin")
  if cls in ["swordsman","dwarf"]:
   check(h.weighted_melee!=null and h.weighted_melee.valid,cls+" actual skinned weapon/rig binding")
   var distance:float=1.50 if cls=="swordsman" else .98
   var target:Node3D=b.spawn_roster("goblin_scout",pos+Vector3(0.,0.,-distance))
   target.health=500.;target.max_health=500.;b._refresh_active_ai(false)
   if not is_instance_valid(target):quit(1);return
   b.strike("strike")
   var sk:Skeleton3D=h.rig.skeleton
   var chest:=sk.find_bone("Chest");var hips:=sk.find_bone("Hips");var q0:=sk.get_bone_pose_rotation(chest);var h0:=sk.get_bone_pose_rotation(hips)
   var front:=0.;var chest_span:=0.;var hips_span:=0.
   for i in range(45):
    b._melee_tick(.016)
    var line:PackedVector3Array=h.weighted_melee.line()
    if line.size()==2:front=minf(front,(line[1]-h.position).z)
    chest_span=maxf(chest_span,rad_to_deg(q0.angle_to(sk.get_bone_pose_rotation(chest))))
    hips_span=maxf(hips_span,rad_to_deg(h0.angle_to(sk.get_bone_pose_rotation(hips))))
   print("V22_FORGED_METRIC ",cls," actual mesh=",g.view_weapon.get_meta("authored_aabb")," front=",front," chest_deg=",chest_span," hips_deg=",hips_span," damage=",500.-target.health)
   check(chest_span>15. and hips_span>9. and front<(-1.15 if cls=="swordsman" else -.75),cls+" full body turns and exact weapon crosses in front")
   check(target.health<500. and b.melee_hit_count==1,cls+" actual blade contact at class weapon range once")
   if cls=="swordsman":
    b.set_guard_input(true)
    for i in range(5):g._update_camera(.016)
    check(is_instance_valid(g.fpp_melee.shield) and g.fpp_melee.shield.visible and g.fpp_melee.guard_blend>.6,"Actual Knight heater shield raises in FPP guard")
    b.set_guard_input(false)
  else:
   check(h.ranged_motion!=null and h.ranged_motion.valid,cls+" class-specific native skeleton cast/bow clip")
   b.aim_direction=Vector3.FORWARD;b.aim_target=pos+Vector3(0.,1.0,-8.)
   var baseline:int=b.shots.size();b.strike("magic" if cls=="mage" else "arrow")
   check(b.ranged_phase()>=0. and b.shots.size()==baseline,cls+" no projectile before actual cast/draw")
   b._ranged_tick(.17);g._update_camera(.016)
   check(b.shots.size()==baseline,cls+" weapon anticipates before release")
   b._ranged_tick(.17)
   if cls=="elf":b._ranged_tick(.035)
   g._update_camera(.016)
   var sk:Skeleton3D=h.rig.skeleton
   var r:Transform3D=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Wrist.R"))
   var axis:Vector3=(r.basis*h.ranged_motion.right_axis).normalized()
   print("V22_FORGED_METRIC ",cls," actual mesh=",g.view_weapon.get_meta("authored_aabb")," forward_axis=",axis," shot_count=",b.shots.size()-baseline)
   check(axis.dot(Vector3.FORWARD)>.72 and b.shots.size()==baseline+1,cls+" real gear points forward and projectile releases once")
   if cls=="elf":
    check(is_instance_valid(h.ranged_motion.string_prop) and not h.ranged_motion.string_prop.visible and h.ranged_motion.top_strand.visible and is_instance_valid(g.fpp_melee.string_top) and not h.ranged_motion.arrow_prop.visible,"Elf native string replaced by live TPP/FPP strands and arrow leaves hand")
   for i in range(28):b._ranged_tick(.016)
   check(b.ranged_phase()<0. and b.shots.size()==baseline+1,cls+" recovery completes without repeated release")
   if cls=="elf":check(h.ranged_motion.string_prop.visible and not h.ranged_motion.top_strand.visible,"Elf static bowstring restored at recovery")
  g.first_person=false
 print("V22_FORGED_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
