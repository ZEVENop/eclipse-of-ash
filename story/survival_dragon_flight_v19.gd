extends "res://world/creator_dragon_flight.gd"
## When the Creator is high above the surface, patrol in their airspace;
## regular grounded encounters keep the native grounded/dive flight cycle.
func update(a:Node3D,hero:Vector3,dt:float,safe:bool)->bool:
 if safe or _horizontal(hero,home)>=55.0 or hero.y-_ground(hero)<9.0:
  return super.update(a,hero,dt,safe)
 age+=dt
 a.set_meta("breath_pass",maxf(0.0,float(a.get_meta("breath_pass",0.0))-dt))
 state="chase"
 var radial:=a.position-hero;radial.y=0.0
 if radial.length()<.1:radial=outward
 var attacking:=float(a.get_meta("windup",-1.0))>=0.0 or float(a.get_meta("breath_pass",0.0))>0.0
 var point:=hero+radial.normalized().rotated(Vector3.UP,.2 if attacking else .7)*(6.0 if attacking else 13.0)
 var offset:=point-home;offset.y=0.0
 if offset.length()>52.0:point=home+offset.normalized()*52.0
 var floor_height:=_ground(point)
 point.y=clampf(hero.y+2.0,floor_height+6.5,floor_height+40.0)
 _move(a,point,dt,10.5,3.0,hero)
 return _horizontal(a.position,hero)<32.0 and absf(hero.y-a.position.y)<32.0
