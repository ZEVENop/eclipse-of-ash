extends SceneTree
## Final tucked combat actors and larger authored Knight. Fixed-world
## native cameras and actual Bonfire player camera; no mock flight actors.
const FPS:=12
const COUNT:=24
var g:Node3D
var cam:Camera3D
var folder:="res://QA/v15/flight_locked_final_frames"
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
  caption.text=str(actor.get_meta("roster_record",{}).get("name",actor.kind)).to_upper()+"   |   FORWARD FLIGHT / TUCKED PAWS"
  for n in range(COUNT):
   b.update(1./FPS);actor.rig.player.advance(1./FPS);await snap()
  var far:Vector3=f.entrance+f.outward*280.;far.y=g.realm.height_at(far.x,far.z);g._teleport(far)
  for i in range(250):b.update(.12)
 # Actual Bonfire player camera, now using the user's normal FPP option so
 # the camp's near label does not obscure the east-side Knight.
 var w:Node3D=b.faction_war
 for i in range(5):w._ensure_flybys()
 var fire:Node3D=g.bonfires[1]
 g._teleport(fire.position+Vector3(1.8,0,0))
 await physics_frame
 g._rest_at(fire);g.first_person=true;g.camera.make_current();g.ui.show()
 g.realm.set_time_of_day(17.5)
 w.flight_clock=8.0
 w.update(.1,g.camera.global_position)
 var knight:Node3D=w.flybys[0].actor
 var rec:Dictionary=w.flybys[0]
 var angle:float=(w.flight_clock+1.3)*float(rec.rate)+float(rec.phase)
 var r:Vector2=rec.radius
 var focus:Vector3=w.flyby_center+Vector3(rec.center)+Vector3(cos(angle)*r.x,sin(angle*1.5)*2.5,sin(angle)*r.y)+Vector3.UP*4.0
 var d:Vector3=focus-(g.hero.position+Vector3.UP*1.05)
 g.camera_yaw=atan2(-d.x,-d.z)
 g.pitch=clampf(atan2(d.y,Vector2(d.x,d.z).length()),deg_to_rad(-65.),deg_to_rad(65.))
 g.smooth_yaw=g.camera_yaw;g.smooth_pitch=g.pitch
 g._update_camera(1./FPS)
 caption.position=Vector2(20,100)
 caption.text="CASTLE BONFIRE • ACTUAL PLAYER CAMERA • ARMORED KNIGHT"
 for n in range(36):
  w.update(1./FPS,g.camera.global_position)
  for e in w.flybys:e.actor.rig.player.advance(1./FPS)
  g._update_camera(1./FPS);g.realm.update_realm(.016,g.camera.global_position)
  await snap()
 print("LOCKED_KNIGHT_NATURAL actual_fov=",g.camera.fov," resting=",g.resting," scale=",knight.visual.scale)
 # Close inspection camera only after the actual player perspective, makes
 # the same actor's plates, halberd, knee tuck and wing articulation visible.
 g.ui.hide();cam.make_current();g.realm.set_time_of_day(14.0)
 w.flight_clock=8.0;w.update(.1,w.flyby_center)
 var k:Vector3=knight.position+Vector3.UP*4.0
 var kforward:Vector3=-knight.transform.basis.z;kforward.y=0.;kforward=kforward.normalized()
 var kside:=kforward.cross(Vector3.UP).normalized()
 cam.position=k+kside*18.+kforward*16.+Vector3.UP*4.
 cam.look_at(k+kforward*5.)
 g.realm.update_realm(.016,cam.global_position)
 caption.position=Vector2(20,17)
 caption.text="CLOSE INSPECTION • KNIGHT FORWARD LEAN / TUCKED LEGS"
 for n in range(COUNT):
  w.update(1./FPS,w.flyby_center)
  for e in w.flybys:e.actor.rig.player.advance(1./FPS)
  g.realm.update_realm(.016,cam.global_position)
  await snap()
 print("LOCKED_CAPTURE_RESULT ",frame_index)
 quit(0 if frame_index==132 else 1)
