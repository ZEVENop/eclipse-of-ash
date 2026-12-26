extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("FLIGHT_PASS " if ok else "FLIGHT_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in range(n):await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5);g.start_game(false,false);await frames(5)
 g.set_physics_process(false)
 var b=g.battle;var w=g.battle.faction_war
 for i in range(4):w._ensure_flybys()
 check(w.flybys.size()==4,"Four real aerial actors")
 for i in [1,2]:
  var a:Node3D=w.flybys[i].actor;var sk:Skeleton3D=a.rig.skeleton
  w.update(.05,w.flyby_center)
  var seat:Node3D=a.get_meta("broom")
  var hip:Vector3=a.to_local(sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Hips")).origin)
  check(absf(hip.y-seat.position.y)<.35,"Witch "+str(i)+" actual broom under seated pelvis")
  for side in ["L","R"]:
   var thigh:Vector3=a.to_local(sk.global_transform*sk.get_bone_global_pose(sk.find_bone("UpperLeg."+side)).origin)
   var knee:Vector3=a.to_local(sk.global_transform*sk.get_bone_global_pose(sk.find_bone("LowerLeg."+side)).origin)
   var foot:Vector3=a.to_local(sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Foot."+side)).origin)
   print("POSE ",i," ",side," thigh=",thigh," knee=",knee," foot=",foot," seat=",seat.position)
   check(absf(thigh.y-hip.y)<.35 and knee.z<thigh.z-.25 and foot.y<knee.y-.25,"Actual bent knee and hanging lower leg "+str(i)+side)
 for i in range(40):w.update(.05,w.flyby_center)
 check(is_instance_valid(w.flyby_breath) and w.flyby_breath.jet.mesh is CylinderMesh and w.flyby_breath.stream.multimesh.instance_count==w.flyby_breath.ember_count and w.flyby_breath.ember_count<=18,"Flying dragon mouth emits one continuous turbulent volume and bounded tiny sparks")
 b.creator_allowed=false;b.invulnerability=0;b.health=100.0
 for name in ["dragon","dragon_frost","dragon_onyx"]:
  var a:Node3D=null
  for e in b.enemies:
   if e.kind==name:a=e;break
  check(is_instance_valid(a),name+" actual boss exists")
  if not is_instance_valid(a):continue
  var p:Vector3=a.position+Vector3(0,0,12);p.y=g.realm.height_at(p.x,p.z)
  g._teleport(p);b.invulnerability=0.0;b.health=100.0
  for entry in b.dragon_breaths:
   if is_instance_valid(entry.fx):entry.fx.queue_free()
  b.dragon_breaths.clear();b._emit_dragon_breath(a)
  var expected:int=3 if name=="dragon" else 1
  check(b.dragon_breaths.size()==expected,name+" real jaw-bound fire streams: "+str(expected))
  var hp:float=b.health;var hits:int=b.breath_hits
  for i in range(25):b._update_dragon_breaths(.04);b.invulnerability=maxf(0,b.invulnerability-.04)
  check(b.breath_hits>hits and b.health<hp,name+" cone fire deals actual dodgeable combat damage")
 print("FLIGHT_RESULT "+("PASS" if failures==0 else "FAIL")+" failures="+str(failures));g.queue_free();await process_frame;quit(failures)
