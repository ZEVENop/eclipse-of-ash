extends SceneTree
const Driver=preload("res://combat/rig_driver.gd")
var failures:=0
func check(ok:bool,msg:String):
 print(("DRAGON22_PASS " if ok else "DRAGON22_FAIL ")+msg)
 if not ok:failures+=1
func _initialize():call_deferred("run")
func run():
 for slug in ["b05_29_frost_wyvern_ice_dragon","b05_30_ember_dragon_fire_dragon","b05_31_black_onyx_dragon"]:
  var scene:PackedScene=load("res://assets/actors/"+slug+".glb")
  var one:Node3D=scene.instantiate();root.add_child(one)
  var t:=Time.get_ticks_usec();var r1=Driver.new().bind(one,"dragon");var first:=Time.get_ticks_usec()-t
  var two:Node3D=scene.instantiate();root.add_child(two);two.scale=Vector3.ONE*1.8;two.rotation.y=.7;two.position.x=12.
  t=Time.get_ticks_usec();var r2=Driver.new().bind(two,"dragon");var second:=Time.get_ticks_usec()-t
  var p1:AnimationPlayer=r1.player;var p2:AnimationPlayer=r2.player
  check(p1.get_animation_library("dragon_pose_runtime")==p2.get_animation_library("dragon_pose_runtime") and p1.get_animation_library("dragon_air_runtime")==p2.get_animation_library("dragon_air_runtime"),slug+" shared immutable native flight resources")
  print("DRAGON_BIND_MS ",slug," cold=",first/1000.," warm=",second/1000.)
  check(second<first*.90,slug+" warm-spawn cache reduces expensive animation baking")
  p1.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL;p2.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
  r1.play_state("fly",0.,0.,true);r2.play_state("fly",0.,0.,true)
  p1.seek(.55,true);p2.seek(1.18,true);var sk1:Skeleton3D=r1.skeleton;var sk2:Skeleton3D=r2.skeleton
  sk1.force_update_all_bone_transforms();sk2.force_update_all_bone_transforms()
  var bone:=sk1.find_bone("wing_upper.L")
  check(sk1.get_bone_pose_rotation(bone).angle_to(sk2.get_bone_pose_rotation(bone))>.65,slug+" different dragons retain independent wing stroke phase")
  var q2:=sk2.get_bone_pose_rotation(bone);p1.seek(2.5,true);sk1.force_update_all_bone_transforms()
  check(q2.is_equal_approx(sk2.get_bone_pose_rotation(bone)),slug+" independent playback when another actor advances")
  var fly:Animation=p1.get_animation(r1.animation_for("fly"));var joint:="wing_finger2.L";var j:=sk1.find_bone(joint)
  var max_change:=0.;var q0:=Quaternion.IDENTITY
  for i in range(40):
   p1.seek(float(i)*fly.length/39.,true);sk1.force_update_all_bone_transforms()
   var q:=sk1.get_bone_pose_rotation(j)
   if i>0:max_change=maxf(max_change,q0.angle_to(q))
   q0=q
  check(max_change>.005 and max_change<.35,slug+" continuous wing-rib flex with bounded per-sample change %.3f"%max_change)
  r1.dragon_airborne=true;r1.release_action();r1.play_state("fly",0.,0.,true);p1.seek(.2,true)
  r1.trigger("attack");p1.advance(.18);var attack:Animation=p1.get_animation(p1.current_animation)
  var jaw:=sk1.find_bone("jaw_lower")
  p1.seek(0.,true);sk1.force_update_all_bone_transforms();var jaw_a:=sk1.get_bone_pose_rotation(jaw);var wing_a:=sk1.get_bone_pose_rotation(bone)
  var max_jaw:=0.;var max_wing:=0.
  for i in range(30):
   p1.seek(attack.length*float(i)/29.,true);sk1.force_update_all_bone_transforms()
   max_jaw=maxf(max_jaw,jaw_a.angle_to(sk1.get_bone_pose_rotation(jaw)));max_wing=maxf(max_wing,wing_a.angle_to(sk1.get_bone_pose_rotation(bone)))
  check(max_jaw>.15 and max_wing>.15,slug+" real jaw opens while wings keep powered animation %.3f/%.3f"%[max_jaw,max_wing])
  one.queue_free();two.queue_free();await process_frame
 var wyrm:Node3D=load("res://assets/actors/b08_48_abyssal_wyrm.glb").instantiate();root.add_child(wyrm)
 var rig=Driver.new().bind(wyrm,"pedestrian")
 var p:AnimationPlayer=rig.player;var sk:Skeleton3D=rig.skeleton;p.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 rig.play_state("walk",0.,0.,true);var clip:Animation=p.get_animation(p.current_animation);var w:=sk.find_bone("wing.L");p.seek(0.,true);var a:=sk.get_bone_pose_rotation(w);var motion:=0.
 for i in range(30):p.seek(float(i)*clip.length/29.,true);motion=maxf(motion,a.angle_to(sk.get_bone_pose_rotation(w)))
 check(motion>.3,"Abyssal Wyrm native locomotion has actual wing motion %.3f radians"%motion)
 print("DRAGON22_RESULT ",failures," cache hits ",Driver.dragon_cache_hits);quit(failures)
