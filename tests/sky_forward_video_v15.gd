extends SceneTree
## Current final western Onyx / eastern Knight routes, fixed world cameras.
const FPS:=12
var g:Node3D
var cam:Camera3D
var caption:Label
var war:Node3D
var folder:="res://QA/v15/sky_forward_final_frames"
var frame_no:=0
func _initialize():call_deferred("run")
func shot_camera(actor:Node3D,focus_y:float,distance:float,lead:float)->void:
 var focus:Vector3=actor.position+Vector3.UP*focus_y
 var forward:Vector3=-actor.global_transform.basis.z;forward.y=0.;forward=forward.normalized()
 var side:=forward.cross(Vector3.UP).normalized()
 # Front-biased 3/4 view reveals the real helm/armor and paired wings.
 cam.position=focus+forward*(distance*.85)+side*(distance*.85)+Vector3.UP*distance*.25
 cam.look_at(focus+forward*lead)
 g.realm.update_realm(.016,cam.position)
func tick()->void:
 war.update(1./FPS,war.flyby_center)
 for e in war.flybys:
  if e.actor.rig and is_instance_valid(e.actor.rig.player):e.actor.rig.player.advance(1./FPS)
func snap()->void:
 await process_frame;await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image()
 if img and not img.is_empty():
  img.save_png(folder+"/%04d.png"%frame_no);frame_no+=1
func run()->void:
 if DisplayServer.get_name()=="headless":quit(1);return
 root.size=Vector2i(960,540);DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
 g=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);g.ui.hide()
 g.realm.set_quality("medium");root.scaling_3d_scale=.85
 g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(14.0)
 cam=Camera3D.new();root.add_child(cam);cam.fov=64;cam.far=750;cam.make_current()
 var layer:=CanvasLayer.new();root.add_child(layer);layer.layer=101
 caption=Label.new();layer.add_child(caption);caption.position=Vector2(20,17)
 caption.add_theme_font_size_override("font_size",21);caption.add_theme_color_override("font_outline_color",Color(.02,.01,.03));caption.add_theme_constant_override("outline_size",8)
 war=g.battle.faction_war
 for i in range(5):war._ensure_flybys()
 g._teleport(Vector3(war.flyby_center.x,g.realm.height_at(war.flyby_center.x,war.flyby_center.z),war.flyby_center.z))
 var knight:Node3D=war.flybys[0].actor;var dragon:Node3D=war.flybys[3].actor
 for i in range(24):tick()
 shot_camera(knight,2.8,18.0,8.0)
 caption.text="ARMORED HOLLOW KNIGHT   |   SKINNED WING STROKE"
 for n in range(30):tick();await snap()
 shot_camera(dragon,4.5,28.0,10.0)
 caption.text="BLACK ONYX SKY DRAGON   |   NOSE-FIRST POWERED FLIGHT"
 for n in range(30):tick();await snap()
 g.realm.set_time_of_day(20.1)
 var midpoint:Vector3=(knight.position+dragon.position)*.5+Vector3.UP*3.
 cam.position=midpoint+Vector3(0,-16,104.);cam.fov=73;cam.look_at(midpoint)
 g.realm.update_realm(.016,cam.position)
 caption.text="OBSIDIAN SKY   |   INDEPENDENT WEST / EAST ELLIPSES"
 for n in range(36):tick();await snap()
 print("SKY_FORWARD_RESULT ",frame_no)
 quit(0 if frame_no==96 else 1)
