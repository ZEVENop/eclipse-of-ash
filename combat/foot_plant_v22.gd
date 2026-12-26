extends SkeletonModifier3D
## Post-animation foot planting for the playable humanoids. Existing authored
## walk/run cycles keep their stride and cadence; only low, backward-moving
## contact portions receive a small world-space IK correction. No root motion.
var actor:Node3D
var rig:RefCounted
var sk:Skeleton3D
var masks:Dictionary={}
var locks:Dictionary={}
var releasing:Dictionary={}
var contact_count:=0
var correction_peak:=0.
var before_error_sum:=0.
var after_error_sum:=0.
const SAMPLES:=72
const SIDES:=["L","R"]

func configure(a:Node3D)->void:
 actor=a;rig=a.rig;sk=rig.skeleton
 var player:AnimationPlayer=rig.player
 for state in ["walk","run"]:
  var clip_name:StringName=rig.animation_for(state)
  if clip_name.is_empty():continue
  var clip:Animation=player.get_animation(clip_name)
  player.play(clip_name,0.,1.);player.pause()
  var poses:Dictionary={"L":[],"R":[]}
  for i in range(SAMPLES):
   player.seek(clip.length*float(i)/SAMPLES,true);sk.force_update_all_bone_transforms()
   for side in SIDES:
    var idx:=sk.find_bone("Foot."+side)
    if idx>=0:
     var world:Vector3=(sk.global_transform*sk.get_bone_global_pose(idx)).origin
     poses[side].append(actor.to_local(world))
  for side in SIDES:
   var feet:Array=poses[side]
   if feet.size()!=SAMPLES:continue
   var low:=INF
   for p:Vector3 in feet:low=minf(low,p.y)
   var mask:=PackedByteArray();mask.resize(SAMPLES)
   for i in range(SAMPLES):
    var curr:Vector3=feet[i]
    var prev:Vector3=feet[posmod(i-1,SAMPLES)]
    var next:Vector3=feet[(i+1)%SAMPLES]
    # True stance is low shoe position AND moving backward relative to
    # the advancing body. Avoid locking swing touchdown or lifted toes.
    if curr.y<low+(.045 if state=="run" else .060) and next.z-prev.z>.001:mask[i]=1
   masks[state+side]=mask
 player.stop();rig.release_action();rig.play_state("idle",0.,.07,true)
 reset_locks()

func reset_locks()->void:locks.clear();releasing.clear()

func _rotate(idx:int,turn:Quaternion)->void:
 var parent:int=sk.get_bone_parent(idx)
 var parent_basis:Basis=sk.get_bone_global_pose(parent).basis if parent>=0 else Basis.IDENTITY
 var local:Basis=parent_basis.inverse()*Basis(turn)*sk.get_bone_global_pose(idx).basis
 sk.set_bone_pose_rotation(idx,local.orthonormalized().get_rotation_quaternion())
 sk.force_update_all_bone_transforms()

