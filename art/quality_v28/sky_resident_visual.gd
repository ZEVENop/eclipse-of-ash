extends SceneTree
## Actual normal-Player citadel actors, loaded through the real waygate.
## Camera-only inspection shots; no stand-in characters or artificial light.
func _initialize()->void:call_deferred("run")
func frames(n:int)->void:
 for i in range(n):await process_frame
func shot(g:Node3D,n:String)->void:
 await frames(3)
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("ARCANE28_OUT")+"/"+n+".png")
 print("ARCANE28_VIS ",n," draws=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," tris=",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
func aim(g:Node3D,target:Vector3)->void:
 var d:Vector3=target-(g.hero.position+Vector3.UP*1.6)
 g.camera_yaw=atan2(-d.x,-d.z);g.smooth_yaw=g.camera_yaw
 g.pitch=clampf(atan2(d.y,Vector2(d.x,d.z).length()),-.8,.95);g.smooth_pitch=g.pitch
 g.camera_safe_length=3.15;g.hero.rotation.y=g.camera_yaw;g._update_camera(1.0)
func inspect_actor(g:Node3D,cam:Camera3D,a:Node3D,n:String,dist:float,height:float)->void:
 var forward:Vector3=-a.global_basis.z.normalized()
 var eye:Vector3=a.global_position+Vector3.UP*height
 cam.global_position=eye+forward*dist+a.global_basis.x.normalized()*.36+Vector3.UP*.13
 cam.look_at(eye,Vector3.UP)
 cam.make_current()
 await shot(g,n)
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.start_game(false,false);await frames(3);g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(20.5)
 g.set_physics_process(false)
 var gate:Dictionary=g.sky_waygates.gates[0]
 g._teleport(gate.ground,true);await frames(3);g.action("talk");await frames(3)
 if not g.sky_waygates.is_visiting():print("ARCANE28_VIS_FAIL gate");quit(1);return
 var castle:Node3D=gate.castle
 var near:Vector3=castle.to_global(Vector3(0,.1,4.))
 g._teleport(near,true);g.set_physics_process(true)
 for i in range(5):await physics_frame
 g.set_physics_process(false);await frames(2)
 var crew:Node3D=g.realm.retro_world.get_node("AirborneCitadelCrew")
 # At the gate, let the real streamed crew complete initial creation; freeze
 # its actual route at a deterministic between-departure inspection instant.
 crew.set_process(false)
 for i in range(10):crew.update_crew(.31,g.hero.position,g.hero.position)
 var selected:Dictionary={}
 for c in crew.crews:
  if c.castle==castle:selected=c;break
 if selected.is_empty() or selected.actors.size()!=3:print("ARCANE28_VIS_FAIL resident count");quit(1);return
 for a in selected.actors:
  if a.get_meta("citadel_role")!="sky_patrol":
   a.set_meta("flight_time",0.0);a.set_meta("next_departure",crew.age+30.0)
 crew.update_crew(.31,g.hero.position,g.hero.position)
 aim(g,castle.to_global(Vector3(0,5.6,-11.5)));await shot(g,"nave_final")
 var witch:Node3D=selected.actors[0];var wizard:Node3D=selected.actors[1];var guard:Node3D=selected.actors[2]
 var cam:=Camera3D.new();cam.fov=58.0;cam.far=1400.0;root.add_child(cam)
 await inspect_actor(g,cam,witch,"witch_native",2.65,1.37)
 await inspect_actor(g,cam,wizard,"wizard_native",2.60,1.40)
 await inspect_actor(g,cam,guard,"guard_native",5.2,1.92)
 cam.queue_free()
 print("ARCANE28_VIS_OK live ",witch.name," / ",wizard.name," / ",guard.name," one authored grimoire ",wizard.get_meta("authored_grimoire",false))
 g.queue_free();await process_frame;quit()
