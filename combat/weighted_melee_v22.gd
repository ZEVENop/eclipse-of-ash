extends RefCounted
## Original rig-aware attack choreography. Native animated shoulders, elbows,
## fingers, steps and hips; newly authored timing and correctly aimed wrist.
## The old native blade pointed backwards during the nominal hit frame.
var actor: Node3D
var sk: Skeleton3D
var wrist: int = -1
var heel: Vector3
var tip: Vector3
var blade_axis: Vector3
var valid := false
var knight_long_blade:=false
var blade_length:=0.
# Manual animation seeking has no automatic crossfade. Cache the actual
# current Knight pose and blend only non-contact anticipation/recovery edges.
var entry_rotations:Array[Quaternion]=[]
var entry_positions:=PackedVector3Array()
var active_mode:int=0
const PHASE_TIMES := [.0,.12,.32,.55,.76,1.]
const SOURCE_A := [.0,.08,.28,.43,.61,1.]
const SOURCE_B := [1.,.84,.45,.29,.13,0.]
const SOURCE_HEAVY := [.0,.09,.26,.42,.62,1.]
const DIR_A := [Vector3(.43,.78,-.40),Vector3(-.15,.80,-.55),Vector3(-.94,.25,-.25),Vector3(.20,.02,-1.),Vector3(.93,-.15,-.31),Vector3(.42,.78,-.40)]
const DIR_B := [Vector3(.42,.78,-.40),Vector3(.85,.44,-.30),Vector3(.95,.28,-.20),Vector3(-.15,.12,-1.),Vector3(-.93,-.19,-.29),Vector3(.42,.78,-.40)]
const DIR_HEAVY := [Vector3(.42,.78,-.40),Vector3(-.27,.96,.08),Vector3(-.20,.98,.04),Vector3(.06,-.22,-1.),Vector3(.52,-.32,-.79),Vector3(.42,.78,-.40)]
const DURATION := [.58,.64,.90]
const KEYS := 30

func setup(a:Node3D)->bool:
 actor=a
 if not is_instance_valid(a) or not a.has_skeleton():return false
 sk=a.rig.skeleton;wrist=sk.find_bone("Wrist.R")
 if wrist<0:return false
 var sword:MeshInstance3D=a.pivots.get("Sword",null)
 if not is_instance_valid(sword):sword=a.visual.find_child("StoneforgeWarhammer",true,false)
 if not is_instance_valid(sword) or not is_instance_valid(sword.skin):return false
 var bind_id:=-1
 for i in range(sword.skin.get_bind_count()):
  if sword.skin.get_bind_name(i)==&"Wrist.R" or sword.skin.get_bind_bone(i)==wrist:bind_id=i;break
 if bind_id<0:return false
 var bind:Transform3D=sword.skin.get_bind_pose(bind_id)
 # Longitudinal endpoints from the actual skinned weapon mesh, not its node
 # origin (the imported mesh is skinned, and that origin never moves).
 var points:=PackedVector3Array()
 for i in range(sword.mesh.get_surface_count()):
  var arrays:Array=sword.mesh.surface_get_arrays(i)
  for v:Vector3 in arrays[Mesh.ARRAY_VERTEX]:points.append(bind*v)
 if points.size()<2:return false
 # Farthest pair of a small weapon mesh identifies its longitudinal axis.
 var first:Vector3=points[0];var far:Vector3=first;var max_dist:=0.
 for p:Vector3 in points:
  if p.distance_squared_to(first)>max_dist:max_dist=p.distance_squared_to(first);far=p
 max_dist=0.;var other:Vector3=far
 for p:Vector3 in points:
  if p.distance_squared_to(far)>max_dist:max_dist=p.distance_squared_to(far);other=p
 # Grip sits closest to Wrist.R origin, blade tip farthest.
 heel=other if other.length_squared()<far.length_squared() else far
 tip=far if heel==other else other
 heel=heel.lerp(tip,.17)
 blade_axis=tip-heel
 if a.visual.scene_file_path.contains("/player_v22/"):
  var kind:String="dwarf" if sword.name=="StoneforgeWarhammer" else "swordsman"
  var grip_transform:Transform3D=(sk.global_transform*sk.get_bone_global_rest(wrist)).affine_inverse()*a.global_transform*preload("res://combat/weapon_geometry_v22.gd").frame(a,kind)
  heel=grip_transform*Vector3(0.,.12,0.)
  if kind=="dwarf":tip=grip_transform*Vector3(.19,.45,0.)
  else:
   # The owner asked for a more substantial physical sword. Read the
   # actual rigid blade geometry in its grip frame, not the old .94m tip.
   var inv:=grip_transform.affine_inverse();var end_y:=-INF
   for point:Vector3 in points:end_y=maxf(end_y,(inv*point).y)
   var center:=Vector3.ZERO;var count:=0
   for point:Vector3 in points:
    var local:Vector3=inv*point
    if local.y>=end_y-.006:center+=local;count+=1
   center/=maxi(count,1)
   tip=grip_transform*Vector3(center.x,end_y,center.z)
   knight_long_blade=end_y>1.10
  blade_axis=grip_transform.basis.y
 var rest_transform:Transform3D=sk.global_transform*sk.get_bone_global_rest(wrist)
 blade_length=(rest_transform*tip).distance_to(rest_transform*heel)
 if (tip-heel).length()<.00001:return false
 var driver=a.rig
 var player:AnimationPlayer=driver.player
 var source_name:StringName=driver.animation_for("attack")
 if source_name.is_empty():return false
 var source:Animation=player.get_animation(source_name)
 if not is_instance_valid(source):return false
 var lib:=AnimationLibrary.new()
 var states:=["melee_a","melee_b","melee_heavy"]
 for k in range(3):
  var clip:=_build(source,source_name,k,player)
  lib.add_animation(states[k],clip)
 if player.has_animation_library("weighted_melee"):player.remove_animation_library("weighted_melee")
 player.add_animation_library("weighted_melee",lib)
 for state in states:driver.clips[state]=StringName("weighted_melee/"+state)
 player.stop()
 driver.release_action()
 driver.play_state("idle",0.,.08,true)
 valid=true
 return true

