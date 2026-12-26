extends RefCounted
## Original mage/archer choreography on the actual authored humanoid rig.
## Source torso, fingers and foot contacts are native; forearm aiming and
## bow draw are solved with two-bone IK, then baked into a single cheap clip.
var actor:Node3D
var sk:Skeleton3D
var cls: String
var valid:=false
var length:=.68
var arrow_prop:MeshInstance3D
var arrow_mesh:ArrayMesh
var right_axis:=Vector3.UP
var left_axis:=Vector3.UP
var right_frame:=Transform3D.IDENTITY
var left_frame:=Transform3D.IDENTITY
var string_prop:MeshInstance3D
var bow_ends:=PackedVector3Array()
var top_strand:MeshInstance3D
var bottom_strand:MeshInstance3D
var geometry=preload("res://combat/weapon_geometry_v22.gd")

func setup(a:Node3D,kind:String)->bool:
 actor=a;cls=kind
 if not a.has_skeleton():return false
 sk=a.rig.skeleton;length=.72 if kind=="elf" else .68
 var driver=a.rig
 var player:AnimationPlayer=driver.player
 var source_name:StringName=driver.animation_for("ranged" if kind=="elf" else "spell")
 if source_name.is_empty():return false
 var source:Animation=player.get_animation(source_name)
 if not is_instance_valid(source):return false
 var rw:=sk.find_bone("Wrist.R");var lw:=sk.find_bone("Wrist.L")
 if rw<0 or lw<0:return false
 var rf:Transform3D=geometry.frame(a,"arrow" if cls=="elf" else "mage")
 right_frame=(sk.global_transform*sk.get_bone_global_rest(rw)).affine_inverse()*a.global_transform*rf
 right_axis=right_frame.basis.y
 if cls=="elf":
  left_frame=(sk.global_transform*sk.get_bone_global_rest(lw)).affine_inverse()*a.global_transform*geometry.frame(a,"elf")
  left_axis=left_frame.basis.y
  arrow_prop=a.visual.find_child("ArcherArrow",true,false)
  var rigid_arrow:Node3D=geometry.build(a,"arrow")
  if is_instance_valid(rigid_arrow):
   arrow_mesh=(rigid_arrow.get_child(0) as MeshInstance3D).mesh
   rigid_arrow.free()
  string_prop=a.visual.find_child("KaelBowString",true,false)
  if not is_instance_valid(string_prop):string_prop=a.visual.find_child("RoyalBowString",true,false)
  if is_instance_valid(string_prop):
   bow_ends=geometry.string_ends(a)
   top_strand=_strand(string_prop.get_active_material(0))
   bottom_strand=_strand(string_prop.get_active_material(0))
 var clip:=_bake(source,source_name,player)
 var lib:=AnimationLibrary.new();lib.add_animation("cast",clip)
 if player.has_animation_library("ranged_motion_v22"):player.remove_animation_library("ranged_motion_v22")
 player.add_animation_library("ranged_motion_v22",lib);driver.clips["class_cast"]=&"ranged_motion_v22/cast"
 player.stop();driver.release_action();driver.play_state("idle",0.,.08,true)
 valid=true;return true

func _sk_point(local:Vector3)->Vector3:return sk.global_transform.affine_inverse()*actor.to_global(local)
func _sk_dir(local:Vector3)->Vector3:return (sk.global_basis.inverse()*actor.global_basis*local).normalized()

func _rotate(idx:int,rotation:Quaternion)->void:
 var pose:Transform3D=sk.get_bone_global_pose(idx)
 var parent:int=sk.get_bone_parent(idx)
 var parent_basis:Basis=sk.get_bone_global_pose(parent).basis if parent>=0 else Basis.IDENTITY
 var local:Basis=parent_basis.inverse()*Basis(rotation)*pose.basis
 sk.set_bone_pose_rotation(idx,local.orthonormalized().get_rotation_quaternion())
 sk.force_update_all_bone_transforms()

func _aim_axis(bone:int,axis:Vector3,direction:Vector3)->void:
 if bone<0:return
 var current:Vector3=(sk.get_bone_global_pose(bone).basis*axis).normalized()
 if current.length_squared()>.001:_rotate(bone,Quaternion(current,_sk_dir(direction)))

