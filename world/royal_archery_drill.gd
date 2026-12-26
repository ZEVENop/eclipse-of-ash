extends RefCounted
## Original royal archer practice only. Existing player-character actual
## two-arm bow motion is retargeted to the same 62-bone royal rig. One
## reusable decorative arrow flies to the installed practice target.
## No damage/collision/projectile authority is changed.
const Ranged=preload("res://combat/ranged_motion_v22.gd")
var actor:Node3D
var motion:RefCounted
var arrow:MeshInstance3D
var active:=false
var released:=false
var elapsed:=0.
var cooldown:=.35
var airborne:=false
var flight:=0.
var flight_time:=.5
var stuck_time:=0.
var arrow_start:=Vector3.ZERO
var arrow_end:=Vector3.ZERO
var shots:=0
var valid:=false

func setup(a:Node3D)->bool:
 actor=a;motion=Ranged.new()
 if not motion.setup(a,"elf"):return false
 if not is_instance_valid(motion.arrow_mesh):return false
 arrow=MeshInstance3D.new();arrow.name="RoyalPracticeArrow";arrow.mesh=motion.arrow_mesh
 arrow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 actor.add_child(arrow);arrow.top_level=true;arrow.global_transform=Transform3D.IDENTITY;arrow.hide()
 valid=true;return true

func _fire(target:Vector3)->void:
 arrow_start=motion.origin()
 var axis:Vector3=(target-arrow_start).normalized()
 if axis.length_squared()<.001:return
 # Actual arrow tip on the board rather than burying its entire shaft.
 arrow_end=target-axis*.57
 flight_time=clampf(arrow_start.distance_to(arrow_end)/18.,.22,.90)
 flight=0.;airborne=true;stuck_time=0.
 arrow.global_transform=Transform3D(Basis(Quaternion(Vector3.UP,axis)),arrow_start)
 arrow.show();shots+=1

func _flight_tick(dt:float)->void:
 if airborne:
  flight=minf(flight_time,flight+dt)
  var fraction:float=flight/maxf(.001,flight_time)
  var axis:Vector3=(arrow_end-arrow_start).normalized()
  var point:Vector3=arrow_start.lerp(arrow_end,fraction)+Vector3.UP*.12*sin(fraction*PI)
  arrow.global_transform=Transform3D(Basis(Quaternion(Vector3.UP,axis)),point)
  if flight>=flight_time:airborne=false;stuck_time=.48
 elif stuck_time>0.:
  stuck_time=maxf(0.,stuck_time-dt)
  if stuck_time<=0.:arrow.hide()

func tick(dt:float,target:Vector3)->bool:
 if not valid:return false
 _flight_tick(dt)
 var towards:=target-actor.position;towards.y=0.
 if towards.length_squared()>.001:actor.rotation.y=atan2(-towards.x,-towards.z)
 cooldown=maxf(0.,cooldown-dt)
 var fired:=false
 if not active:
  if cooldown<=0. and motion.start():
   active=true;elapsed=0.;released=false
  else:
   actor.anim(dt,false);return false
 elapsed=minf(motion.length,elapsed+dt)
 if not released and elapsed>=motion.length*.50:
  motion.seek(elapsed,false);_fire(target);released=true;fired=true
 motion.seek(elapsed,released)
 if elapsed>=motion.length:
  motion.finish();actor.rig.play_state("idle",0.,.10,true);active=false;cooldown=2.1
 return fired

func cancel()->void:
 if not valid:return
 if active:
  motion.finish();active=false;cooldown=.55
 if is_instance_valid(arrow):arrow.hide()
 airborne=false;stuck_time=0.
