extends "res://combat/knight_mantle_v38.gd"
## The existing imported three skinned morphs are driven by actual movement
## and turn inertia. No cloth nodes, bones, draws, colliders, new animation
## clips or legacy behavior. Small bounded spring states are per local hero.
var sample_pos:=Vector3.ZERO
var sample_yaw:=0.
var last_pos:=Vector3.ZERO
var last_yaw:=0.
var last_speed:=0.
var sample_valid:=false
var rate:=0.
var lateral:=0.
var trail_velocity:=0.
var sway_velocity:=0.
var clock:=0.
var peak_turn_sway:=0.
func set_motion(p:Vector3,yaw:float)->void:
 sample_pos=p;sample_yaw=yaw
func reset_motion()->void:
 sample_valid=false
 rate=0.;lateral=0.;last_speed=0.
 trail=0.;sway=0.;trail_velocity=0.;sway_velocity=0.
 if is_instance_valid(cape):
  cape.set_blend_shape_value(trail_index,0.)
  cape.set_blend_shape_value(left_index,0.)
  cape.set_blend_shape_value(right_index,0.)
func _spring(x:float,v:float,target:float,omega:float,damping:float,dt:float,lo:float,hi:float)->Vector2:
 # Stable bounded substeps for high/low frame-rate steps; real time based.
 var steps:=maxi(1,ceili(dt/.0167));var h:=dt/float(steps)
 for i in range(steps):
  v+=(omega*omega*(target-x)-2.*damping*omega*v)*h
  x+=v*h
  var clamped:=clampf(x,lo,hi)
  if x!=clamped:v=0.;x=clamped
 return Vector2(x,v)
func tick(dt:float,ground_speed:float,mounted:bool,resting:bool=false)->void:
 if not is_instance_valid(cape):return
 if resting:
  reset_motion();return
 var t:=clampf(dt,.001,.075)
 var speed:=clampf(ground_speed,0.,13.)
 if not sample_valid or sample_pos.distance_squared_to(last_pos)>4.:
  sample_valid=true
  last_pos=sample_pos;last_yaw=sample_yaw;last_speed=speed
  rate=0.;lateral=0.;trail_velocity=0.;sway_velocity=0.
 var delta:=sample_pos-last_pos
 var raw_rate:=clampf(angle_difference(last_yaw,sample_yaw)/t,-7.,7.)
 var side:=Vector3.RIGHT.rotated(Vector3.UP,sample_yaw)
 var raw_lateral:=clampf(delta.dot(side)/t,-6.,6.)
 rate=lerpf(rate,raw_rate,1.-exp(-t*12.))
 lateral=lerpf(lateral,raw_lateral,1.-exp(-t*9.))
 var accel:=clampf((speed-last_speed)/t,-25.,25.)
 last_pos=sample_pos;last_yaw=sample_yaw;last_speed=speed
 clock=fmod(clock+t,240.)
 phase=fmod(phase+t*(1.35+speed*.34),TAU)
 # Different low frequencies make wind non-periodic over normal play.
 var gust:=sin(clock*.83+.4)*.04+sin(clock*2.21+sin(clock*.39))*.025
 var trail_target:=clampf(.055+speed*.073+(.25 if mounted else 0.)+gust*.36+accel*.0025,.025,.80)
 # Local +yaw swings the root toward +x, so cloth inertia trails toward -x.
 # The actual sideways displacement supplies a second physical influence.
 var wind:=sin(phase)*(.04+minf(speed*.018,.12))+gust
 var turn:=clampf(-rate*.068-lateral*.043,-.40,.40)
 var sway_target:=clampf(turn+wind,-.48,.48)
 var a:=_spring(trail,trail_velocity,trail_target,10.,.76,t,0.,.82)
 var b:=_spring(sway,sway_velocity,sway_target,11.,.78,t,-.50,.50)
 trail=a.x;trail_velocity=a.y;sway=b.x;sway_velocity=b.y
 peak_turn_sway=maxf(peak_turn_sway,absf(sway))
 cape.set_blend_shape_value(trail_index,trail)
 cape.set_blend_shape_value(left_index,maxf(-sway,0.))
 cape.set_blend_shape_value(right_index,maxf(sway,0.))