func _arm(side:String,target:Vector3,bend:Vector3,weight:float)->void:
 var upper:=sk.find_bone("UpperArm."+side);var lower:=sk.find_bone("LowerArm."+side);var wrist:=sk.find_bone("Wrist."+side)
 if upper<0 or lower<0 or wrist<0:return
 var shoulder:Vector3=sk.get_bone_global_pose(upper).origin
 var elbow:Vector3=sk.get_bone_global_pose(lower).origin
 var hand:Vector3=sk.get_bone_global_pose(wrist).origin
 var wish:Vector3=hand.lerp(_sk_point(target),weight)
 var a:float=shoulder.distance_to(elbow);var b:float=elbow.distance_to(hand)
 var delta:Vector3=wish-shoulder
 if a<.00001 or b<.00001 or delta.length_squared()<.00000001:return
 var dir:=delta.normalized()
 var distance:float=clampf(delta.length(),absf(a-b)+.00001,a+b-.00001)
 var along:float=(a*a-b*b+distance*distance)/(2.*distance)
 var height:float=sqrt(maxf(0.,a*a-along*along))
 var pole:Vector3=_sk_dir(bend)
 pole=(pole-dir*pole.dot(dir)).normalized()
 if pole.length_squared()<.001:pole=dir.cross(Vector3.UP).normalized()
 var joint:Vector3=shoulder+dir*along+pole*height
 _rotate(upper,Quaternion((elbow-shoulder).normalized(),(joint-shoulder).normalized()))
 var new_elbow:Vector3=sk.get_bone_global_pose(lower).origin
 var new_hand:Vector3=sk.get_bone_global_pose(wrist).origin
 var end:Vector3=shoulder+dir*distance
 _rotate(lower,Quaternion((new_hand-new_elbow).normalized(),(end-new_elbow).normalized()))

func _bake(source:Animation,source_name:StringName,player:AnimationPlayer)->Animation:
 var clip:=Animation.new();clip.length=length;clip.loop_mode=Animation.LOOP_NONE
 var path:String=str(source.track_get_path(0)).get_slice(":",0)
 var rt:Dictionary={};var pt:Dictionary={}
 for b in range(sk.get_bone_count()):
  var p:=NodePath(path+":"+str(sk.get_bone_name(b)))
  var r:=clip.add_track(Animation.TYPE_ROTATION_3D);clip.track_set_path(r,p);rt[b]=r
  if source.find_track(p,Animation.TYPE_POSITION_3D)>=0:
   var tr:=clip.add_track(Animation.TYPE_POSITION_3D);clip.track_set_path(tr,p);pt[b]=tr
 var idle_rot:Dictionary={};var idle_pos:Dictionary={}
 var idle_name:StringName=actor.rig.animation_for("idle")
 if not idle_name.is_empty():
  player.play(idle_name,0.,1.);player.pause();player.seek(0.,true);sk.force_update_all_bone_transforms()
  for b in rt:idle_rot[b]=sk.get_bone_pose_rotation(b)
  for b in pt:idle_pos[b]=sk.get_bone_pose_position(b)
 player.play(source_name,0.,1.);player.pause()
 var left_sh:Vector3=geometry.rest_point(actor,"UpperArm.L")
 var right_sh:Vector3=geometry.rest_point(actor,"UpperArm.R")
 for i in range(31):
  var phase:=float(i)/30.
  var draw:float=smoothstep(.03,.35,phase)*(1.-smoothstep(.63,1.,phase))
  var release:float=smoothstep(.44,.54,phase)
  player.seek(source.length*phase,true);sk.force_update_all_bone_transforms()
  var native_weight:float=smoothstep(0.,.16,phase)*(1.-smoothstep(.78,1.,phase))
  if not idle_rot.is_empty():
   for b in rt:sk.set_bone_pose_rotation(b,(idle_rot[b] as Quaternion).slerp(sk.get_bone_pose_rotation(b),native_weight))
   for b in pt:sk.set_bone_pose_position(b,(idle_pos[b] as Vector3).lerp(sk.get_bone_pose_position(b),native_weight))
   sk.force_update_all_bone_transforms()
  if cls=="elf":
   # Left bow arm extends, right draw hand moves from nock to cheek.
   _arm("L",left_sh+Vector3(-.02,-.035,-.52),Vector3(-1.,-.3,0.),draw)
   var nock:Vector3=left_sh+Vector3(.10,-.04,-.43)
   var cheek:Vector3=right_sh+Vector3(-.12,.11,-.12)
   var pull:Vector3=nock.lerp(cheek,smoothstep(.08,.43,phase))
   pull=pull.lerp(cheek+Vector3(.11,.015,.15),release)
   _arm("R",pull,Vector3(.95,.04,.08),draw)
   _aim_axis(sk.find_bone("Wrist.L"),left_axis,Vector3.UP.lerp(Vector3(.03,1.,-.02),draw))
   _aim_axis(sk.find_bone("Wrist.R"),right_axis,Vector3.UP.lerp(Vector3.FORWARD,draw).normalized())
  else:
   var cast:Vector3=right_sh+Vector3(.03,-.08,-.42)
   _arm("R",cast,Vector3(.9,-.5,.05),draw)
   _arm("L",left_sh+Vector3(.06,-.13,-.39),Vector3(-1.,-.2,.0),draw*.72)
   _aim_axis(sk.find_bone("Wrist.R"),right_axis,Vector3.UP.lerp(Vector3(.03,.55,-.84),draw).normalized())
  var time:float=phase*length
  for b in rt:clip.rotation_track_insert_key(rt[b],time,sk.get_bone_pose_rotation(b))
  for b in pt:clip.position_track_insert_key(pt[b],time,sk.get_bone_pose_position(b))
 return clip

