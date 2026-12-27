extends SceneTree
const D=preload("res://story/debt_of_heaven_mission.gd")
var g:Node3D
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String):
 print(("MOUTH84_PASS " if ok else "MOUTH84_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func approach(room:String,id:String):
 if not g.interior_kind.is_empty():g._leave_interior()
 g._enter_interior(room)
 for p in g.interiors.interaction_pins(room):
  if p.id==id:
   g._teleport(p.position);await frames(6);g.action("talk");await frames(3);return
func measure(label:String,cue:String,n:int):
 var actor:Node3D=g.npc_focused_actor
 check(g.npc_dialogue.is_open() and is_instance_valid(actor) and g.sound.dialogue_cue==cue,"Actual "+label+" original dialogue started")
 if not is_instance_valid(actor):return
 var face:MeshInstance3D=actor.find_child("StoryNPC_AdultPortrait",true,false)
 var idx:int=face.find_blend_shape_by_name("SpeechJaw")
 check(idx>=0,label+" imported mouth shape")
 if idx<0:return
 var peak:float=0.
 var count:int=0
 for i in range(n):
  await physics_frame
  var weight:float=face.get_blend_shape_value(idx)
  peak=maxf(peak,weight)
  if weight>.08:count+=1
 print("MOUTH84_METRIC ",label," peak ",peak," moving ",count)
 check(peak>.25 and count>12,label+" actual voice drives mouth")
 g._close_npc_dialogue()
 check(face.get_blend_shape_value(idx)==0. and not actor.has_meta("npc_voice_mesh") and not g.sound.has_active_dialogue(),label+" closes completely on exit")
func run():
 root.size=Vector2i(960,540)
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(4)
 g.campaign.tavernkeeper=true;g.campaign.riel=true
 g.campaign.story.debt_phase=D.RETURN_MARA
 await approach("tavern","tavernkeep")
 g.npc_dialogue.choices["debt_return"].pressed.emit()
 await measure("Mara","10_mara",160)
 await approach("blacksmith","upgrade_forge")
 await measure("Brann","17_brann",160)
 if not g.interior_kind.is_empty():g._leave_interior()
 g.campaign.story.debt_phase=D.COMPLETE
 g.campaign.beacon=true
 var k:Vector3=g.palace.king_point()
 g._teleport(k);await frames(8)
 g.action("talk");await frames(4)
 if not g.npc_dialogue.choices.has("story_witness"):
  check(false,"Actual king testimony option");quit(failures);return
 g.npc_dialogue.choices["story_witness"].pressed.emit()
 await measure("Aurelian","04_king",160)
 print("MOUTH84_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
