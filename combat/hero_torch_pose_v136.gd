extends SkeletonModifier3D
## Original Emberbrand on the real left wrist. Optional exploration item,
## no damage/physics/animation clip changes. Original shield is restored
## on every interrupt. One small warm light, no shadow allocation.
const TorchModel=preload("res://assets/actors/player_v22/emberbrand.glb")
const FireSource=preload("res://world/bonfire.gd")
var actor:Node3D
var sk:Skeleton3D
var upper:int=-1
var lower:int=-1
var wrist:int=-1
var index1:int=-1
var pinky1:int=-1
var mid1:int=-1
var mid2:int=-1
var shield:MeshInstance3D
var old_shield_visibility:=true
var grip:BoneAttachment3D
var torch_root:Node3D
var flame:MeshInstance3D
var lamp:OmniLight3D
var holding:=false
var grip_axis_local:=Vector3.UP
var grip_center_local:=Vector3.ZERO
var wrist_scale:=1.
var clock:=0.
var correction_count:=0
var wrist_error:=0.
var torch_up_dot:=0.
func configure(a:Node3D)->bool:
 actor=a;sk=a.rig.skeleton
 upper=sk.find_bone("UpperArm.L");lower=sk.find_bone("LowerArm.L");wrist=sk.find_bone("Wrist.L")
 index1=sk.find_bone("Index2.L");pinky1=sk.find_bone("Pinky2.L");mid1=sk.find_bone("Middle2.L");mid2=sk.find_bone("Middle3.L")
 if min(upper,lower,wrist,index1,pinky1,mid1,mid2)<0:return false
 if sk.get_bone_parent(lower)!=upper or sk.get_bone_parent(wrist)!=lower:return false
 shield=a.visual.find_child("KnightHeaterShield",true,false) as MeshInstance3D
 var wr:Transform3D=sk.get_bone_global_rest(wrist).affine_inverse()
 var ix:Vector3=wr*sk.get_bone_global_rest(index1).origin
 var pk:Vector3=wr*sk.get_bone_global_rest(pinky1).origin
 var md:Vector3=wr*sk.get_bone_global_rest(mid1).origin
 var md2:Vector3=wr*sk.get_bone_global_rest(mid2).origin
 grip_center_local=(ix+pk+md)/3.+(md2-md)*.20+Vector3(0.,0.,-.00022)
 grip_axis_local=(ix-pk).normalized()
 if grip_axis_local.length_squared()<.9:return false
 var world_basis:Basis=(sk.global_transform*sk.get_bone_global_rest(wrist)).basis
 wrist_scale=world_basis.get_scale().abs().x
 if wrist_scale<.00001:return false
 return is_instance_valid(shield)
func _make_emberbrand():
 if is_instance_valid(grip):return
 grip=BoneAttachment3D.new();grip.name="EmberbrandLeftWrist";grip.bone_name="Wrist.L"
 sk.add_child(grip)
 torch_root=Node3D.new();torch_root.name="EmberbrandGrip"
 grip.add_child(torch_root)
 # Imported skeleton is scaled; the authored model is in actual metres.
 var x:Vector3=grip_axis_local.cross(Vector3(.1,.9,.3)).normalized()
 if x.length_squared()<.01:x=grip_axis_local.cross(Vector3.RIGHT).normalized()
 var z:Vector3=x.cross(grip_axis_local).normalized()
 torch_root.transform=Transform3D(Basis(x,grip_axis_local,z).scaled(Vector3.ONE/wrist_scale),grip_center_local)
 var prop:Node3D=TorchModel.instantiate()
 torch_root.add_child(prop)
 # Crossed tapered procedural flame ribbons already developed for the
 # game's original bonfire, scaled to handheld torch. One surface.
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for angle:float in [0.,PI*.333,PI*.667]:
  var axis:=Vector3(cos(angle),0,sin(angle))*.13
  var floor:=Vector3.DOWN*.19
  var roof:=Vector3.UP*.19
  var ps:Array[Vector3]=[floor-axis,floor+axis,roof+axis,roof-axis]
  var uv:Array[Vector2]=[Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)]
  for i in [0,1,2,0,2,3]:
   st.set_uv(uv[i]);st.add_vertex(ps[i])
 st.generate_normals()
 flame=MeshInstance3D.new();flame.name="EmberbrandLivingFlame";flame.mesh=st.commit()
 var shader:=Shader.new();shader.code=FireSource.LIVING_FLAME_SHADER
 var mat:=ShaderMaterial.new();mat.shader=shader;mat.set_shader_parameter("seed",4.19)
 flame.material_override=mat;flame.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 # Torch head bound at .45m; flame base begins just above it.
 flame.position=Vector3(0,.57,0);torch_root.add_child(flame)
 lamp=OmniLight3D.new();lamp.name="EmberbrandWarmLight"
 lamp.light_color=Color(1.,.54,.19);lamp.light_energy=1.7;lamp.omni_range=4.8;lamp.omni_attenuation=1.37;lamp.shadow_enabled=false
 lamp.position=Vector3(0,.60,0);torch_root.add_child(lamp)
 grip.hide()
