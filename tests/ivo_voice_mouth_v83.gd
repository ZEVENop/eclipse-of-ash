extends SceneTree
const D=preload("res://story/debt_of_heaven_mission.gd")
const Envelope=preload("res://audio/story_voice_envelopes.gd")
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("MOUTH83_PASS " if ok else "MOUTH83_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func run():
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(4)
 g.campaign.tavernkeeper=true;g.campaign.riel=true;g.campaign.story.debt_phase=D.FIND_IVO
 var foot:Vector3=g.gnome.position
 g._teleport(Vector3(g.realm.path_x(foot.z)+1.0,g.realm.road_y(foot.z),foot.z))
 await frames(8);g.action("talk");await frames(4)
 var face:MeshInstance3D=g.gnome.visual.find_child("StoryNPC_AdultPortrait",true,false)
 var idx:int=face.find_blend_shape_by_name("SpeechJaw")
 check(idx>=0 and face.get_blend_shape_value(idx)==0.0 and g.npc_dialogue.is_open(),"Actual guided NPC has neutral jaw during unvoiced dialogue")
 check(Envelope.sample("09_soldier",-1.)==0. and Envelope.sample("09_soldier",2.5)==0. and Envelope.sample("unknown",.4)==0.,"Audio envelope ends and unknown IDs return silence")
 var max_sample:float=0.
 for i in range(100):max_sample=maxf(max_sample,Envelope.sample("09_soldier",float(i)/50.))
 check(max_sample>.7 and Envelope.sample("09_soldier",0.)==0.,"Original Ivo cue has measured speech and silent start")
 g.npc_dialogue.choices["debt_ivo"].pressed.emit()
 check(g.sound.dialogue_cue=="09_soldier" and g.sound.has_active_dialogue(),"Actual approved Ivo memory speech plays")
 var peak:float=0.
 var count:int=0
 for i in range(145):
  await physics_frame
  var value:float=face.get_blend_shape_value(idx)
  peak=maxf(peak,value)
  if value>.08:count+=1
  if i==40 and not OS.get_environment("NPC_CAPTURE_DIR").is_empty():
   await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/Real_voice_jaw.png")
 print("MOUTH83_METRIC actual peak ",peak," moving frames ",count," terminal ",face.get_blend_shape_value(idx))
 check(peak>.24 and count>12,"Actual playable voice cue drives imported jaw blend shape")
 check(not g.sound.has_active_dialogue() and face.get_blend_shape_value(idx)==0.,"Cue end closes jaw completely")
 g._close_npc_dialogue()
 check(not g.gnome.has_meta("npc_voice_mesh") and face.get_blend_shape_value(idx)==0.,"Close releases the cached mouth and leaves neutral face")
 print("MOUTH83_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
