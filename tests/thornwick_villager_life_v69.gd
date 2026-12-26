extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print("TOWN69_","PASS" if ok else "FAIL"," ",label)
 if not ok:failures+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g)
 for i in range(8):await physics_frame
 g.start_game(false,false)
 for i in range(12):await physics_frame
 g.set_physics_process(false)
 var r:Node3D=g.realm
 g._teleport(Vector3(r.path_x(-13.),r.road_y(-13.),-13.))
 for i in range(3):await physics_frame
 r.update_realm(.21,Vector3(0.,3.,-15.))
 var villagers:Array=r.villagers
 check(villagers.size()==4,"exact four original central village actors")
 var routes_ok:=true;var safe:=true;var unique:Dictionary={}
 for v in villagers:
  routes_ok=routes_ok and v.prepared and v.route.size()>=9
  unique[v.node.get_instance_id()]=true
  for q in v.route:
   safe=safe and g.battle._safe(q) and absf(q.y-r.height_at(q.x,q.z))<.02 and absf(q.x-r.path_x(q.z))<=r.plaza_pavement_half(q.z)
 check(routes_ok and unique.size()==4,"four physically validated routes, no duplicate actors")
 check(safe,"route endpoints remain grounded on the safe paved side")
 if not routes_ok:quit(1);return
 var metrics:Array=[]
 for v in villagers:metrics.append({"lo":v.node.position.z,"hi":v.node.position.z,"dist":0.,"turn":0.,"walk":false,"idle":false,"step":0.})
 for k in range(600):
  for i in range(villagers.size()):
   var v:Dictionary=villagers[i]
   var n:Node3D=v.node;var last:=n.position;var yaw:float=n.rotation.y
   r.central_villager_life.step(r,v,1./30.,Vector3.INF)
   if v.rig.is_skeletal():v.rig.player.advance(1./30.)
   var m:Dictionary=metrics[i]
   m.lo=minf(m.lo,n.position.z);m.hi=maxf(m.hi,n.position.z)
   var step:float=n.position.distance_to(last)
   m.dist+=step;m.step=maxf(m.step,step);m.turn=maxf(m.turn,absf(wrapf(n.rotation.y-yaw,-PI,PI)))
   m.walk=m.walk or v.rig.current_state=="walk";m.idle=m.idle or v.rig.current_state=="idle"
   safe=safe and absf(n.position.y-r.height_at(n.position.x,n.position.z))<.02 and g.battle._safe(n.position)
 var active:=true;var smooth:=true
 for i in range(metrics.size()):
  var m:Dictionary=metrics[i];print("TOWN69_METRIC ",i," ",m)
  active=active and m.dist>5. and m.hi-m.lo>3. and m.walk and m.idle
  smooth=smooth and m.step<.06 and m.turn<.60
 check(active,"each civilian genuinely walks several metres, then idles")
 check(smooth and safe,"bounded step, smooth turn, exact ground and sanctuary")
 var v:Dictionary=villagers[0];var n:Node3D=v.node
 var ahead:=Vector3(0,0,-1)
 var found:=false
 for i in range(140):
  r.central_villager_life.step(r,v,1./30.,Vector3.INF)
  if v.pace_actual>.35:
   ahead=Vector3(-sin(n.rotation.y),0,-cos(n.rotation.y));found=true;break
 var last:=n.position
 var player:=last+ahead*.70
 for i in range(4):r.central_villager_life.step(r,v,1./30.,player)
 check(found and n.position.distance_to(last)<.002 and v.pace_actual==0.,"actual route yields rather than intersects a nearby player")
 # Advance the same game entry point that the normal Player uses.
 var before:Array[Vector3]=[]
 for q in villagers:before.append(q.node.position)
 g.set_physics_process(true)
 for i in range(150):await physics_frame
 g.set_physics_process(false)
 var moved:=0
 for i in range(villagers.size()):
  if villagers[i].node.position.distance_to(before[i])>.6:moved+=1
 check(moved>0,"actual Game physics dispatch visibly advances native villagers")
 r.update_realm(.3,Vector3(0,8,-185))
 var hidden:=true
 for q in villagers:hidden=hidden and not q.node.visible and not q.rig.player.active
 check(hidden,"outside the original low-cost visibility radius animation is inactive")
 g.survival.activate()
 check(r.villagers.is_empty(),"original survival removes living civilians")
 print("TOWN69_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
