extends SceneTree
const FPS:=12
var g:Node3D
var cam:Camera3D
var caption:Label
var frame_index:=0
var folder:="/workspace/scratch/fed1e7243eb8/dragon-repair-qa/dragon-relief-native-frames"
func _initialize():call_deferred("run")
func snap()->void:
 await process_frame;await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 if img and not img.is_empty():img.save_png(folder+"/%04d.png"%frame_index);frame_index+=1
func manually_drive(n:Node)->void:
 if n is AnimationPlayer:n.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 for child in n.get_children():manually_drive(child)
func follow_dragon(a:Node3D,first:bool=false)->void:
 var forward:Vector3=-a.global_transform.basis.z;forward.y=0;forward=forward.normalized()
 var side:=forward.cross(Vector3.UP).normalized()
 var focus:=a.global_position+Vector3.UP*3.0
 var desired:=focus+side*18.+forward*7.+Vector3.UP*4.
 cam.position=desired if first else cam.position.lerp(desired,.28)
 cam.look_at(focus+forward*1.4)
func close_head(a:Node3D,first:bool=false)->void:
 var sk:Skeleton3D=a.rig.skeleton
 var head:Vector3=sk.to_global(sk.get_bone_global_pose(sk.find_bone("head")).origin)
 var jaw:Vector3=sk.to_global(sk.get_bone_global_pose(sk.find_bone("jaw_upper")).origin)
 var forward:Vector3=(jaw-head).normalized()
 var side:=forward.cross(Vector3.UP).normalized()
 var focus:=head.lerp(jaw,.55)+Vector3.UP*.45
 var desired:=focus+side*5.7+forward*5.1+Vector3.UP*1.8
 cam.position=desired if first else cam.position.lerp(desired,.48)
 cam.look_at(focus)
func run()->void:
 if DisplayServer.get_name()=="headless":quit(1);return
 root.size=Vector2i(960,540)
 DirAccess.make_dir_recursive_absolute(folder)
 g=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);g.ui.hide()
 g.realm.set_quality("medium");root.scaling_3d_scale=.9
 g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(14.0)
 cam=Camera3D.new();root.add_child(cam);cam.fov=58;cam.far=750;cam.make_current()
 var layer:=CanvasLayer.new();root.add_child(layer);layer.layer=101
 caption=Label.new();layer.add_child(caption);caption.position=Vector2(20,17)
 caption.add_theme_font_size_override("font_size",21);caption.add_theme_color_override("font_outline_color",Color(.02,.01,.03));caption.add_theme_constant_override("outline_size",8)
 var b:Node3D=g.battle;b.creator_allowed=false;b.creator_one_hit=false;b.invulnerability=99999.0
 manually_drive(g)
 for a in b.enemies:
  if not b._is_dragon(a) or not a.has_meta("flight"):continue
  var f:RefCounted=a.get_meta("flight")
  var scout:Vector3=f.entrance+f.outward*124.;scout.y=g.realm.height_at(scout.x,scout.z);g._teleport(scout)
  g.realm.set_time_of_day(14.0)
  for i in range(350):
   b.update(.1);a.rig.player.advance(.1)
   if f.state=="patrol" and f.airborne and f.front_distance(a.position)>45. and a.rig.current_state=="fly":break
  a.rig.release_action();a.rig.dragon_locomotion(true,10.5);a.rig.player.seek(0.,true)
  follow_dragon(a,true)
  g.realm.ensure_world_at(a.position);g.realm.update_realm(.016,cam.position);g.lairs.update_visibility(cam.position)
  var label:=str(a.get_meta("roster_record",{}).get("name",a.kind)).to_upper()
  caption.text=label+" | ARMORED SCALE RELIEF / FLIGHT"
  for n in range(30):
   b.update(1./FPS);a.rig.player.advance(1./FPS)
   follow_dragon(a)
   if n%12==0:g.realm.update_realm(.016,cam.position)
   await snap()
  caption.text=label+" | NATIVE HEAD CLOSE-UP"
  close_head(a,true)
  for n in range(18):
   b.update(1./FPS);a.rig.player.advance(1./FPS);close_head(a)
   if n==0:g.realm.update_realm(.016,cam.position)
   await snap()
  g.realm.set_time_of_day(23.0)
  caption.text=label+" | NIGHT SCALE RELIEF"
  for n in range(12):
   b.update(1./FPS);a.rig.player.advance(1./FPS);close_head(a)
   if n==0:g.realm.update_realm(.016,cam.position)
   await snap()
  var far:Vector3=f.entrance+f.outward*280.;far.y=g.realm.height_at(far.x,far.z);g._teleport(far)
  for i in range(220):b.update(.12)
 print("DRAGON_RELIEF_CAPTURE_RESULT ",frame_index)
 quit(0 if frame_index==180 else 1)
