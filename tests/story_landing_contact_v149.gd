extends SceneTree
var g:Node3D
var failures:=0
var events:Array[Dictionary]=[]
var steps:Array[int]=[]
var capture:AudioEffectCapture
var voices:Dictionary={}
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("LAND149_PASS " if ok else "LAND149_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func heard(surface:String,drop:float,voice:AudioStreamPlayer):
 events.append({"surface":surface,"drop":drop,"ground":g.grounded,"path":voice.stream.resource_path,"playing":voice.playing,"tick":Engine.get_physics_frames()})
 voices[voice.get_instance_id()]=true
func stepped(_cue:String,_voice:AudioStreamPlayer):steps.append(Engine.get_physics_frames())
func peak()->float:
 var p:=0.
 var ready:=capture.get_frames_available()
 while ready>0:
  var b:PackedVector2Array=capture.get_buffer(mini(ready,8192))
  for s in b:p=maxf(p,maxf(absf(s.x),absf(s.y)))
  ready=capture.get_frames_available()
 return p
func actual_jump()->Dictionary:
 var first:=events.size()
 var before:float=g.player_body.position.y
 var high:float=before
 var air:=0
 var mixer_peak:=0.
 capture.clear_buffer()
 g.action("jump")
 for i in 100:
  await physics_frame
  high=maxf(high,g.player_body.position.y)
  if not g.grounded:air+=1
  mixer_peak=maxf(mixer_peak,peak())
  if i>5 and g.grounded and air>0:break
 for j in 28:
  await physics_frame
  mixer_peak=maxf(mixer_peak,peak())
 return {"events":events.size()-first,"apex":high-before,"air":air,"peak":mixer_peak,"landed":g.grounded}
func verify_landing(data:Dictionary,surface:String)->bool:
 if data.events!=1:return false
 var e:Dictionary=events.back()
 return data.apex>.5 and data.air>10 and data.landed and data.peak>.01 and e.ground and e.playing and e.drop>.45 and e.path.ends_with("landing_"+surface+".wav") and e.surface==surface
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
 var snd:Node3D=g.sound
 var clip_ok:=true
 var hashes:Dictionary={}
 for k in ["landing_stone","landing_earth"]:
  if not snd.files.has(k):clip_ok=false;continue
  var a:AudioStreamWAV=snd.files[k]
  if a.mix_rate!=22050 or a.stereo or a.format!=AudioStreamWAV.FORMAT_16_BITS or a.data.size()!=14994:clip_ok=false
  var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(a.data);hashes[h.finish().hex_encode()]=true
 check(clip_ok and hashes.size()==2,"Actual two distinct bounded original landing samples imported")
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(16)
 check(g.campaign.story.simple_knight and g.campaign.chill,"Actual single Knight Simple Chill entry")
 var idx:=AudioServer.bus_count
 AudioServer.add_bus();AudioServer.set_bus_name(idx,"LandingContactAudit")
 capture=AudioEffectCapture.new();capture.buffer_length=2.
 AudioServer.add_bus_effect(idx,capture)
 for v in snd.movement_voices:v.bus="LandingContactAudit"
 snd.landing_cue_played.connect(heard);snd.movement_cue_played.connect(stepped)
 g.action("music")
 check(snd.enabled and snd.loops.stream_paused,"BGM mute independent from landing audio")
 var r:Node3D=g.realm
 var z:=14.
 var p:=Vector3(r.path_x(z),r.road_y(z)+.08,z)
 g._teleport(p);g.camera_yaw=0.;g.smooth_yaw=0.;await frames(18)
 check(g.grounded and g._simple_foot_contact_surface(g.player_body.global_position)=="stone","Actual dry main stone floor fixture")
 var s:=await actual_jump()
 print("LAND149_STONE ",s," contact ",events.back() if not events.is_empty() else {})
 check(verify_landing(s,"stone"),"Actual jumping Knight lands once on stone, audible real mix and physical flight")
 check(steps.is_empty(),"Stationary physical jump does not duplicate landing with a walking footstep")
 await capture_scene("01_stone_landing")
 var idle:=events.size();await frames(40)
 check(events.size()==idle,"Standing after impact emits no additional landing")
 var found:=Vector3.INF
 for zz in range(-102,-90,2):
  for side in [1.,-1.]:
   for off in [12.,15.,18.,21.]:
    var x:float=r.path_x(float(zz))+side*off
    var sample:=Vector3(x,r.height_at(x,float(zz)),float(zz))
    if r.legal_position(sample) and not is_finite(r.water_surface_at(sample.x,sample.z)) and absf(sample.x-r.path_x(sample.z))>10. and g._simple_foot_contact_surface(sample)=="earth":
     found=sample;break
   if found.is_finite():break
  if found.is_finite():break
 check(found.is_finite(),"Actual legal forest earth fixture exists")
 if not found.is_finite():quit(failures+1);return
 g._teleport(found,true);await frames(18)
 s=await actual_jump()
 print("LAND149_EARTH ",s," contact ",events.back() if not events.is_empty() else {})
 check(verify_landing(s,"earth"),"Actual dry forest jump has separate audible soft sole landing")
 await capture_scene("02_earth_landing")
 idle=events.size();g.action("jump");await frames(12);g._teleport(p);await frames(40)
 check(events.size()==idle,"Teleport during physical flight produces no false impact")
 snd.toggle();s=await actual_jump()
 check(s.events==0 and s.peak<.001 and s.apex>.5,"Master mute preserves real flight without audio")
 snd.toggle()
 g.action("view");check(g.first_person,"Actual first-person camera active")
 var from:Vector3=g.player_body.position
 g.ui.joystick.axis=Vector2(0.,-.55);g.ui.joystick.active_pointer=-1
 await frames(5)
 s=await actual_jump()
 g.ui.joystick.reset();await frames(18)
 var stride:float=Vector2(g.player_body.position.x-from.x,g.player_body.position.z-from.z).length()
 print("LAND149_FPP ",s," horizontal ",stride," contact ",events.back())
 check(verify_landing(s,"stone") and stride>.7,"First-person moving jump produces actual audible stone landing and horizontal travel")
 var impact:int=events.back().tick
 check(steps.all(func(t):return t<impact or t>impact+12),"No duplicate walking contact within the first 12 ticks after moving impact")
 await capture_scene("03_fpp_landing")
 g.action("view");g._teleport(p);await frames(18)
 g.action("mount");await frames(12)
 check(g.riding,"Actual horse mount")
 s=await actual_jump()
 print("LAND149_HORSE ",s)
 check(s.events==0 and s.apex>.5 and s.landed,"Real mounted jump never triggers Knight sole landing")
 g.action("mount");await frames(15)
 check(snd.movement_voices.size()==3 and voices.size()<=3,"Reuses exactly original three movement voices")
 print("LAND149_RESULT ",failures)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;AudioServer.remove_bus(idx);quit(failures)
