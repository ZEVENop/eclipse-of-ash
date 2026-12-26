extends RefCounted
## Four existing Thornwick civilians, one short paved-edge route each.
## Static checks happen once, before first visibility; no extra scene actors or navigation meshes.
const WALK_SPEEDS: Array[float] = [1.02, 0.86, 0.95, 0.90]
const ROUTE_HALF: float = 3.4
const CLEARANCE: float = 0.25
var probe:=SphereShape3D.new()

func _init()->void:
 probe.radius=CLEARANCE

func _point(realm:Node3D,z:float,side:float,inset:float)->Vector3:
 var x:float=realm.path_x(z)+side*maxf(1.05,realm.plaza_pavement_half(z)-inset)
 return Vector3(x,realm.height_at(x,z),z)

func _clear_route(realm:Node3D,route:Array[Vector3])->bool:
 var space:=realm.get_world_3d().direct_space_state
 var q:=PhysicsShapeQueryParameters3D.new()
 q.shape=probe
 q.collision_mask=2 # Solid scenery/camera blockers only. Player yields handled separately.
 q.collide_with_areas=false
 q.collide_with_bodies=true
 for i in range(route.size()):
  var p:=route[i]
  if not p.is_finite() or p.z<=-42.0 or p.z>=8.0:return false
  q.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*.86)
  q.motion=Vector3.ZERO
  if not space.intersect_shape(q,1).is_empty():return false
  if i+1>=route.size():continue
  var delta:=route[i+1]-p
  if absf(delta.y)>.36:return false
  q.motion=delta
  var cast:=space.cast_motion(q)
  if cast.size()<2 or cast[0]<.999:return false
 return true

func prepare(realm:Node3D,v:Dictionary)->void:
 if v.get("prepared",false):return
 v.prepared=true
 var route:Array[Vector3]=[]
 # Alternate inset / shorten toward the original anchor, never leave the paved side.
 for half in [ROUTE_HALF, 2.5, 1.7]:
  for inset in [.85,1.10,.58]:
   route.clear()
   for i in range(9):route.append(_point(realm,float(v.z)+lerpf(-half,half,float(i)/8.),float(v.side),inset))
   if _clear_route(realm,route):
    v.route=route.duplicate()
    v.index=4
    v.direction=1 if int(v.variant)%2==0 else -1
    v.next=int(v.index)+int(v.direction)
    v.wait=.2+.4*int(v.variant)
    v.pace_actual=0.0
    var n:Node3D=v.node
    n.position=route[4]
    var direction:Vector3=route[int(v.next)]-n.position
    n.rotation.y=atan2(-direction.x,-direction.z)
    return
 # A blocked lane keeps the original civilian standing; do not teleport through obstacles.
 v.route=[]
 v.pace_actual=0.0

func step(realm:Node3D,v:Dictionary,dt:float,player:Vector3)->void:
 var n:Node3D=v.node
 var rig:RigDriver=v.rig
 var route:Array=v.get("route",[])
 var speed:=0.0
 if route.size()>1:
  if float(v.wait)>0.0:
   v.wait=maxf(0.,float(v.wait)-dt)
   v.pace_actual=0.0
  else:
   var target:Vector3=route[int(v.next)]
   var delta:=target-n.position
   delta.y=0.
   if delta.length()<.015:
    v.index=v.next
    if int(v.index)==0 or int(v.index)==route.size()-1:
     v.direction=-int(v.direction)
     v.wait=1.1+.31*int(v.variant)
     v.pace_actual=0.0
    v.next=int(v.index)+int(v.direction)
   else:
    var direction:=delta.normalized()
    var heading:=atan2(-direction.x,-direction.z)
    var error:=absf(wrapf(heading-n.rotation.y,-PI,PI))
    n.rotation.y=lerp_angle(n.rotation.y,heading,1.-exp(-dt*5.8))
    if error<.42:
     var limit:=WALK_SPEEDS[int(v.variant)%WALK_SPEEDS.size()]
     # Decelerate into the endpoint, not every waypoint.
     var end:Vector3=route[-1] if int(v.direction)>0 else route[0]
     var endpoint_distance:=Vector2(n.position.x-end.x,n.position.z-end.z).length()
     limit=minf(limit,maxf(.20,sqrt(2.3*endpoint_distance)))
     var prior:float=v.pace_actual
     var pace:=move_toward(prior,limit,dt*1.8)
     var proposed:=n.position+direction*minf(pace*dt,delta.length())
     proposed.y=realm.height_at(proposed.x,proposed.z)
     # Give the player room. No rigid-body collisions, damage or NPC path steal.
     var defer:=false
     if player.is_finite() and absf(player.y-n.position.y)<1.7:
      var a:=Vector2(n.position.x-player.x,n.position.z-player.z).length()
      var b:=Vector2(proposed.x-player.x,proposed.z-player.z).length()
      defer=b<1.12 and b<a
     if not defer:
      speed=Vector2(proposed.x-n.position.x,proposed.z-n.position.z).length()/maxf(dt,.001)
      n.position=proposed
     v.pace_actual=speed
    else:v.pace_actual=0.
 if rig and rig.is_skeletal():
  rig.frame_dt=dt
  rig.locomotion(speed)
