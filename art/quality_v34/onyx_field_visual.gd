extends SceneTree
# Private actual-engine visual comparison in a clear physical Graveland
# location, using live original roster boss and native rig. QA pose only,
# not a campaign/playthrough or physical Android performance benchmark.
func _initialize():call_deferred("run")
func frames(n:int)->void:
 for i in range(n):await process_frame
func snap(n:String)->void:
 await frames(2);await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("ONYX_FIELD_OUT")+"/"+n+".png")
 print("ONYX_FIELD ",n," draw=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(3)
 g.start_game(false,false);await frames(3);g.set_physics_process(false)
 g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(15.3)
 var a:Node3D
 for e in g.battle.enemies:
  if is_instance_valid(e) and e.kind=="dragon_onyx" and e.has_meta("flight"):a=e;break
 if not is_instance_valid(a):print("ONYX_FIELD_FAIL native actor missing");quit(1);return
 var base:=Vector3(-3354.,0.,-1321.)
 g.realm.ensure_world_at(base);await physics_frame
 var site:=Vector3.ZERO;var score:=INF
 for x in range(-40,41,10):
  for z in range(-40,41,10):
   var q:=base+Vector3(x,0,z);q.y=g.realm.height_at(q.x,q.z)
   var valid:bool=g.realm.legal_position(q);var spread:=0.
   for off:Vector3 in [Vector3(8,0,0),Vector3(-8,0,0),Vector3(0,0,8),Vector3(0,0,-8),Vector3(0,0,16)]:
    var p:=q+off;p.y=g.realm.height_at(p.x,p.z)
    spread=maxf(spread,absf(p.y-q.y))
    if not g.realm.legal_position(p):valid=false
   if valid and spread<score:score=spread;site=q
 if score==INF:print("ONYX_FIELD_FAIL no suitable genuine site");quit(1);return
 var hero_site:Vector3=site+Vector3(0.,0.,13.);hero_site.y=g.realm.height_at(hero_site.x,hero_site.z)
 g._teleport(hero_site,true);await physics_frame
 a.position=site;a.rotation.y=PI;g.battle._refresh_active_ai(false);await physics_frame
 var rig=a.rig;var p:AnimationPlayer=rig.player
 var cam:=Camera3D.new();root.add_child(cam);cam.fov=43.;cam.far=900.
 cam.position=site+Vector3(19.,9.,21.);cam.look_at(site+Vector3.UP*3.8);cam.make_current()
 p.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 rig.release_action();p.stop();rig.dragon_locomotion(false,0.);p.advance(.3);p.seek(.4,true);rig.skeleton.force_update_all_bone_transforms()
 g.realm.update_realm(.25,cam.global_position)
 await snap("landed")
 cam.position=site+Vector3(6.,8.,11.);cam.look_at(site+Vector3(0.,5.,5.))
 await snap("head")
 a.position.y=site.y+13.;rig.release_action();p.stop();rig.dragon_locomotion(true,9.5);p.advance(.35);p.seek(1.05,true);rig.skeleton.force_update_all_bone_transforms()
 cam.position=site+Vector3(25.,23.,27.);cam.look_at(a.position+Vector3.UP*3.5)
 await snap("flight")
 rig.release_action();rig.trigger("attack",0.);p.advance(.20);p.seek(.9,true);rig.skeleton.force_update_all_bone_transforms()
 g.battle._refresh_active_ai(false);g.battle._emit_dragon_breath(a)
 g.battle._update_dragon_breaths(.13)
 cam.position=site+Vector3(28.,22.,18.);cam.look_at(a.position+Vector3(0.,2.,5.))
 await snap("breath")
 print("ONYX_FIELD_RESULT 0 actual hp=",a.health," skeleton=",rig.skeleton.get_bone_count()," site=",site," spread=",score)
 g.queue_free();cam.queue_free();await process_frame;quit()
