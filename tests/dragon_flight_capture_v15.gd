extends SceneTree
## Native GL captures of actual current models and flying states from the
## full normal game. No replacement meshes. Captures successive wing poses.
var g:Node3D
var cam:Camera3D
var folder:="res://QA/v15/dragon_flight"
var captures:=0
func _initialize():call_deferred("run")
func snap(label:String,focus:Vector3,offset:Vector3)->void:
 cam.position=focus+offset;cam.look_at(focus)
 g.realm.ensure_world_at(focus);g.realm.update_realm(.016,cam.position);g.lairs.update_visibility(cam.position)
 await process_frame;await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 if img and not img.is_empty():
  img.save_png(folder+"/"+label+".png");captures+=1
func run()->void:
 if DisplayServer.get_name()=="headless":quit(1);return
 root.size=Vector2i(960,540)
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
 g=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);g.ui.hide()
 g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(14.0)
 cam=Camera3D.new();root.add_child(cam);cam.fov=64;cam.far=650;cam.make_current()
 var b:Node3D=g.battle;b.creator_allowed=false;b.creator_one_hit=false;b.invulnerability=99999.0
 for actor in b.enemies:
  if not b._is_dragon(actor) or not actor.has_meta("flight"):continue
  var flight:RefCounted=actor.get_meta("flight")
  var scout:Vector3=flight.entrance+flight.outward*124.0;scout.y=g.realm.height_at(scout.x,scout.z);g._teleport(scout)
  for i in range(320):
   b.update(.1)
   if actor.rig.player.active:actor.rig.player.advance(.1)
   if flight.state=="patrol" and flight.airborne and flight.front_distance(actor.position)>45.0 and actor.rig.current_state=="fly":break
  for n in range(3):
   var focus:Vector3=actor.position+Vector3.UP*3.4
   var side:Vector3=actor.transform.basis.x;var front:Vector3=-actor.transform.basis.z
   await snap(actor.kind+"-wing-"+str(n),focus,side*13.0+front*17.0+Vector3.UP*4.5)
   for i in range(4):b.update(.1);actor.rig.player.advance(.1)
  var far:Vector3=flight.entrance+flight.outward*280.;far.y=g.realm.height_at(far.x,far.z);g._teleport(far)
  for i in range(250):b.update(.12)
 var w:Node3D=b.faction_war
 for i in range(5):w._ensure_flybys()
 g._teleport(Vector3(w.flyby_center.x,g.realm.height_at(w.flyby_center.x,w.flyby_center.z),w.flyby_center.z))
 g.realm.set_time_of_day(22.5);g.realm.moon_light.shadow_enabled=false
 var knight:Node3D=w.flybys[0].actor;var dragon:Node3D=w.flybys[3].actor
 for i in range(14):
  w.update(.1,w.flyby_center)
  for e in w.flybys:e.actor.rig.player.advance(.1)
 for n in range(3):
  var midpoint:Vector3=(knight.position+dragon.position)*.5+Vector3.UP*3.0
  await snap("sky-separate-"+str(n),midpoint,Vector3(0,-14,104))
  var k:Vector3=knight.position+Vector3.UP*3.
  var side:Vector3=knight.transform.basis.x;var front:Vector3=-knight.transform.basis.z
  await snap("knight-wing-"+str(n),k,side*8.+front*10.+Vector3.UP*2.)
  for i in range(5):
   w.update(.1,w.flyby_center)
   for e in w.flybys:e.actor.rig.player.advance(.1)
 print("FLIGHT_CAPTURE_RESULT ",captures)
 quit(0 if captures==15 else 1)
