extends SkeletonModifier3D
## Both actual hands track the animated oar handles on the real imported rig.
## Original skeletal clips and collision data are left intact.
var sk:Skeleton3D
var actor:Node3D
var skiff:Node3D
var hands:Array[Dictionary]=[]
var engaged:=false
var samples:=0
var grip_errors:Array[float]=[0.,0.]
var axis_alignment:Array[float]=[0.,0.]
var excess:Array[float]=[0.,0.]
var shoulder_relative:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var target_relative:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var planted_errors:Array[float]=[0.,0.]
func configure(a:Node3D,b:Node3D)->bool:
 actor=a;sk=a.rig.skeleton;skiff=b
 for side in ["L","R"]:
  var upper=sk.find_bone("UpperArm."+side);var lower=sk.find_bone("LowerArm."+side);var wrist=sk.find_bone("Wrist."+side)
  var ix=sk.find_bone("Index2."+side);var pk=sk.find_bone("Pinky2."+side);var md=sk.find_bone("Middle2."+side);var md2=sk.find_bone("Middle3."+side)
  if min(upper,lower,wrist,ix,pk,md,md2)<0:return false
  var wr=sk.get_bone_global_rest(wrist).affine_inverse()
  var x=wr*sk.get_bone_global_rest(ix).origin;var p=wr*sk.get_bone_global_rest(pk).origin;var m=wr*sk.get_bone_global_rest(md).origin;var m2=wr*sk.get_bone_global_rest(md2).origin
  var axis:Vector3=(x-p).normalized()
  if axis.length_squared()<.9:return false
  var center:Vector3=(x+p+m)/3.+(m2-m)*.20
  hands.append({"upper":upper,"lower":lower,"wrist":wrist,"axis":axis,"center":center,"side":side})
 return true
func _turn(idx:int,q:Quaternion):
 var parent=sk.get_bone_parent(idx)
 var parent_pose:Basis=sk.get_bone_global_pose(parent).basis if parent>=0 else Basis.IDENTITY
 var curr:Basis=sk.get_bone_global_pose(idx).basis
 sk.set_bone_pose_rotation(idx,(parent_pose.inverse()*Basis(q)*curr).orthonormalized().get_rotation_quaternion())
 sk.force_update_all_bone_transforms()
func _plant_leg(side:String,i:int):
 var hip=sk.find_bone("UpperLeg."+side);var knee=sk.find_bone("LowerLeg."+side);var ankle=sk.find_bone("Foot."+side)
 if min(hip,knee,ankle)<0:return
 var h:Vector3=sk.get_bone_global_pose(hip).origin
 var k:Vector3=sk.get_bone_global_pose(knee).origin
 var f:Vector3=sk.get_bone_global_pose(ankle).origin
 var l1=h.distance_to(k);var l2=k.distance_to(f)
 var leg_local:Vector3=sk.get_bone_global_pose(knee).basis.inverse()*(f-k)
 if minf(l1,l2)<.000001:return
 var sign_:float=-1. if i==0 else 1.
 var wish_world:Vector3=skiff.body.to_global(Vector3(sign_*.22,-.12,-.43))
 var target:Vector3=sk.to_local(wish_world)
 var delta=target-h;var dir=delta.normalized();var d=clampf(delta.length(),absf(l1-l2)+.000001,l1+l2-.000001)
 var along=(l1*l1-l2*l2+d*d)/(2.*d);var lift=sqrt(maxf(0.,l1*l1-along*along))
 # Knees point forward toward the bow, not into the boat wall.
 var pole:Vector3=sk.global_basis.inverse()*(-actor.global_basis.z+actor.global_basis.x*sign_*.12)
 pole=(pole-dir*pole.dot(dir)).normalized()
 var joint:Vector3=h+dir*along+pole*lift
 _turn(hip,Quaternion((k-h).normalized(),(joint-h).normalized()))
 var k2=sk.get_bone_global_pose(knee).origin
 var leg_dir:Vector3=(sk.get_bone_global_pose(knee).basis*leg_local).normalized()
 _turn(knee,Quaternion(leg_dir,(h+dir*d-k2).normalized()))
 # Sole orientation based on native rest foot relative to actor frame.
 var rest_basis=sk.get_bone_global_rest(ankle).basis
 var parent:int=sk.get_bone_parent(ankle)
 var parent_pose:Transform3D=sk.get_bone_global_pose(parent) if parent>=0 else Transform3D.IDENTITY
 if parent!=knee:sk.set_bone_pose_position(ankle,parent_pose.affine_inverse()*(h+dir*d))
 sk.set_bone_pose_rotation(ankle,(parent_pose.basis.inverse()*rest_basis).orthonormalized().get_rotation_quaternion())
 sk.force_update_all_bone_transforms()
 planted_errors[i]=sk.to_global(sk.get_bone_global_pose(ankle).origin).distance_to(wish_world)
