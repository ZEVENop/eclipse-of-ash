extends SceneTree
## Same player position and ordinary game camera from Castle Approach
## bonfire, no drone, no zoom, with actual new rock-clear sky paths.
const FPS:=12
var g:Node3D
var w:Node3D
var folder:="res://QA/v15/bonfire_sky_frames"
var caption:Label
var frames_saved:=0
func _initialize()->void:call_deferred("run")
func sky_tick()->void:
 w.update(1./FPS,g.camera.global_position)
 for e in w.flybys:
  if e.actor.rig and e.actor.rig.player.active:e.actor.rig.player.advance(1./FPS)
 g.realm.update_realm(1./FPS,g.camera.global_position)
func aim_bonfire(at:Vector3,instant:bool=false)->void:
 var d:Vector3=at-(g.hero.position+Vector3.UP*1.05)
 var horizontal:=Vector2(d.x,d.z).length()
 g.camera_yaw=atan2(-d.x,-d.z)
 g.pitch=clampf(atan2(d.y,horizontal),deg_to_rad(-65.),deg_to_rad(65.))
 if instant:
  g.smooth_yaw=g.camera_yaw;g.smooth_pitch=g.pitch
 g._update_camera(1./FPS)
func aimed_point(record:Dictionary,t:float)->Vector3:
 var angle:=t*float(record.rate)+float(record.phase)
 var r:Vector2=record.radius
 return w.flyby_center+Vector3(record.center)+Vector3(cos(angle)*r.x,sin(angle*1.5)*(5.0 if record.dragon else 2.5),sin(angle)*r.y)+Vector3.UP*(4.5 if record.dragon else 2.6)
func snap()->void:
 await process_frame;await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 if img and not img.is_empty():
  img.save_png(folder+"/%04d.png"%frames_saved);frames_saved+=1
func run()->void:
 if DisplayServer.get_name()=="headless":quit(1);return
 root.size=Vector2i(960,540);DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
 g=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.realm.set_quality("medium");root.scaling_3d_scale=.90
 g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(17.5)
 var fire:Node3D=g.bonfires[1]
 g._teleport(fire.position+Vector3(1.,0.,0.))
 await physics_frame
 g._rest_at(fire);g.set_physics_process(false)
 g.first_person=false
 g.camera.make_current()
 w=g.battle.faction_war
 for i in range(5):w._ensure_flybys()
 var layer:=CanvasLayer.new();root.add_child(layer);layer.layer=101
 caption=Label.new();layer.add_child(caption);caption.position=Vector2(20,100)
 caption.add_theme_font_size_override("font_size",19);caption.add_theme_color_override("font_outline_color",Color(.02,.01,.03));caption.add_theme_constant_override("outline_size",6)
 # The dragon is near its western ellipse's closest pass above the player,
 # with enough camera lead for stationary viewing through several strokes.
 var dragon_rec:Dictionary=w.flybys[3]
 w.flight_clock=.05
 sky_tick()
 caption.text="CASTLE BONFIRE • NATIVE PLAYER CAMERA • SKY DRAGON"
 aim_bonfire(aimed_point(dragon_rec,w.flight_clock+1.2),true)
 for i in range(36):
  sky_tick();g._update_camera(1./FPS);await snap()
 var krec:Dictionary=w.flybys[0]
 w.flight_clock=8.0
 sky_tick()
 caption.text="CASTLE BONFIRE • LOOK EAST • ARMORED KNIGHT"
 aim_bonfire(aimed_point(krec,w.flight_clock+1.2),true)
 for i in range(36):
  sky_tick();g._update_camera(1./FPS);await snap()
 # Same regular game camera at night. The model is visibly large enough
 # from the owner's original bonfire vantage, not a separate inspection cam.
 g.realm.set_time_of_day(22.2);g.realm.moon_light.shadow_enabled=false
 w.flight_clock=.05;sky_tick()
 caption.text="CASTLE BONFIRE • NIGHT SKY • SAFE ABOVE WATCHING MOUNTAIN"
 aim_bonfire(aimed_point(dragon_rec,w.flight_clock+.8),true)
 for i in range(24):
  sky_tick();g._update_camera(1./FPS);await snap()
 print("BONFIRE_SKY_NATURAL ",frames_saved," actual_camera_fov=",g.camera.fov," resting=",g.resting," player_pos=",g.hero.position," dragon_peak_clearance=",w.sky_dragon_floor-w.mountain_peak_y)
 # Same production actors, closer inspection after the actual player shot
 # so the revised hip/knee/paw tucking is legible in the recording.
 g.ui.hide();g.realm.set_time_of_day(14.0)
 var close_cam:=Camera3D.new();root.add_child(close_cam);close_cam.fov=65;close_cam.far=750;close_cam.make_current()
 w.flight_clock=.15;sky_tick()
 var dragon:Node3D=dragon_rec.actor
 var df:Vector3=-dragon.global_transform.basis.z;df.y=0.;df=df.normalized()
 var dr:Vector3=df.cross(Vector3.UP)
 var dp:=dragon.position+Vector3.UP*4.2
 close_cam.position=dp+dr*33.+df*13.+Vector3.UP*7.
 close_cam.look_at(dp+df*9.)
 g.realm.update_realm(.016,close_cam.global_position)
 caption.position=Vector2(20,18)
 caption.text="CLOSE INSPECTION CAMERA • ONYX TUCKED PAWS / WING STROKE"
 for i in range(24):
  sky_tick();g.realm.update_realm(.016,close_cam.global_position);await snap()
 w.flight_clock=8.0;sky_tick()
 var knight:Node3D=krec.actor
 var kf:Vector3=-knight.global_transform.basis.z;kf.y=0.;kf=kf.normalized()
 var kr:Vector3=kf.cross(Vector3.UP)
 var kp:=knight.position+Vector3.UP*2.8
 close_cam.position=kp+kr*16.+kf*11.+Vector3.UP*4.
 close_cam.look_at(kp+kf*4.)
 g.realm.update_realm(.016,close_cam.global_position)
 caption.text="CLOSE INSPECTION CAMERA • KNIGHT TUCKED LEGS / FORWARD LEAN"
 for i in range(24):
  sky_tick();g.realm.update_realm(.016,close_cam.global_position);await snap()
 print("BONFIRE_SKY_RESULT ",frames_saved," natural player + close actual actor footage")
 quit(0 if frames_saved==144 and g.resting else 1)