func start()->bool:
 if not valid:return false
 if not actor.rig.play_state("class_cast",0.,0.,true):return false
 actor.rig.player.speed_scale=0.;actor.rig.player.seek(0.,true)
 if is_instance_valid(arrow_prop):arrow_prop.show()
 if is_instance_valid(string_prop):string_prop.hide();top_strand.show();bottom_strand.show()
 return true

func seek(time:float,released:bool)->void:
 if not valid:return
 actor.rig.player.seek(minf(time,length),true)
 sk.force_update_all_bone_transforms()
 if is_instance_valid(arrow_prop):arrow_prop.visible=not released
 if is_instance_valid(string_prop):_string_tick(time/length,released)

func origin()->Vector3:
 if not valid:return actor.global_position+Vector3.UP
 var bone:=sk.find_bone("Wrist.L" if cls=="elf" else "Wrist.R")
 var t:Transform3D=sk.global_transform*sk.get_bone_global_pose(bone)
 if cls=="elf":return t.origin-actor.global_basis.z*.15
 return t*right_frame*Vector3(0.,.91,0.)

func finish()->void:
 if valid and actor.rig.current_state=="class_cast":
  actor.rig.release_action();actor.rig.player.speed_scale=1.
 if is_instance_valid(arrow_prop):arrow_prop.show()
 if is_instance_valid(string_prop):string_prop.show();top_strand.hide();bottom_strand.hide()

func _strand(material:Material)->MeshInstance3D:
 var n:=MeshInstance3D.new();var m:=CylinderMesh.new();m.height=1.;m.top_radius=.0035;m.bottom_radius=.0035;m.radial_segments=6
 n.mesh=m;n.material_override=material;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 actor.add_child(n);n.hide();return n

func _span(n:MeshInstance3D,a:Vector3,b:Vector3)->void:
 var d:=b-a
 n.global_transform=Transform3D(Basis(Quaternion(Vector3.UP,d.normalized()))*Basis.from_scale(Vector3(1.,d.length(),1.)),(a+b)*.5)

func _string_tick(phase:float,released:bool)->void:
 if bow_ends.size()!=2:return
 var t:Transform3D=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Wrist.L"))*left_frame
 var top:Vector3=t*bow_ends[0];var bottom:Vector3=t*bow_ends[1]
 var center:Vector3=(top+bottom)*.5
 var right_t:Transform3D=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Wrist.R"))
 var right:Vector3=right_t.origin
 if actor.visual.scene_file_path.ends_with("/royal_archer.glb"):right=right_t*right_frame*Vector3(0,-.10,0)
 var draw:Vector3=center.lerp(right,smoothstep(.04,.43,phase)) if not released else center
 _span(top_strand,top,draw);_span(bottom_strand,bottom,draw)


func dispose()->void:
 if is_instance_valid(top_strand):top_strand.queue_free()
 if is_instance_valid(bottom_strand):bottom_strand.queue_free()
