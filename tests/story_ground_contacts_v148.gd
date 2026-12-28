extends SceneTree
var g:Node3D
var failures:=0
var events:Array[Dictionary]=[]
var capture:AudioEffectCapture
var voiced:Dictionary={}
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("SOLE148_PASS " if ok else "SOLE148_FAIL ")+msg)
 if not ok:failures+=1
func heard(cue:String,voice:AudioStreamPlayer):
 var surface:String=voice.get_meta("movement_surface","missing")
 events.append({"cue":cue,"surface":surface,"path":voice.stream.resource_path,"ground":g.grounded,"playing":voice.playing})
 voiced[voice.get_instance_id()]=true
func peak()->float:
 var p:=0.
 var ready:=capture.get_frames_available()
 while ready>0:
  var b:PackedVector2Array=capture.get_buffer(mini(ready,8192))
  for s in b:p=maxf(p,maxf(absf(s.x),absf(s.y)))
  ready=capture.get_frames_available()
 return p
func move(ms:int)->float:
 capture.clear_buffer()
 var p:=0.
 g.ui.joystick.axis=Vector2(0.,-.73);g.ui.joystick.active_pointer=-1
 var end:=Time.get_ticks_msec()+ms
 while Time.get_ticks_msec()<end:
  p=maxf(p,peak());await process_frame
 g.ui.joystick.reset();await frames(15)
 return maxf(p,peak())
func surface_check(start:int,label:String,cue:String)->bool:
 if events.size()<=start:return false
 for i in range(start,events.size()):
  var e:Dictionary=events[i]
  if e.surface!=label or e.cue!=cue or not e.ground or not e.playing:return false
  if label in ["stone","earth"] and not e.path.contains("sole_"+label):return false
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
 var snd:Node3D=g.sound
 check(snd.files.has("footstep") and snd.files.has("footstep2") and snd.files.has("footstep3") and snd.files.has("hoof"),"All exact original legacy and hoof streams remain loaded")
 var files_ok:=true
 var distinct:Dictionary={}
 for surface in ["stone","earth"]:
  for i in range(1,4):
   var key:String="sole_%s%d"%[surface,i]
   if not snd.files.has(key):files_ok=false;continue
   var a:AudioStreamWAV=snd.files[key]
   if a.mix_rate!=22050 or a.stereo or a.format!=AudioStreamWAV.FORMAT_16_BITS or a.data.size()!=10804:files_ok=false
   var hc:=HashingContext.new();hc.start(HashingContext.HASH_SHA256);hc.update(a.data);distinct[hc.finish().hex_encode()]=true
 check(files_ok and distinct.size()==6,"Six distinct bounded mono original sole Foley streams actually imported")
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(16)
 check(g.campaign.story.simple_knight and g.campaign.chill,"Actual single Knight Simple Chill entry")
 var idx:=AudioServer.bus_count
 AudioServer.add_bus();AudioServer.set_bus_name(idx,"GroundContactAudit")
 capture=AudioEffectCapture.new();capture.buffer_length=2.
 AudioServer.add_bus_effect(idx,capture)
 for v in snd.movement_voices:v.bus="GroundContactAudit"
 snd.movement_cue_played.connect(heard)
 g.action("music")
 check(snd.enabled and snd.loops.stream_paused,"BGM mute leaves original movement SFX audible")
 var r:Node3D=g.realm
 var z:=14.
 var p:=Vector3(r.path_x(z),r.road_y(z)+.08,z)
 g._teleport(p);g.camera_yaw=0.;g.smooth_yaw=0.;await frames(18)
 check(g._simple_foot_contact_surface(g.player_body.global_position)=="stone","Actual physical main cobble ribbon classified stone")
 var first:=events.size();var before:Vector3=g.player_body.global_position
 var a:float=await move(1250)
 var stone_dist:float=g.player_body.global_position.distance_to(before)
 print("SOLE148_STONE count ",events.size()-first," peak ",a," metres ",stone_dist)
 check(surface_check(first,"stone","footstep") and a>.01 and stone_dist>.5,"Actual grounded stone walking triggers stone stream in real mixer")
 await capture_scene("01_stone_walk")
 var idle:=events.size();await frames(55)
 check(events.size()==idle,"No stationary movement sound after actual settle")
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
 check(found.is_finite(),"Actual legal dry off-road forest fixture located")
 if not found.is_finite():quit(failures+1);return
 g._teleport(found,true);g.camera_yaw=0.;g.smooth_yaw=0.;await frames(18)
 first=events.size();before=g.player_body.global_position
 var b:float=await move(1250)
 var earth_dist:float=g.player_body.global_position.distance_to(before)
 print("SOLE148_EARTH count ",events.size()-first," peak ",b," metres ",earth_dist)
 check(surface_check(first,"earth","footstep") and b>.01 and earth_dist>.4,"Actual dry forest walking uses different audible earth sole profile")
 await capture_scene("02_earth_walk")
 g._teleport(p);await frames(25);g.action("mount");await frames(12)
 check(g.riding,"Actual mounted state available")
 first=events.size();var c:float=await move(1150)
 print("SOLE148_HOOF count ",events.size()-first," peak ",c)
 check(surface_check(first,"hoof","hoof") and c>.01,"Actual mounted movement retains only original hoof stream")
 g.action("mount");await frames(15)
 # Existing compact paved ribbons are recorded from the actual construction
 # widths, not guessed by labeling all safe-zone ground as stone.
 var town:Vector3=Vector3(46.,0.,3020.);town.y=r.height_at(town.x,town.z)
 check(g.villages.contact_on_paving(town) and g._simple_foot_contact_surface(town)=="stone","Actual remote town cobblestone ribbon uses matching surface classification")
 check(voiced.size()<=3 and snd.movement_voices.size()==3,"Exactly original three reusable audio voices; no per-contact allocations")
 print("SOLE148_RESULT ",failures)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;AudioServer.remove_bus(idx);quit(failures)
