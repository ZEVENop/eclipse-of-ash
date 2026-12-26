extends "res://world/dragon_flight.gd"
## Open-world Creator spawn uses the same real forward-flight movement, bank,
## climb and skeletal locomotion as lair dragons, without a fabricated cave.
func setup_placed(owner:Node3D,a:Node3D,seed_:float,safety:Callable)->void:
 var heading:=Vector3(-sin(a.rotation.y),0,-cos(a.rotation.y))
 setup(owner,a,a.position+heading*2.0,seed_,safety)
 entrance=a.position
 home=a.position
 state="patrol"
 age=0.0
 airborne=a.position.y>_ground(a.position)+1.0
func relocate(a:Node3D)->void:
 home=a.position;entrance=a.position
 state="patrol";age=0.0;landing_point=Vector3.INF
 speed_now=0.0;motion_speed=0.0
func update(a:Node3D,hero:Vector3,dt:float,safe:bool)->bool:
 age+=dt
 a.set_meta("breath_pass",maxf(0.0,float(a.get_meta("breath_pass",0.0))-dt))
 var distance:=_horizontal(hero,a.position)
 var near_home:=_horizontal(hero,home)<55.0
 var goal:Vector3
 var attacking:=float(a.get_meta("windup",-1.0))>=0.0 or float(a.get_meta("breath_pass",0.0))>0.0
 if near_home and not safe:
  state="chase"
  var radial:=a.position-hero;radial.y=0
  if radial.length()<.1:radial=outward
  var low:=age>8.0 and fmod(age,12.0)>8.0
  var point:=hero+radial.normalized().rotated(Vector3.UP,0.20 if attacking else .7)*(5.5 if attacking else (5.0 if low else 13.0))
  var offset:=point-home;offset.y=0
  if offset.length()>52.0:point=home+offset.normalized()*52.0
  var ground_height:=_ground(point)
  goal=Vector3(point.x,ground_height+(.65 if low else 6.5),point.z)
  _move(a,goal,dt,6.0 if low or attacking else 10.5,.25 if low else 3.0,hero)
  return distance<32.0 and absf(hero.y-a.position.y)<32.0
 state="patrol"
 var angle:=age*.38+phase
 var point:=home+Vector3(cos(angle)*15.0,0,sin(angle)*15.0)
 goal=_target(point,10.0+sin(angle)*2.0)
 _move(a,goal,dt,9.5,3.5)
 return false
