extends Node3D
## Neutral Ashwood Witness. One skinned rig, three verified compatible meshes.
## It never damages the player and is not a boss. Existing sky/realm untouched.
const MODELS = [
 "res://assets/actors/ashwood_witness/ashwood_witness_lod0.glb",
 "res://assets/actors/ashwood_witness/ashwood_witness_lod1.glb",
 "res://assets/actors/ashwood_witness/ashwood_witness_lod2.glb"]
const ROUTE = [Vector2(22,26),Vector2(22,44)]
const SPEED:=1.29032
var realm:Node3D
var rig:Node3D
var visual:MeshInstance3D
var skeleton:Skeleton3D
var animator:AnimationPlayer
var meshes:Array[Mesh]=[]
var colliders:Array[Dictionary]=[]
var target_index:=1
var lod:=0
var built:=false
var active:=false
var clip:=""
var travelled:=0.
var pose_samples:=0
var near_stopped:=false
var lod_switches:=0
var route_verified:=false
var safety_timer:=0.
var step_safe:=true
func _walkable(xz:Vector2)->bool:
 for x in [-3.5,0.,3.5]:
  for z in [-4.,0.,4.]:
   var v=Vector3(xz.x+x,realm.height_at(xz.x+x,xz.y+z),xz.y+z)
   if not realm.legal_position(v) or is_finite(realm.water_surface_at(v.x,v.z)):return false
 return true
func configure(owner:Node3D)->bool:
 realm=owner
 # The real realm sampler validated this corridor; recheck on every fresh build.
 var lo:=INF;var hi:=-INF
 for z in range(26,45,2):
  if not _walkable(Vector2(22,z)):return false
  for x in [18.,22.,26.]:
   var y:float=realm.height_at(x,z)
   lo=minf(lo,y);hi=maxf(hi,y)
 if hi-lo>0.9:return false
 route_verified=true
 var base=load(MODELS[0])
 if not base is PackedScene:return false
 rig=base.instantiate();add_child(rig)
 var rigs=rig.find_children("*","Skeleton3D",true,false)
 var visuals=rig.find_children("*","MeshInstance3D",true,false)
 var animators=rig.find_children("*","AnimationPlayer",true,false)
 if rigs.size()!=1 or visuals.size()!=1 or animators.size()!=1:return false
 skeleton=rigs[0];visual=visuals[0];animator=animators[0]
 if skeleton.get_bone_count()!=20 or not animator.has_animation("Witness_Walk") or not animator.has_animation("Witness_Idle"):return false
 meshes.append(visual.mesh)
 for i in range(1,3):
  var other=load(MODELS[i]).instantiate()
  var ov=other.find_children("*","MeshInstance3D",true,false)
  var os=other.find_children("*","Skeleton3D",true,false)
  if ov.size()!=1 or os.size()!=1 or os[0].get_bone_count()!=skeleton.get_bone_count():other.free();return false
  for b in skeleton.get_bone_count():
   if skeleton.get_bone_name(b)!=os[0].get_bone_name(b) or not skeleton.get_bone_rest(b).is_equal_approx(os[0].get_bone_rest(b)):other.free();return false
  meshes.append(ov[0].mesh);other.free()
 for a in ["Witness_Idle","Witness_Walk"]:animator.get_animation(a).loop_mode=Animation.LOOP_LINEAR
 position=Vector3(ROUTE[0].x,realm.height_at(ROUTE[0].x,ROUTE[0].y)+.04,ROUTE[0].y)
 rotation.y=PI
 for side in ["L","R"]:
  var shin=skeleton.find_bone("Shin."+side);var foot=skeleton.find_bone("Foot."+side)
  if shin<0 or foot<0:return false
  _add_leg(shin,foot,.68)
  _add_foot(foot,.68)
 built=true
 set_active(false)
 _play("Witness_Idle",0.)
 return true
