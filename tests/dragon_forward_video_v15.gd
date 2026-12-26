extends SceneTree
## Actual in-game compatibility renderer. Fixed-world cameras, not rig
## turntables; 12 captured native renders/s show heading relative to scenery.
const FPS:=12
const COUNT:=24
var g:Node3D
var cam:Camera3D
var folder:="res://QA/v15/dragon_forward_frames"
var frame_index:=0
var layer:CanvasLayer
var caption:Label
func _initialize():call_deferred("run")
func setup_camera(focus:Vector3,side:Vector3,forward:Vector3,distance:float=20.0)->void:
 cam.position=focus+side*distance+forward*(distance*.42)+Vector3.UP*(distance*.34)
 cam.look_at(focus+forward*6.+Vector3.UP*2.)
 g.realm.ensure_world_at(focus);g.realm.update_realm(.016,cam.position);g.lairs.update_visibility(cam.position)
func snap()->void:
 await process_frame;await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 if img and not img.is_empty():
  img.save_png(folder+"/%04d.png"%frame_index);frame_index+=1
func run()->void:
 if DisplayServer.get_name()=="headless":quit(1);return
 root.size=Vector2i(960,540)
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
 g=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);g.ui.hide()
 g.realm.set_quality("medium");root.scaling_3d_scale=.85
 g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(14.0)
 cam=Camera3D.new();root.add_child(cam);cam.fov=66;cam.far=750;cam.make_current()
 layer=CanvasLayer.new();root.add_child(layer);layer.layer=101
 caption=Label.new();layer.add_child(caption);caption.position=Vector2(20,17)
 caption.add_theme_font_size_override("font_size",21);caption.add_theme_color_override("font_outline_color",Color(.02,.01,.03));caption.add_theme_constant_override("outline_size",8)
 var b:Node3D=g.battle;b.creator_allowed=false;b.creator_one_hit=false;b.invulnerability=99999.0
 for actor in b.enemies:
  if not b._is_dragon(actor) or not actor.has_meta("flight"):continue
  var f:RefCounted=actor.get_meta("flight")
  var scout:Vector3=f.entrance+f.outward*124.0;scout.y=g.realm.height_at(scout.x,scout.z);g._teleport(scout)
  for i in range(350):
   b.update(.1);actor.rig.player.advance(.1)
   if f.state=="patrol" and f.airborne and f.front_distance(actor.position)>45.0 and actor.rig.current_state=="fly":break
  var focus:Vector3=actor.position+Vector3.UP*3.2
  var forward:Vector3=-actor.global_transform.basis.z;forward.y=0.;forward=forward.normalized()
  var side:=forward.cross(Vector3.UP).normalized()
  setup_camera(focus,side,forward,24.)
  caption.text=str(actor.get_meta("roster_record",{}).get("name",actor.kind)).to_upper()+"   |   REAL GAME FLIGHT"
  for n in range(COUNT):
   b.update(1./FPS);actor.rig.player.advance(1./FPS);await snap()
  var far:Vector3=f.entrance+f.outward*280.;far.y=g.realm.height_at(far.x,far.z);g._teleport(far)
  for i in range(250):b.update(.12)
 # The castle scene includes the actual sky assets on non-overlapping flight
 # lanes. First closer Knight shot, then wide view with both entities.
 var w:Node3D=b.faction_war
 for i in range(5):w._ensure_flybys()
 g._teleport(Vector3(w.flyby_center.x,g.realm.height_at(w.flyby_center.x,w.flyby_center.z),w.flyby_center.z))
 g.realm.set_time_of_day(16.1)
 var knight:Node3D=w.flybys[0].actor;var dragon:Node3D=w.flybys[3].actor
 for i in range(20):
  w.update(.1,w.flyby_center)
  for e in w.flybys:e.actor.rig.player.advance(.1)
 var k:Vector3=knight.position+Vector3.UP*2.9
 var kforward:Vector3=-knight.transform.basis.z;kforward.y=0.;kforward=kforward.normalized()
 setup_camera(k,kforward.cross(Vector3.UP),kforward,13.5)
 caption.text="HOLLOW WINGED KNIGHT   |   AUTHORED ARMOR + RIGGED WINGS"
 for n in range(COUNT):
  w.update(1./FPS,w.flyby_center)
  for e in w.flybys:e.actor.rig.player.advance(1./FPS)
  await snap()
 g.realm.set_time_of_day(20.1)
 var midpoint:Vector3=(knight.position+dragon.position)*.5+Vector3.UP*3.
 cam.position=midpoint+Vector3(0,-10,113.);cam.look_at(midpoint)
 g.realm.update_realm(.016,cam.position)
 caption.text="CASTLE SKY   |   SEPARATE EAST KNIGHT / WEST DRAGON LANES"
 for n in range(COUNT):
  w.update(1./FPS,w.flyby_center)
  for e in w.flybys:e.actor.rig.player.advance(1./FPS)
  await snap()
 print("FORWARD_VIDEO_RESULT ",frame_index)
 quit(0 if frame_index==COUNT*5 else 1)