func _process_modification():
 if not engaged or not is_instance_valid(actor) or not is_instance_valid(skiff) or not skiff.onboard:return
 _plant_leg("L",0);_plant_leg("R",1)
 var targets:Array[Node3D]=[skiff.port,skiff.starboard]
 for i in range(2):
  var h=hands[i];var upper:int=h.upper;var lower:int=h.lower;var wrist:int=h.wrist
  var target_world:Vector3=targets[i].to_global(skiff.grip_offsets[i])
  var grip:Vector3=sk.to_local(target_world)
  var axis:Vector3=(sk.global_basis.inverse()*targets[i].global_basis.x).normalized()
  var wb:Basis=sk.get_bone_global_pose(wrist).basis
  var current_axis:Vector3=(wb*h.axis).normalized()
  if current_axis.dot(axis)<0.:axis=-axis
  var desired:Basis=Basis(Quaternion(current_axis,axis).normalized())*wb
  var target:Vector3=grip-desired*h.center
  var shoulder:Vector3=sk.get_bone_global_pose(upper).origin
  var elbow:Vector3=sk.get_bone_global_pose(lower).origin
  var hand:Vector3=sk.get_bone_global_pose(wrist).origin
  var l1=shoulder.distance_to(elbow);var l2=elbow.distance_to(hand)
  if minf(l1,l2)<.000001:continue
  var delta=target-shoulder;var dir=delta.normalized()
  excess[i]=maxf(0.,delta.length()-l1-l2)*sk.global_basis.get_scale().x
  shoulder_relative[i]=skiff.body.to_local(sk.to_global(shoulder))
  target_relative[i]=skiff.body.to_local(target_world)
  var d=clampf(delta.length(),absf(l1-l2)+.000001,l1+l2-.000001)
  var along=(l1*l1-l2*l2+d*d)/(2.*d)
  var lift=sqrt(maxf(0.,l1*l1-along*along))
  var side_sign:float=-1. if i==0 else 1.
  var pole:Vector3=sk.global_basis.inverse()*(actor.global_basis.x*side_sign*.55+Vector3.DOWN*.65+actor.global_basis.z*.35)
  pole=(pole-dir*pole.dot(dir)).normalized()
  if pole.length_squared()<.001:pole=((elbow-shoulder)-dir*(elbow-shoulder).dot(dir)).normalized()
  var joint=shoulder+dir*along+pole*lift
  _turn(upper,Quaternion((elbow-shoulder).normalized(),(joint-shoulder).normalized()))
  var e2=sk.get_bone_global_pose(lower).origin;var h2=sk.get_bone_global_pose(wrist).origin
  _turn(lower,Quaternion((h2-e2).normalized(),(shoulder+dir*d-e2).normalized()))
  var parent_basis=sk.get_bone_global_pose(lower).basis
  sk.set_bone_pose_rotation(wrist,(parent_basis.inverse()*desired).orthonormalized().get_rotation_quaternion())
  sk.force_update_all_bone_transforms()
  var curl_axis:Vector3=(sk.get_bone_global_pose(wrist).basis*Vector3.RIGHT).normalized()
  for finger in ["Index","Middle","Ring","Pinky"]:
   var f2=sk.find_bone(finger+"2."+h.side);var f3=sk.find_bone(finger+"3."+h.side)
   if f2>=0:_turn(f2,Quaternion(curl_axis,-.60*side_sign))
   if f3>=0:_turn(f3,Quaternion(curl_axis,-.42*side_sign))
  var wp=sk.get_bone_global_pose(wrist)
  grip_errors[i]=(sk.global_transform*(wp*h.center)).distance_to(target_world)
  axis_alignment[i]=absf((sk.global_basis*wp.basis*h.axis).normalized().dot(targets[i].global_basis.x.normalized()))
 samples+=1
