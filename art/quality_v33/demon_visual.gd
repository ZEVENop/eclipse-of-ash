extends SceneTree
func _initialize()->void:call_deferred("run")
func frames(n:int)->void:
 for i in range(n):await process_frame
func snap(g:Node3D,name_:String)->void:
 await frames(3);await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("HOUND32_OUT")+"/"+name_+".png")
 print("HOUND32_VIS ",name_," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.start_game(false,false);await frames(4);g.realm.set_quality("medium")
 g.set_physics_process(false);g._activate_demon_realm();await frames(5)
 var batch:MultiMeshInstance3D=g.demon_realm.pocket.get_node("BatchedObsidianSpires")
 var max_error:=0.
 for i in range(batch.multimesh.instance_count):
  var a:=batch.multimesh.get_instance_transform(i)
  var b:Transform3D=g.demon_realm.spire_transforms[i]
  max_error=maxf(max_error,a.origin.distance_to(b.origin))
  for basis in [Vector3.RIGHT,Vector3.UP,Vector3.FORWARD]:
   max_error=maxf(max_error,(a.basis*basis).distance_to(b.basis*basis))
 print("DEMON33_GL_TRANSFORM ",max_error," instances=",batch.multimesh.instance_count)
 if max_error>.001:print("DEMON33_GL_FAIL actual transform readback");quit(1);return
 var p:Vector3=g.demon_realm._p(0.,8.) # actual unobstructed central Ashen Wilds path
 var hero_site:=p+Vector3(0,0,4.6);hero_site.y=p.y
 g._teleport(hero_site,true);await physics_frame
 g._physics_process(.016);await frames(2)
 var w:Node3D=g.battle.spawn_roster("hellhound",p)
 if not is_instance_valid(w):print("HOUND32_FAIL spawn");quit(1);return
 w.rotation.y=PI;g.battle._refresh_active_ai(false)
 var rig=w.rig
 if not rig or not rig.is_skeletal() or not rig.has("attack"):print("HOUND32_FAIL live rig");quit(1);return
 rig.play_state("idle",0.,0.,true);rig.player.seek(.1,true)
 g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=-.07;g.smooth_pitch=-.07;g.hero.rotation.y=0.;g.camera_safe_length=3.15;g._update_camera(1.)
 await snap(g,"normal_player")
 var cam:=Camera3D.new();cam.fov=48.;cam.far=1400.;cam.environment=g.demon_realm.environment;root.add_child(cam)
 var front:Vector3=-w.global_basis.z.normalized();var side:Vector3=w.global_basis.x.normalized()
 var eye:Vector3=w.global_position+Vector3.UP*1.0
 cam.global_position=eye+front*3.30+side*2.75+Vector3.UP*.48;cam.look_at(eye,Vector3.UP);cam.make_current()
 await snap(g,"idle_detail")
 cam.global_position=eye+front*2.6-side*3.1+Vector3.UP*.38;cam.look_at(eye,Vector3.UP)
 await snap(g,"right_flank")
 rig.trigger("attack",0.);var attack:Animation=rig.player.get_animation(rig.animation_for("attack"))
 rig.player.advance(0.);rig.player.seek(attack.length*.4625,true);rig.skeleton.force_update_all_bone_transforms();rig.player.pause()
 await snap(g,"bite_contact")
 print("HOUND32_OK native mesh=",w.visual.scene_file_path," skeleton=",rig.skeleton.get_bone_count()," health=",w.health," envelope=",g.battle._camera_actor_envelope(w))
 cam.queue_free();g.queue_free();await process_frame;quit()