func _add_leg(shin:int,foot:int,radius:float):
 var body=AnimatableBody3D.new()
 body.name="WitnessShin"+str(shin);body.collision_layer=0;body.collision_mask=0;body.sync_to_physics=false
 add_child(body)
 var shape=CollisionShape3D.new();var capsule=CapsuleShape3D.new()
 capsule.radius=radius;capsule.height=4.5;shape.shape=capsule;body.add_child(shape)
 colliders.append({"body":body,"a":shin,"b":foot,"shape":capsule,"foot":false})
func _add_foot(foot:int,radius:float):
 var body=AnimatableBody3D.new()
 body.name="WitnessFoot"+str(foot);body.collision_layer=0;body.collision_mask=0;body.sync_to_physics=false;add_child(body)
 var shape=CollisionShape3D.new();var box=BoxShape3D.new();box.size=Vector3(radius*2.,.92,2.05);shape.shape=box;body.add_child(shape)
 colliders.append({"body":body,"a":foot,"b":foot,"shape":box,"foot":true})
func set_active(value:bool):
 if not built:return
 if active==value and visible==value:return
 active=value;visible=value
 animator.active=value
 for c in colliders:c.body.collision_layer=3 if value else 0
func _play(name:String,blend:float=.3):
 if clip==name:return
 clip=name;animator.play(name,blend)
func _bone(i:int)->Vector3:return skeleton.to_global(skeleton.get_bone_global_pose(i).origin)
func _sync_collision():
 for c in colliders:
  var a=_bone(c.a);var b=_bone(c.b);var body:AnimatableBody3D=c.body
  if c.foot:
   body.global_rotation=Vector3(0.,global_rotation.y,0.)
   body.global_position=a+Vector3(0.,-.55,-.55).rotated(Vector3.UP,global_rotation.y)
  else:
   var ab=b-a;var center=(a+b)*.5
   body.global_position=center
   body.global_basis=Basis(Quaternion(Vector3.UP,ab.normalized()))
   var desired=maxf(c.shape.radius*2.,ab.length()+.3)
   if absf(c.shape.height-desired)>.04:c.shape.height=desired
 pose_samples+=1
func tick(dt:float,player:Vector3,cam:Vector3,enabled:bool):
 if not built:return
 set_active(enabled)
 if not active:return
 var distance=global_position.distance_to(cam)
 var want=lod
 if lod==0 and distance>51.:want=1
 elif lod==1 and distance<39.:want=0
 elif lod==1 and distance>165.:want=2
 elif lod==2 and distance<137.:want=1
 if want!=lod:visual.mesh=meshes[want];lod=want;lod_switches+=1
 if global_position.distance_to(player)<11.5:
  near_stopped=true;_play("Witness_Idle",.3);_sync_collision();return
 near_stopped=false
 var delta=Vector2(ROUTE[target_index].x-position.x,ROUTE[target_index].y-position.z)
 if delta.length()<.18:target_index=1-target_index;_play("Witness_Idle",.2);_sync_collision();return
 var v=Vector3(delta.x,0.,delta.y).normalized()
 var yaw=atan2(-v.x,-v.z)
 rotation.y=lerp_angle(rotation.y,yaw,1.-exp(-dt*1.1))
 if absf(angle_difference(rotation.y,yaw))>.15:_play("Witness_Idle",.2);_sync_collision();return
 var next=position+v*minf(SPEED*dt,delta.length())
 safety_timer-=dt
 if safety_timer<=0.:
  safety_timer=.4
  step_safe=_walkable(Vector2(next.x,next.z))
 if not step_safe:_play("Witness_Idle",.2);_sync_collision();return
 # Neutral movement stops before pushing a nearby player.
 _play("Witness_Walk",.35)
 var y:float=realm.height_at(next.x,next.z)+.04
 next.y=lerpf(position.y,y,1.-exp(-dt*6.))
 travelled+=Vector2(next.x-position.x,next.z-position.z).length()
 position=next;_sync_collision()