func _solve(side:String,wish_world:Vector3)->void:
 var hip:=sk.find_bone("UpperLeg."+side);var knee:=sk.find_bone("LowerLeg."+side);var foot:=sk.find_bone("Foot."+side)
 # Some imported rigs place the foot as a sibling of lowerleg. Actual
 # humanoid hierarchy verified; skip any incompatible rig safely.
 if hip<0 or knee<0 or foot<0:return
 if sk.get_bone_parent(knee)!=hip:return
 var h:Vector3=sk.get_bone_global_pose(hip).origin
 var k:Vector3=sk.get_bone_global_pose(knee).origin
 var f:Vector3=sk.get_bone_global_pose(foot).origin
 var foot_basis:Basis=sk.get_bone_global_pose(foot).basis
 var leg_local:Vector3=sk.get_bone_global_pose(knee).basis.inverse()*(f-k)
 var target:Vector3=sk.global_transform.affine_inverse()*wish_world
 var delta:Vector3=target-h;var l1:float=h.distance_to(k);var l2:float=k.distance_to(f)
 if l1<.00001 or l2<.00001 or delta.length_squared()<.00000001:return
 var dir:=delta.normalized();var dist:=clampf(delta.length(),absf(l1-l2)+.00001,l1+l2-.00001)
 var along:float=(l1*l1-l2*l2+dist*dist)/(2.*dist)
 var height:float=sqrt(maxf(0.,l1*l1-along*along))
 # Preserve the native knee bend plane, so the boot never flips.
 var pole:Vector3=(k-h)-dir*(k-h).dot(dir)
 if pole.length_squared()<.00000001:pole=(sk.global_basis.inverse()*actor.global_basis*Vector3.FORWARD)
 pole=pole.normalized()
 var joint:Vector3=h+dir*along+pole*height
 _rotate(hip,Quaternion((k-h).normalized(),(joint-h).normalized()))
 var k2:Vector3=sk.get_bone_global_pose(knee).origin
 var leg_dir:Vector3=(sk.get_bone_global_pose(knee).basis*leg_local).normalized()
 _rotate(knee,Quaternion(leg_dir,(h+dir*dist-k2).normalized()))
 # Original imported Foot controls are ROOT siblings, not children of
 # LowerLeg. Update that control position and keep its existing orientation
 # so the boot and toe move with the solved leg, rather than separating.
 var parent:int=sk.get_bone_parent(foot)
 var parent_pose:Transform3D=sk.get_bone_global_pose(parent) if parent>=0 else Transform3D.IDENTITY
 if parent!=knee:sk.set_bone_pose_position(foot,parent_pose.affine_inverse()*(h+dir*dist))
 sk.set_bone_pose_rotation(foot,(parent_pose.basis.inverse()*foot_basis).orthonormalized().get_rotation_quaternion())
 sk.force_update_all_bone_transforms()

func _process_modification()->void:
 if not is_instance_valid(actor) or not actor.foot_plant_enabled or not is_instance_valid(sk) or rig.current_state not in ["walk","run"] or rig.action_locked or actor.using_mount_pose:
  reset_locks();return
 var state:String=rig.current_state
 var length:float=rig.player.current_animation_length
 if length<=.001:return
 var phase:int=posmod(floori(rig.player.current_animation_position/length*SAMPLES),SAMPLES)
 for side in SIDES:
  var key:String=state+side
  if not masks.has(key):continue
  var idx:=sk.find_bone("Foot."+side)
  if idx<0:continue
  var raw:Vector3=(sk.global_transform*sk.get_bone_global_pose(idx)).origin
  var stance:bool=masks[key][phase]!=0
  if not stance:
   if locks.has(side):
    var age:float=float(releasing.get(side,0.))+clampf(get_process_delta_time(),.006,.05)
    releasing[side]=age
    if age<.075:
     var old:Vector3=locks[side]
     var release_offset:=Vector3(old.x-raw.x,0.,old.z-raw.z).limit_length(.10)
     _solve(side,raw+release_offset*(1.-smoothstep(0.,.075,age))*.92)
    else:locks.erase(side);releasing.erase(side)
   continue
  releasing.erase(side)
  if not locks.has(side):locks[side]=raw
  var anchor:Vector3=locks[side]
  var offset:=Vector3(anchor.x-raw.x,0.,anchor.z-raw.z)
  if offset.length()>.31:
   locks[side]=raw;continue
  # Never extend the leg unnaturally or counteract the physics body.
  var corrected:Vector3=raw+offset.limit_length(.15 if state=="run" else .12)*.92
  _solve(side,corrected)
  var actual:Vector3=(sk.global_transform*sk.get_bone_global_pose(idx)).origin
  contact_count+=1;correction_peak=maxf(correction_peak,raw.distance_to(actual))
  before_error_sum+=offset.length()
  after_error_sum+=Vector2(actual.x-anchor.x,actual.z-anchor.z).length()
