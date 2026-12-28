extends SkeletonModifier3D
## The original imported locomotion/attack clips are unchanged. While the
## guided Knight explores on foot, neck/head turns gently towards the actual
## camera direction, bounded to a believable pose. No root rotation or movement.
var actor:Node3D
var sk:Skeleton3D
var neck:int=-1
var head:int=-1
var wanted_yaw:=0.
var wanted_pitch:=0.
var yaw:=0.
var pitch:=0.
var enabled:=false
var measured_yaw:=0.
var measured_pitch:=0.
var modified_frames:int=0
const MAX_YAW:float=deg_to_rad(52.)
const MAX_PITCH:float=deg_to_rad(19.)
func configure(a:Node3D)->bool:
 actor=a;sk=a.rig.skeleton
 neck=sk.find_bone("Neck");head=sk.find_bone("Head")
 return neck>=0 and head>=0 and sk.get_bone_parent(head)==neck
func set_attention(world_direction:Vector3,on:bool)->void:
 enabled=on
 if not on or not is_instance_valid(actor) or world_direction.length_squared()<.000001:
  wanted_yaw=0.;wanted_pitch=0.;return
 var local:Vector3=(actor.global_basis.orthonormalized().inverse()*world_direction.normalized()).normalized()
 # Look behind only to the limit of the neck, no impossible head spin.
 wanted_yaw=clampf(atan2(-local.x,-local.z),-MAX_YAW,MAX_YAW)
 wanted_pitch=clampf(asin(clampf(local.y,-1.,1.)),-MAX_PITCH,MAX_PITCH)
func _turn(idx:int,q:Quaternion)->void:
 var parent:int=sk.get_bone_parent(idx)
 var parent_basis:Basis=sk.get_bone_global_pose(parent).basis if parent>=0 else Basis.IDENTITY
 var pos:Basis=sk.get_bone_global_pose(idx).basis
 sk.set_bone_pose_rotation(idx,(parent_basis.inverse()*Basis(q)*pos).orthonormalized().get_rotation_quaternion())
 sk.force_update_all_bone_transforms()
func _process_modification()->void:
 if not is_instance_valid(actor) or not is_instance_valid(sk) or neck<0 or head<0:return
 # Tight scope: no overrides while the animation has authored action timing.
 var allowed:bool=enabled and not actor.using_mount_pose and not actor.seated_wardrobe and not actor.rig.action_locked and actor.rig.current_state in ["idle","walk","run","ready"]
 var dt:float=clampf(get_process_delta_time(),.0,.08)
 var mix_:float=1.-exp(-dt*9.)
 yaw=lerpf(yaw,wanted_yaw if allowed else 0.,mix_)
 pitch=lerpf(pitch,wanted_pitch if allowed else 0.,mix_)
 if not allowed:
  # No alteration at all during attacks, rolls, guard, rest or mounted.
  measured_yaw=0.;measured_pitch=0.;return
 if absf(yaw)+absf(pitch)<.0001:return
 var up:Vector3=(sk.global_basis.inverse()*actor.global_basis.orthonormalized().y).normalized()
 var right:Vector3=(sk.global_basis.inverse()*actor.global_basis.orthonormalized().x).normalized()
 var before:Quaternion=sk.get_bone_global_pose(head).basis.orthonormalized().get_rotation_quaternion()
 _turn(neck,Quaternion(up,yaw*.28)*Quaternion(right,pitch*.28))
 _turn(head,Quaternion(up,yaw*.72)*Quaternion(right,pitch*.72))
 var after:Quaternion=sk.get_bone_global_pose(head).basis.orthonormalized().get_rotation_quaternion()
 # Store actual resulting angular change in the post-animation modifier,
 # not merely the requested target. Tests can read it after render.
 var delta:Quaternion=after*before.inverse()
 var angle:float=delta.get_angle()
 if angle>PI:angle=TAU-angle
 var axis:Vector3=delta.get_axis() if angle>.0001 else Vector3.ZERO
 measured_yaw=angle*axis.dot(up)
 measured_pitch=angle*axis.dot(right)
 modified_frames+=1
