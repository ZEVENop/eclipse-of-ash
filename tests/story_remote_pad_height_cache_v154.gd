extends SceneTree
var fails:=0
var draws:Dictionary={}
var real_gl:=false
func frames(n:int):
 for i in n:await physics_frame
func capture(label:String):
 if not real_gl:return
 RenderingServer.render_loop_enabled=true
 for i in 8:await process_frame;await RenderingServer.frame_post_draw
 var d:=Vector2i(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
 draws[label]=d;root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+label+".png")
 print("PAD154_RENDER ",label," ",d.x," ",d.y)
 RenderingServer.render_loop_enabled=false
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("PAD154_PASS " if ok else "PAD154_FAIL ")+msg)
 if not ok:fails+=1
func sample(stream:Node3D,points:Array[Vector2],mode:int)->Array:
 var h:=PackedFloat64Array();h.resize(points.size())
 var start:=Time.get_ticks_usec()
 for i in points.size():
  var p:=points[i]
  h[i]=stream.height_at(p.x,p.y) if mode==0 else stream.terrain_height(p.x,p.y)
 return [Time.get_ticks_usec()-start,h]
func run():
 root.size=Vector2i(960,540);real_gl=not OS.get_environment("NPC_CAPTURE_DIR").is_empty()
 if real_gl:RenderingServer.render_loop_enabled=false
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g)
 for i in 8:await physics_frame
 g.ui.request_start(true,false,false,false);g.ui.confirm_class()
 for i in 10:await physics_frame
 g.process_mode=Node.PROCESS_MODE_DISABLED
 var s:Node3D=g.realm.expanse;var cache:PackedFloat64Array=s.pad_height_cache
 check(cache.size()==5,"Five immutable Float64 pad heights built from actual realm")
 var cities:Array[Vector2]=[]
 for p in s.CITIES:cities.append(p)
 cities.append(s.PALACE)
 var points:Array[Vector2]=[];var rng:=RandomNumberGenerator.new();rng.seed=1542026
 for center in cities:
  for i in 7000:
   points.append(center+Vector2(rng.randf_range(-21.,21.),rng.randf_range(-21.,21.)))
  for i in 2000:
   points.append(center+Vector2(rng.randf_range(-89.,89.),rng.randf_range(-89.,89.)))
 var cached:Array[float]=[];var original:Array[float]=[];var identical:=true
 for mode in 2:
  cached.clear();original.clear()
  # Actual shared road/grid dictionaries are warmed before alternating.
  sample(s,points,mode)
  for repeat in 4:
   for flag in ([true,false] if repeat%2==0 else [false,true]):
    s.pad_height_cache=cache if flag else PackedFloat64Array()
    var a:Array=sample(s,points,mode)
    if flag:cached.append(a[0])
    else:original.append(a[0])
    if flag:
     s.pad_height_cache=PackedFloat64Array();var b:Array=sample(s,points,mode);identical=identical and a[1]==b[1]
  cached.sort();original.sort();print("PAD154_METRIC mode=",mode," points=",points.size()," cached_us=",cached," original_us=",original)
  check(cached[2]<original[2],"Actual median CPU query time improved at mode "+str(mode))
 s.pad_height_cache=cache
 check(identical,"All remote physical height and analytical terrain samples bit-identical")
 # Current native far town has physical terrain loaded on departure.
 g.process_mode=Node.PROCESS_MODE_INHERIT
 g.realm.set_quality("medium",true);g.realm.day_night.set_cycle_enabled(false);g.realm.day_night.set_hour(13.5)
 var p:=Vector3(46.,0.,3020.);p.y=g.realm.height_at(p.x,p.z)
 g._teleport(p,true);g.camera_yaw=PI;g.smooth_yaw=PI;g.pitch=.08;g.smooth_pitch=.08
 await frames(40)
 check(g.player_body.is_on_floor() and g.player_body.global_position.distance_to(p)<2.,"Actual remote town terrain/collision loaded and actor grounded")
 g.process_mode=Node.PROCESS_MODE_DISABLED
 await capture("00_cached_town")
 s.pad_height_cache=PackedFloat64Array();await capture("01_original_town")
 if real_gl:check(draws["00_cached_town"]==draws["01_original_town"],"Exact frozen remote town draw and triangle counts")
 s.pad_height_cache=cache;g.process_mode=Node.PROCESS_MODE_INHERIT
 var origin:Vector3=g.player_body.global_position
 g.ui.joystick.axis=Vector2(0.,-.73);g.ui.joystick.active_pointer=-1;await frames(70);g.ui.joystick.reset();await frames(8)
 var end:Vector3=g.player_body.global_position;print("PAD154_WALK ",origin.distance_to(end)," end ",end)
 check(origin.distance_to(end)>.5 and g.player_body.is_on_floor(),"Actual continuous remote town ground traversal")
 await capture("02_physical_walk")
 print("PAD154_RESULT ",fails);RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(fails)
