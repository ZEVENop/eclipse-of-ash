extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("PARTY104_PASS " if ok else "PARTY104_FAIL ")+msg)
 if not ok:failures+=1
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5);g.start_game(true,false);await frames(8)
 var z:float=44.
 g._teleport(Vector3(g.realm.path_x(z),g.realm.road_y(z),z));await frames(6)
 var party:Node3D=g.companions
 check(party.summon(4)==4,"Original four named allies and physical bodies summoned")
 g.action("mount");await frames(15)
 check(g.riding,"Actual live player mounted")
 var savings:=0;var records:=0;var exact:=true;var meshes:Dictionary={}
 for m in party.members:
  if not is_instance_valid(m.horse) or not m.horse.visible or not m.mounted or m.actor.rig.current_state!="mount":exact=false;continue
  var tack:Array=m.get("horse_tack_batches",[])
  if tack.size()!=3:exact=false
  for rec in tack:
   records+=1;savings+=int(rec.saved)
   if rec.node.mesh!=rec.merged or rec.node.skin.get_bind_count()!=50:exact=false
   var key:String=rec.node.name
   if meshes.has(key) and meshes[key]!=rec.merged:exact=false
   else:meshes[key]=rec.merged
 check(exact and records==12 and savings==124 and meshes.size()==3,"All four original mounted rigs share three exact tack batch meshes; 124 surface draws saved")
 party.set_mount_tack_batching(false)
 for m in party.members:
  for rec in m.get("horse_tack_batches",[]):
   if rec.node.mesh!=rec.original:exact=false
 party.set_mount_tack_batching(true)
 for m in party.members:
  for rec in m.get("horse_tack_batches",[]):
   if rec.node.mesh!=rec.merged:exact=false
 check(exact,"Actual per-mount A/B restoration preserves every original mesh")
 var start:Vector3=g.player_body.position
 for i in range(430):
  var p:Vector3=g.player_body.position
  var q:=Vector3(g.realm.path_x(p.z-1.5),p.y,p.z-1.5)
  var d:=q-p;g.camera_yaw=atan2(-d.x,-d.z);g.smooth_yaw=g.camera_yaw
  g.ui.joystick.axis=Vector2(0.,-.9)
  await physics_frame
 g.ui.joystick.reset();await frames(70)
 var travelled:float=g.player_body.position.distance_to(start)
 var stable:=true
 for m in party.members:
  if not m.mounted or absf(m.body.global_position.y-g._floor_y(m.body.global_position))>.8:stable=false
 print("PARTY104_METRIC travelled ",travelled," saved draws ",savings)
 check(travelled>30. and stable and party.active_count()==4,"Actual party mounted travel and original grounded horses retained")
 g.action("mount");await frames(25)
 for m in party.members:
  if m.mounted or m.horse.visible or absf(m.actor.position.y)>.02:stable=false
 check(stable,"Actual normal dismount restores original grounded companion animation")
 print("PARTY104_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
