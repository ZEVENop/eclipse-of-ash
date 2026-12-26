extends SceneTree
var g:Node3D
var cam:Camera3D
var war:Node3D
var folder:String
func _initialize():call_deferred("run")
func shot_camera(actor:Node3D)->void:
 var sk:Skeleton3D=actor.rig.skeleton
 var head:Vector3=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Head")).origin
 var hip:Vector3=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("Hips")).origin
 var focus:Vector3=(head+hip)*.5 - Vector3.UP*.7
 var forward:Vector3=-actor.global_transform.basis.z;forward.y=0.;forward=forward.normalized()
 var side:=forward.cross(Vector3.UP).normalized()
 cam.position=focus+forward*15.5+side*5.0+Vector3.UP*1.7
 cam.look_at(focus)
func run()->void:
 if DisplayServer.get_name()=="headless":quit(1);return
 root.size=Vector2i(960,540);folder=OS.get_environment("FLIGHT_OUT");DirAccess.make_dir_recursive_absolute(folder)
 g=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);g.ui.hide()
 g.realm.set_quality("medium");root.scaling_3d_scale=1.0
 g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(14.0)
 cam=Camera3D.new();root.add_child(cam);cam.fov=57;cam.far=750;cam.make_current()
 war=g.battle.faction_war
 for i in range(5):war._ensure_flybys()
 g._teleport(Vector3(war.flyby_center.x,g.realm.height_at(war.flyby_center.x,war.flyby_center.z),war.flyby_center.z))
 var knight:Node3D=war.flybys[0].actor
 for i in range(31):
  war.update(1./12,war.flyby_center)
  for e in war.flybys:
   if e.actor.rig and is_instance_valid(e.actor.rig.player):e.actor.rig.player.advance(1./12)
  if i in [20,23,26,29]:
   shot_camera(knight);g.realm.update_realm(.016,cam.position)
   await process_frame;await RenderingServer.frame_post_draw
   var img:=root.get_texture().get_image()
   img.save_png(folder+"/flight_%02d.png"%i)
 print("NATIVE_FLIGHT_CAPTURED")
 quit()