func _step_sample(values:Array,phase:float)->Variant:
 for i in range(PHASE_TIMES.size()-1):
  if phase<=float(PHASE_TIMES[i+1]):
   var t:float=inverse_lerp(float(PHASE_TIMES[i]),float(PHASE_TIMES[i+1]),phase)
   t=t*t*(3.-2.*t)
   if values[0] is Vector3:return (values[i] as Vector3).lerp(values[i+1],t).normalized()
   return lerpf(float(values[i]),float(values[i+1]),t)
 return values[-1]

func _rotate_global(bone:int,turn:Quaternion)->void:
 if bone<0:return
 var pose:Transform3D=sk.get_bone_global_pose(bone)
 var parent:int=sk.get_bone_parent(bone)
 var parent_basis:Basis=sk.get_bone_global_pose(parent).basis if parent>=0 else Basis.IDENTITY
 var local:Basis=parent_basis.inverse()*Basis(turn)*pose.basis
 sk.set_bone_pose_rotation(bone,local.orthonormalized().get_rotation_quaternion())
 sk.force_update_all_bone_transforms()

func duration_for(mode:int)->float:
 return [.64,.70,1.02][mode] if knight_long_blade else DURATION[mode]

func _build(source:Animation,source_name:StringName,mode:int,player:AnimationPlayer)->Animation:
 var clip:=Animation.new();clip.length=duration_for(mode);clip.loop_mode=Animation.LOOP_NONE
 var native_path:String=str(source.track_get_path(0)).get_slice(":",0)
 var rt:Dictionary={};var pt:Dictionary={}
 for b in range(sk.get_bone_count()):
  var path:=NodePath(native_path+":"+str(sk.get_bone_name(b)))
  var tr:=clip.add_track(Animation.TYPE_ROTATION_3D);clip.track_set_path(tr,path);rt[b]=tr
  # Capture only actual translated native bones plus the body/hips.
  if source.find_track(path,Animation.TYPE_POSITION_3D)>=0:
   var p_track:=clip.add_track(Animation.TYPE_POSITION_3D);clip.track_set_path(p_track,path);pt[b]=p_track
 player.play(source_name,0.,1.);player.pause()
 var torso:=sk.find_bone("Torso");var chest:=sk.find_bone("Chest");var hips:=sk.find_bone("Hips")
 for k in range(KEYS+1):
  var phase:=float(k)/KEYS
  var native_time:float=_step_sample(SOURCE_A if mode==0 else (SOURCE_B if mode==1 else SOURCE_HEAVY),phase)
  player.seek(source.length*native_time,true)
  sk.force_update_all_bone_transforms()
  # Additional full-body weight transfer. The torso leads the sword;
  # hips turn first, chest follows, knees/feet keep native timed motion.
  var twist:float=float(_step_sample([0.,-.10,-.44,.29,.19,0.] if mode!=1 else [0.,.10,.43,-.29,-.19,0.],phase))
  var lean:float=float(_step_sample([0.,-.06,-.15,.16,.08,0.] if mode!=2 else [0.,-.12,-.23,.29,.15,0.],phase))
  var axis_y:Vector3=(sk.global_basis.inverse()*actor.global_basis.y).normalized()
  var axis_x:Vector3=(sk.global_basis.inverse()*actor.global_basis.x).normalized()
  _rotate_global(hips,Quaternion(axis_y,twist*.58))
  _rotate_global(torso,Quaternion(axis_y,twist*.48)*Quaternion(axis_x,lean*.55))
  _rotate_global(chest,Quaternion(axis_y,twist*.39)*Quaternion(axis_x,lean*.45))
  # Solve a real skinned sword orientation: current local blade axis
  # rotated onto world-facing authored directional key poses.
  var cur:Vector3=(sk.get_bone_global_pose(wrist).basis*blade_axis).normalized()
  var desired_local:Vector3=_step_sample(DIR_A if mode==0 else (DIR_B if mode==1 else DIR_HEAVY),phase)
  var desired:Vector3=(sk.global_basis.inverse()*actor.global_basis*desired_local).normalized()
  _rotate_global(wrist,Quaternion(cur,desired))
  var time:float=phase*clip.length
  for b in rt:clip.rotation_track_insert_key(rt[b],time,sk.get_bone_pose_rotation(b))
  for b in pt:clip.position_track_insert_key(pt[b],time,sk.get_bone_pose_position(b))
 return clip