func set_holding(on:bool)->void:
 if on and not is_instance_valid(grip):_make_emberbrand()
 if on==holding:return
 holding=on
 if is_instance_valid(grip):grip.visible=on
 if is_instance_valid(shield):
  if on:
   old_shield_visibility=shield.visible;shield.hide()
  else:shield.visible=old_shield_visibility
 if on:clock=0.
func _turn(idx:int,q:Quaternion)->void:
 var parent:int=sk.get_bone_parent(idx)
 var parent_pose:Basis=sk.get_bone_global_pose(parent).basis if parent>=0 else Basis.IDENTITY
 var curr:Basis=sk.get_bone_global_pose(idx).basis
 sk.set_bone_pose_rotation(idx,(parent_pose.inverse()*Basis(q)*curr).orthonormalized().get_rotation_quaternion())
 sk.force_update_all_bone_transforms()
func _process_modification()->void:
 if not holding or not is_instance_valid(actor) or not is_instance_valid(sk):return
 # Real 2-bone elbow solve, authored base clips remain intact. Left hand
 # is close to the breastplate with flame held away from the face.
 var shoulder:Vector3=sk.get_bone_global_pose(upper).origin
 var elbow:Vector3=sk.get_bone_global_pose(lower).origin
 var hand:Vector3=sk.get_bone_global_pose(wrist).origin
 var l1:float=shoulder.distance_to(elbow);var l2:float=elbow.distance_to(hand)
 if l1<.000001 or l2<.000001:return
 var actor_basis:=actor.global_basis.orthonormalized()
 var target_world:Vector3=sk.global_transform*shoulder-actor_basis.x*.14-actor_basis.z*.24-Vector3.UP*.25
 var target:Vector3=sk.global_transform.affine_inverse()*target_world
 var delta:Vector3=target-shoulder
 if delta.length_squared()<.000000001:return
 var dir:Vector3=delta.normalized()
 var d:float=clampf(delta.length(),absf(l1-l2)+.000001,l1+l2-.000001)
 var along:float=(l1*l1-l2*l2+d*d)/(2.*d)
 var h:float=sqrt(maxf(0.,l1*l1-along*along))
 var pole:Vector3=sk.global_basis.inverse()*(-actor_basis.x*.54+Vector3.DOWN*.65+actor_basis.z*.35)
 pole=(pole-dir*pole.dot(dir)).normalized()
 if pole.length_squared()<.001:pole=((elbow-shoulder)-dir*(elbow-shoulder).dot(dir)).normalized()
 var joint:Vector3=shoulder+dir*along+pole*h
 _turn(upper,Quaternion((elbow-shoulder).normalized(),(joint-shoulder).normalized()))
 var elbow2:Vector3=sk.get_bone_global_pose(lower).origin
 var hand2:Vector3=sk.get_bone_global_pose(wrist).origin
 _turn(lower,Quaternion((hand2-elbow2).normalized(),(shoulder+dir*d-elbow2).normalized()))
 # Turn the actual grip axis towards up. The wrist still follows the
 # solved forearm; limited twist avoids a 180-degree wrist snap.
 var axis:Vector3=(sk.get_bone_global_pose(wrist).basis*grip_axis_local).normalized()
 var up:Vector3=(sk.global_basis.inverse()*Vector3.UP).normalized()
 var angle:float=axis.angle_to(up)
 var q:=Quaternion(axis,up).normalized()
 var fraction:float=minf(1.,deg_to_rad(117.)/maxf(.001,angle))
 _turn(wrist,Quaternion.IDENTITY.slerp(q,fraction))
 # Curl the original finger joints around the handle; thumb and other
 # hand remain animated from the source clip. Axis is wrist-local +X.
 var curl_axis:Vector3=(sk.get_bone_global_pose(wrist).basis*Vector3.RIGHT).normalized()
 for finger in ["Index","Middle","Ring","Pinky"]:
  var f2:int=sk.find_bone(finger+"2.L")
  var f3:int=sk.find_bone(finger+"3.L")
  if f2>=0:_turn(f2,Quaternion(curl_axis,-.67))
  if f3>=0:_turn(f3,Quaternion(curl_axis,-.48))
 var actual:Vector3=sk.get_bone_global_pose(wrist).origin
 wrist_error=(sk.global_transform*actual).distance_to(sk.global_transform*(shoulder+dir*d))
 var actual_axis:Vector3=(sk.global_basis*sk.get_bone_global_pose(wrist).basis*grip_axis_local).normalized()
 torch_up_dot=actual_axis.dot(Vector3.UP)
 correction_count+=1
 clock+=clampf(get_process_delta_time(),.0,.1)
 if is_instance_valid(lamp):lamp.light_energy=1.7+.12*sin(clock*9.2)+.09*sin(clock*15.1+.7)
