extends SceneTree
## Actual roster model in normal Player's real arena. Native normal camera
## and close inspection camera only: no mock model or altered enemy stats.
func _initialize()->void:call_deferred("run")
func frames(n:int)->void:
 for i in n:await process_frame
func snap(g:Node3D,name_:String)->void:
 await frames(3);await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("WOLF30_OUT")+"/"+name_+".png")
 print("WOLF30_VIS ",name_," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.start_game(false,false);await frames(4);g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(15.5)
 var q:=Vector3(218.,g.realm.height_at(218.,-118.),-118.);g._teleport(q,true)
 for i in range(4):await physics_frame
 g.set_physics_process(false)
 var p:Vector3=g.hero.position+Vector3.FORWARD*4.6;p.y=g.realm.height_at(p.x,p.z)
 var w:Node3D=g.battle.spawn_roster("shadow_dire_wolf",p)
 if not is_instance_valid(w):print("WOLF30_FAIL spawn");quit(1);return
 w.rotation.y=PI;g.battle._refresh_active_ai(false)
 var rig=w.rig
 if not rig or not rig.is_skeletal() or not rig.has("attack"):print("WOLF30_FAIL live rig");quit(1);return
 rig.play_state("idle",0.,0.,true);rig.player.seek(.1,true)
 g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=-.07;g.smooth_pitch=-.07;g.hero.rotation.y=0.;g.camera_safe_length=3.15;g._update_camera(1.)
 await snap(g,"normal_player")
 var cam:=Camera3D.new();cam.fov=48.;cam.far=1400.;root.add_child(cam)
 var front:Vector3=-w.global_basis.z.normalized();var side:Vector3=w.global_basis.x.normalized()
 var eye:Vector3=w.global_position+Vector3.UP*.85
 cam.global_position=eye+front*3.2+side*2.65+Vector3.UP*.45;cam.look_at(eye,Vector3.UP);cam.make_current()
 await snap(g,"idle_detail")
 rig.trigger("attack",0.);var attack:Animation=rig.player.get_animation(rig.animation_for("attack"))
 rig.player.pause();rig.player.seek(attack.length*.4625,true);await snap(g,"bite_contact")
 rig.release_action();rig.play_state("walk",2.65,0.,true);var walk:Animation=rig.player.get_animation(rig.animation_for("walk"));rig.player.advance(0.);rig.player.seek(walk.length*.25,true);rig.skeleton.force_update_all_bone_transforms();rig.player.pause()
 g.realm.set_time_of_day(20.5);g.ui.set_world_clock(g.realm.day_night.get_hour(),g.realm.day_night.get_phase_name());await snap(g,"night_gait")
 print("WOLF30_OK native mesh=",w.visual.scene_file_path," skeleton=",rig.skeleton.get_bone_count()," health=",w.health," envelope=",g.battle._camera_actor_envelope(w))
 cam.queue_free();g.queue_free();await process_frame;quit()
