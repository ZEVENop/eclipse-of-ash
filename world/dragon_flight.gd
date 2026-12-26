extends RefCounted
## An individual lair boss travels continuously through its actual entrance,
## ascends only beyond the rock shell, patrols outside, dives to engage and
## flies back when the player leaves. No duplicate decorative dragon actor.
const EXIT_CLEAR:=28.0
const RETURN_RANGE:=165.0
const VISIBILITY:=145.0
const ATTACK_HEIGHT:=6.5
var entrance:=Vector3.ZERO
var outward:=Vector3.FORWARD
var home:=Vector3.ZERO
var state:="rest"
var age:=0.0
var phase:=0.0
var far_clock:=0.0
var last_target:=Vector3.ZERO
var landing_point:=Vector3.INF
var speed_now:=0.0
var motion_speed:=0.0
var airborne:=false
var flight_pose:="ground"
var bank_angle:=0.0
var climb_angle:=0.0
var safe_query:Callable
var realm:Node3D
func setup(owner:Node3D,a:Node3D,door:Vector3,seed_:float,safety:Callable=Callable())->void:
 realm=owner;home=a.home;entrance=door
 outward=door-home;outward.y=0;outward=outward.normalized()
 phase=seed_;safe_query=safety
 last_target=home
func front_distance(p:Vector3)->float:
 return (p-entrance).dot(outward)
func _ground(p:Vector3)->float:return realm.height_at(p.x,p.z)
func _horizontal(a:Vector3,b:Vector3)->float:
 return Vector2(a.x,a.z).distance_to(Vector2(b.x,b.z))
func external_position(p:Vector3,minimum:float=EXIT_CLEAR)->Vector3:
 var depth:=front_distance(p)
 if depth<minimum:p+=outward*(minimum-depth)
 # Limit patrol/chase to a finite sector around the physical lair mouth.
 var d:=p-entrance;d.y=0
 if d.length()>115.0:p=entrance+d.normalized()*115.0
 if safe_query.is_valid() and safe_query.call(p):p=entrance+outward*EXIT_CLEAR
 return p
func _target(p:Vector3,h:float)->Vector3:
 p.y=_ground(p)+h
 return p
func _move(a:Node3D,goal:Vector3,dt:float,speed:float,clearance:float,face:Vector3=Vector3.INF)->bool:
 var p:=a.position
 var d:=goal-p
 var flat:=Vector3(d.x,0,d.z)
 var distance:=flat.length()
 var old_yaw:=a.rotation.y
 var steered_flight:=airborne or clearance>2.0
 var look:=flat
 if face.is_finite() and (distance<.6 or (not steered_flight and speed_now<.08)):
  look=face-a.position;look.y=0.0
 if look.length()>.15:
  var desired_yaw:=atan2(-look.x,-look.z)
  a.rotation.y=lerp_angle(old_yaw,desired_yaw,1.0-exp(-dt*(3.8 if steered_flight else 4.5)))
 var travel:=flat.normalized()
 var turn_factor:=1.0
 if steered_flight and distance>.04:
  # Drive the physical flight vector forward from the actual mesh-facing
  # heading. Never translate sideways/backwards while the dragon turns.
  var forward:=Vector3(-sin(a.rotation.y),0,-cos(a.rotation.y))
  turn_factor=clampf(.55+.45*forward.dot(travel),.27,1.0)
  travel=forward
 var requested:=minf(speed*turn_factor,distance/maxf(.005,dt))
 speed_now=move_toward(speed_now,requested,dt*(8.0 if steered_flight else 6.0))
 var step:=minf(distance,dt*speed_now)
 var next:=p+travel*step if distance>.04 else p
 if safe_query.is_valid() and safe_query.call(next):
  speed_now=0.0;motion_speed=0.0
  return false
 var floor:=_ground(next)+clearance
 var ahead:=next+travel*minf(3.0,distance)
 if clearance>2.0:floor=maxf(floor,_ground(ahead)+clearance)
 # Ascending wings push the body up; avoid a sudden 3m altitude jump
 # at the exact moment a ground dragon leaves the cave corridor.
 var vertical_rate:=6.7 if goal.y>p.y else 5.2
 next.y=maxf(floor,move_toward(p.y,goal.y,dt*vertical_rate))
 if clearance>2.0 and p.y-_ground(p)<clearance:
  next.y=maxf(_ground(next)+.25,move_toward(p.y,maxf(goal.y,floor),dt*vertical_rate))
 a.position=next
 motion_speed=Vector2(next.x-p.x,next.z-p.z).length()/maxf(.005,dt)
 var actual_clearance:=next.y-_ground(next)
 var was_airborne:=airborne
 airborne=actual_clearance>(.85 if was_airborne else 1.25) or (clearance>2.0 and goal.y>p.y+.45)
 flight_pose="flight" if airborne else ("ground_walk" if motion_speed>.35 else "ground_idle")
 if airborne and actual_clearance<3.2:
  flight_pose="takeoff" if next.y>p.y else "landing"
 # Preserve the yaw used to compute movement. If landing approaches
 # the player, the neck/body can aim once feet touch; moving air passes
 # are always nose-first, including while the attacker winds up.
 var yaw_rate:=wrapf(a.rotation.y-old_yaw,-PI,PI)/maxf(.005,dt)
 var ascent:=(next.y-p.y)/maxf(.005,dt)
 var air_factor:=smoothstep(.7,3.4,actual_clearance) if airborne else 0.0
 var target_bank:=clampf(yaw_rate*.58,-.46,.46)*air_factor
 var target_pitch:=clampf(atan2(ascent,maxf(3.6,motion_speed))-.08,-.35,.31)*air_factor
 if flight_pose=="takeoff":target_pitch=maxf(target_pitch,.18)
 if flight_pose=="landing":target_pitch=maxf(target_pitch,.10)*smoothstep(.7,2.7,actual_clearance)
 bank_angle=lerpf(bank_angle,target_bank,1.-exp(-dt*4.1))
 climb_angle=lerpf(climb_angle,target_pitch,1.-exp(-dt*4.1))
 a.rotation.z=bank_angle
 a.rotation.x=climb_angle
 return _horizontal(a.position,goal)<.6 and absf(a.position.y-goal.y)<.7