func line()->PackedVector3Array:
 if not valid or not is_instance_valid(sk):return PackedVector3Array()
 sk.force_update_all_bone_transforms()
 var t:Transform3D=sk.global_transform*sk.get_bone_global_pose(wrist)
 return PackedVector3Array([t*heel,t*tip])

func start(mode:int)->bool:
 if not valid:return false
 var state:String=["melee_a","melee_b","melee_heavy"][mode]
 active_mode=mode
 entry_rotations.clear();entry_positions.clear()
 if knight_long_blade:
  sk.force_update_all_bone_transforms()
  for i in range(sk.get_bone_count()):
   entry_rotations.append(sk.get_bone_pose_rotation(i))
   entry_positions.append(sk.get_bone_pose_position(i))
 if not actor.rig.play_state(state,0.,0.,true):return false
 actor.rig.player.speed_scale=0.
 actor.rig.player.seek(0.,true)
 _blend_knight_edges(0.)
 actor._update_weapon_visibility(false)
 return true

func seek(time:float)->void:
 if valid:
  actor.rig.player.seek(time,true)
  _blend_knight_edges(time)
  sk.force_update_all_bone_transforms()

func _blend_knight_edges(time:float)->void:
 if not knight_long_blade or entry_rotations.size()!=sk.get_bone_count():return
 var phase:float=clampf(time/duration_for(active_mode),0.,1.)
 # Preserve native blade path, contact and follow-through from .16-.82.
 var authored:float=smoothstep(0.,.16,phase)*(1.-smoothstep(.82,1.,phase))
 if authored>=.9999:return
 for i in range(sk.get_bone_count()):
  sk.set_bone_pose_rotation(i,entry_rotations[i].slerp(sk.get_bone_pose_rotation(i),authored))
  sk.set_bone_pose_position(i,entry_positions[i].lerp(sk.get_bone_pose_position(i),authored))
 sk.force_update_all_bone_transforms()

func finish()->void:
 entry_rotations.clear();entry_positions.clear()
 if valid and actor.rig.current_state.begins_with("melee_"):
  actor.rig.release_action()
  actor.rig.player.speed_scale=1.
