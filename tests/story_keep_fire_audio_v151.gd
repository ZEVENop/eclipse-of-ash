extends SceneTree
var g:Node3D
var failures:=0
var capture:AudioEffectCapture
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("FIRE151_PASS " if ok else "FIRE151_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func peak()->float:
 var p:=0.;var ready:=capture.get_frames_available()
 while ready>0:
  var b:PackedVector2Array=capture.get_buffer(mini(ready,8192))
  for s in b:p=maxf(p,maxf(absf(s.x),absf(s.y)))
  ready=capture.get_frames_available()
 return p
func listen(n:int)->float:
 capture.clear_buffer()
 var p:=0.
 for i in n:
  await physics_frame;p=maxf(p,peak())
 return maxf(p,peak())
func positions_match(node:Node3D)->bool:
 for i in range(node.voices.size()):
  var k:int=node.assigned[i]
  if k>=0:
   if node.voices[i].global_position.distance_to(node.source_positions[k])>.0001 or not node.voices[i].playing:return false
 return true
func capture_scene(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(10)
 check(not is_instance_valid(g.keep_fire_audio),"Original menu allocates no castle ambient audio")
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(15)
 check(g.campaign.story.simple_knight and g.campaign.chill and not is_instance_valid(g.keep_fire_audio),"Actual Simple Chill outside castle remains silent and allocation-free")
 var c:Node3D=g.castle
 var p:Vector3=c._world(Vector3(0,c.LOWER_Y,0))
 g._teleport(p,true);g.camera_yaw=0.;g.smooth_yaw=0.;await frames(35)
 var node:Node3D=g.keep_fire_audio
 if not is_instance_valid(node):
  check(false,"Real physical keep activates bounded audio");quit(failures);return
 check(g.grounded and c.contains_point(g.player_body.position) and node.active,"Actual physical castle floor activates ambient audio")
 var original_positions:=true
 for i in range(c.flame_nodes.size()):
  if node.source_positions[i].distance_to(c.flame_nodes[i].global_position)>.00001:original_positions=false
 check(node.source_positions.size()==27 and original_positions and node.voices.size()==2,"Exactly 27 real original torch source transforms, two pooled 3D voices")
 var stream:AudioStreamWAV=node.stream
 check(stream.mix_rate==22050 and stream.data.size()==202860 and stream.loop_mode==AudioStreamWAV.LOOP_FORWARD and stream.loop_end==101430,"Actual original seam-crossfaded 4.6s mono loop loaded")
 var idx:=AudioServer.bus_count
 AudioServer.add_bus();AudioServer.set_bus_name(idx,"KeepFireAudit")
 capture=AudioEffectCapture.new();capture.buffer_length=2.
 AudioServer.add_bus_effect(idx,capture)
 var ids:Array[int]=[]
 for v in node.voices:v.bus="KeepFireAudit";ids.append(v.get_instance_id())
 g.action("music")
 await frames(22)
 var mixed:=await listen(75)
 var prior:Array=node.assigned.duplicate()
 print("FIRE151_TPP peak ",mixed," sources ",prior," position ",g.player_body.position)
 check(mixed>.001 and mixed<.3 and positions_match(node) and node.assigned[0]>=0 and g.sound.loops.stream_paused,"Actual spatial torch audio audible independently of muted background music")
 await capture_scene("01_keep_fire_tpp")
 g.action("view");await frames(12)
 var fpp:=await listen(60)
 print("FIRE151_FPP peak ",fpp)
 check(g.first_person and fpp>.001 and fpp<.3 and positions_match(node),"Actual first-person listener hears natural local fire")
 await capture_scene("02_keep_fire_fpp")
 g.action("view")
 var start:Vector3=g.player_body.position
 g.ui.joystick.axis=Vector2(0.,-.86);g.ui.joystick.active_pointer=-1
 await frames(270)
 g.ui.joystick.reset();await frames(50)
 var metres:float=g.player_body.position.distance_to(start)
 var after:Array=node.assigned.duplicate()
 var mix2:=await listen(60)
 print("FIRE151_WALK metres ",metres," peak ",mix2," prior ",prior," after ",after)
 check(metres>4. and g.grounded and c.contains_point(g.player_body.position) and after!=prior and positions_match(node) and mix2>.001,"Actual continuous walking selects nearer real torch without teleport, sound remains audible")
 check(node.voices.size()==2 and node.voices[0].get_instance_id()==ids[0] and node.voices[1].get_instance_id()==ids[1],"No new voices allocated during actual proximity changes")
 g.sound.toggle();await frames(5)
 var stopped:bool=not node.active and not node.voices[0].playing and not node.voices[1].playing
 # The 3D engine mixes a short output buffer; require voice stop within
 # five physical ticks and actual silence after the buffer drains.
 await frames(20)
 var muted:=await listen(30)
 print("FIRE151_MUTE stopped ",stopped," mixed ",muted," active ",node.active," gain ",node.gains)
 check(stopped and muted<.0001 and g.sound.loops.stream_paused,"Master mute stops both actual voices immediately and mixer is silent after output drain")
 g.sound.toggle();await frames(50)
 check(node.active and g.sound.loops.stream_paused and positions_match(node),"Unmute reuses original pooled voices and preserves independent BGM")
 var z:=14.;g._teleport(Vector3(g.realm.path_x(z),g.realm.road_y(z),z));await frames(25)
 check(not node.active and not node.voices[0].playing and not node.voices[1].playing,"Leaving physical castle stops original spatial fire")
 print("FIRE151_RESULT ",failures)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;AudioServer.remove_bus(idx);quit(failures)