func update(a:Node3D,hero:Vector3,dt:float,safe:bool)->bool:
 var vicinity:=minf(_horizontal(hero,entrance),_horizontal(hero,a.position))
 var interested:=vicinity<RETURN_RANGE and not safe
 # Far away, only finish a return route; do not animate or process idle flight.
 if not interested and state=="rest":
  return false
 if not interested and vicinity>VISIBILITY:
  far_clock+=dt
  if far_clock<.25:return false
  dt=far_clock;far_clock=0.0
 else:far_clock=0.0
 a.set_meta("breath_pass",maxf(0.0,float(a.get_meta("breath_pass",0.0))-dt))
 var inside:=front_distance(hero)<-6.0 and absf((hero-entrance).dot(outward.cross(Vector3.UP)))<22.0
 age+=dt
 match state:
  "rest":
   a.position.y=_ground(a.position)+.25
   airborne=false;motion_speed=0.0;speed_now=0.0;flight_pose="ground_idle"
   bank_angle=lerpf(bank_angle,0.0,1.-exp(-dt*4.0));climb_angle=lerpf(climb_angle,0.0,1.-exp(-dt*4.0))
   a.rotation.x=climb_angle;a.rotation.z=bank_angle
   if interested and not inside and age>1.1:
    state="exit";age=0.0
   elif interested and inside:
    var d:=hero-a.position;d.y=0
    if d.length()>.2:a.rotation.y=lerp_angle(a.rotation.y,atan2(-d.x,-d.z),1.0-exp(-dt*4))
    return true # original boss combat inside its den
  "exit":
   # Straight central corridor keeps wings away from the rock arch.
   var goal:=_target(entrance+outward*EXIT_CLEAR,.25)
   if _move(a,goal,dt,7.4,.25):
    state="patrol";age=0.0
  "patrol","chase":
   if not interested or inside:
    state="return_air";age=0.0;landing_point=Vector3.INF
   else:
    var distance:=_horizontal(hero,a.position)
    if distance<70.0 and not safe:state="chase"
    var goal:Vector3
    if state=="chase":
     var away:=a.position-hero;away.y=0
     if away.length()<.1:away=outward
     # 5 seconds out of each 12 are a vulnerable landing pass: close
     # toward the hero, then hold that grounded spot instead of retreating.
     var attack_cycle:=fmod(age+phase*2.0,12.0)
     var low:=attack_cycle>7.0
     if low:
      if not landing_point.is_finite():
       var candidate:=external_position(hero+away.normalized()*4.5)
       if _landing_allowed(candidate):landing_point=candidate
      goal=landing_point if landing_point.is_finite() else external_position(hero+away.normalized()*13.0)
     else:
      landing_point=Vector3.INF
      # A moving curved pass instead of hovering at a point 13m from player.
      var radial:=away.normalized()
      var orbit_radius:=13.5+sin(age*.71+phase)*3.5
      var diving:=float(a.get_meta("windup",-1.0))>=0.0 or float(a.get_meta("breath_pass",0.0))>0.0
      if diving:
       # A short nose-on powered firing pass, not a sideways orbit.
       # Keep the actual snout ahead of the victim while the jaw opens.
       # When already inside the standoff, stop advancing and turn on
       # the spot with flap animation; never fly backwards to retreat.
       goal=a.position if distance<12.0 else external_position(hero+radial*12.0)
      else:
       goal=external_position(hero+radial.rotated(Vector3.UP,.65)*orbit_radius)
     low=low and landing_point.is_finite()
     var attacking:=float(a.get_meta("windup",-1.0))>=0.0 or float(a.get_meta("breath_pass",0.0))>0.0
     var height:=.55 if low else (ATTACK_HEIGHT-1.2 if attacking else ATTACK_HEIGHT+sin(age*.85)*1.5)
     goal=_target(goal,height)
     var flight_speed:=6.0 if low or attacking else 10.5
     _move(a,goal,dt,flight_speed,.25 if low else 3.0,hero if low or attacking else Vector3.INF)
     return distance<33.0
    var side:=outward.cross(Vector3.UP)
    var angle:=age*.33+phase
    goal=_target(external_position(entrance+outward*(51.0+cos(angle)*18.0)+side*sin(angle)*25.0),13.0+sin(angle)*3.0)
    _move(a,goal,dt,10.5,4.0)
  "return_air":
   var goal:=_target(entrance+outward*EXIT_CLEAR,.25)
   if _move(a,goal,dt,9.0,.25):
    state="return_cave";age=0.0
  "return_cave":
   if _move(a,_target(home,.25),dt,7.4,.25):
    state="rest";age=0.0
 return false

func _landing_allowed(p:Vector3)->bool:
 if not realm.legal_position(p) or (safe_query.is_valid() and safe_query.call(p)):return false
 var base:=_ground(p)
 for off in [Vector3(2,0,0),Vector3(-2,0,0),Vector3(0,0,2),Vector3(0,0,-2)]:
  if absf(_ground(p+off)-base)>1.4:return false
 return true
