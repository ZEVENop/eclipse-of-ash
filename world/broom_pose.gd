extends RefCounted
## The source witch rig only has standing locomotion. Keep its actual bones and
## cast animation, then place both leg chains into a seated, astride pose.
static func _dir(sk:Skeleton3D,actor:Node3D,v:Vector3)->Vector3:
 return (sk.global_transform.basis.inverse()*actor.global_transform.basis*v).normalized()
static func _aim(t:Transform3D,from:Vector3,to:Vector3)->Transform3D:
 if from.length()<.0001 or to.length()<.0001:return t
 var q:=Quaternion(from.normalized(),to.normalized())
 return Transform3D(Basis(q)*t.basis,t.origin)
static func _limb(sk:Skeleton3D,a:Node3D,upper:String,lower:String,end:String,upper_direction:Vector3,lower_direction:Vector3)->void:
 var ui:=sk.find_bone(upper);var li:=sk.find_bone(lower);var ei:=sk.find_bone(end)
 if ui<0 or li<0 or ei<0:return
 var u:Transform3D=sk.get_bone_global_pose(ui);var l:Transform3D=sk.get_bone_global_pose(li);var e:Transform3D=sk.get_bone_global_pose(ei)
 var new_u:=_aim(u,l.origin-u.origin,_dir(sk,a,upper_direction))
 var l_local:=u.affine_inverse()*l;var e_local:=l.affine_inverse()*e
 var knee:=new_u*l_local;var end_before:=knee*e_local
 var new_l:=_aim(knee,end_before.origin-knee.origin,_dir(sk,a,lower_direction))
 var new_e:=new_l*e_local
 # Preserve foot/hand orientation while moving it to the end of the bent limb.
 new_e.basis=e.basis
 sk.set_bone_global_pose_override(ui,new_u,1.0,true)
 sk.set_bone_global_pose_override(li,new_l,1.0,true)
 sk.set_bone_global_pose_override(ei,new_e,1.0,true)
static func apply(a:Node3D,casting:bool=false)->void:
 if not a.rig or not is_instance_valid(a.rig.skeleton):return
 if OS.has_feature("mobile"):
  var now:=Time.get_ticks_msec()
  if now-int(a.get_meta("broom_pose_tick",-1000))<65 and casting==bool(a.get_meta("broom_casting",false)):return
  a.set_meta("broom_pose_tick",now);a.set_meta("broom_casting",casting)
 var sk:Skeleton3D=a.rig.skeleton
 sk.clear_bones_global_pose_override()
 sk.force_update_all_bone_transforms()
 for side in ["L","R"]:
  var sign_:float=-1.0 if side=="L" else 1.0
  _limb(sk,a,"UpperLeg."+side,"LowerLeg."+side,"Foot."+side,Vector3(sign_*.38,-.18,-1),Vector3(sign_*.08,-1,.52))
  if not casting:_limb(sk,a,"UpperArm."+side,"LowerArm."+side,"Wrist."+side,Vector3(-sign_*.18,-.84,-.50),Vector3(-sign_*.50,-.46,-.80))
  else:
   for n in ["UpperArm.","LowerArm.","Wrist."]:
    var idx:=sk.find_bone(n+side)
    if idx>=0:sk.set_bone_global_pose_override(idx,Transform3D.IDENTITY,0.0,false)
 sk.force_update_all_bone_transforms()
 var broom:Node3D=a.get_meta("broom",null)
 var hip_idx:=sk.find_bone("Hips")
 if is_instance_valid(broom) and hip_idx>=0:
  var hip:Vector3=a.to_local(sk.global_transform*sk.get_bone_global_pose(hip_idx).origin)
  broom.position=Vector3(hip.x,hip.y-.15*float(a.get_meta("broom_scale",1.0)),hip.z+.03)
