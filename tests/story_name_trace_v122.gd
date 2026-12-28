extends SceneTree
const C=preload("res://story/campaign.gd")
const D=preload("res://story/debt_of_heaven_mission.gd")
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 print(("TRACE122_PASS " if ok else "TRACE122_FAIL ")+label)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
func verify_trace(c,id:String,merchant:Dictionary,q:String,a:String):
 var before:Dictionary=c.save_story()
 var page:Dictionary=c.story_dialogue(id,merchant,"swordsman")
 var result:Dictionary=c.story_reply(id,merchant,"talk")
 check(page.get("talk_label","")==q and str(result.get("line","")).contains(a) and not result.get("changed",true) and c.save_story()==before,"Phase-specific optional dialogue: "+q)
func run():
 var c=C.new()
 c.story.simple_knight=true;c.story.guided_start=true
 check(c.story_dialogue("tavernkeep",{},"swordsman").talk_label=="Ask about the kingdom","Opening has no spoiler before Mara's testimony")
 c.tavernkeeper=true
 verify_trace(c,"tavernkeep",{},"Did you know me before the eclipse?","rain")
 c.riel=true
 verify_trace(c,"riel",{},"What did my card say?","thumbprints")
 c.story.debt_phase=D.COMPLETE
 verify_trace(c,"tavernkeep",{},"Did I leave anyone waiting?","two bowls")
 verify_trace(c,"upgrade_forge",{},"Whose iron is in my arm?","empty gauntlet")
 c.fiend=true
 verify_trace(c,"gnome",{},"Did I cross the bridge with you?","turning back")
 c.sigil=true
 verify_trace(c,"riel",{},"Was I meant to die that night?","living hand")
 verify_trace(c,"upgrade_forge",{},"Who ordered the iron fitted?","Number Seven")
 c.beacon=true
 verify_trace(c,"riel",{},"Why does the beacon know me?","promise")
 verify_trace(c,"merchant",{"type":"king"},"Why did you choose my regiment?","loyalty")
 c.chill=true
 check(c.story_dialogue("riel",{},"swordsman").is_empty() and c.story_reply("riel",{},"talk").is_empty(),"Chill remains free from story")
 c.chill=false;c.story.simple_knight=false
 check(c.story_dialogue("riel",{},"swordsman").talk_label=="Ask about the kingdom" and not str(c.story_reply("riel",{},"talk").line).contains("promise"),"Legacy retains original generic talk")
 c.story.simple_knight=true;c.ending="freedom"
 check(c.story_dialogue("riel",{},"swordsman").talk_label=="What became of your brother's card?" and not str(c.story_reply("riel",{},"talk").line).contains("thumbprints"),"Resolved ending has its own question and cannot replay premature mystery")
 # Actual game surface fixture for UI and read-only input, not a gameplay route.
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 g.campaign.story.simple_knight=true;g.campaign.story.guided_start=true;g.start_game(false,false);await frames(5)
 if g.resting:g.action("talk");await frames(4)
 g.campaign.tavernkeeper=true;g.campaign.riel=true;g.campaign.story.debt_phase=D.COMPLETE
 g._enter_interior("tavern")
 for pin in g.interiors.interaction_pins("tavern"):
  if pin.id=="riel":g._teleport(pin.position);g.action("talk");break
 await frames(4)
 check(g.npc_dialogue.is_open() and g.npc_dialogue.choices.has("talk") and g.npc_dialogue.choices["talk"].text=="What did my card say?","Real dialogue uses same existing button slot with personal question")
 var safe_rect:Rect2=g.npc_dialogue.plate.get_global_rect()
 var leave_rect:Rect2=g.npc_dialogue.choices["leave"].get_global_rect()
 check(safe_rect.encloses(leave_rect) and leave_rect.end.y<=root.size.y-9,"All five actual story choices fit in dialogue plate and viewport")
 await capture("riel_question")
 var old:Dictionary=g.campaign.save_story();var hp:float=g.battle.health;var gold:int=g.battle.coins;var pos:Vector3=g.saved_checkpoint
 if g.npc_dialogue.choices.has("talk"):g.npc_dialogue.choices["talk"].pressed.emit()
 await frames(2)
 check(g.npc_dialogue.text.text.contains("thumbprints") and old==g.campaign.save_story() and hp==g.battle.health and gold==g.battle.coins and pos==g.saved_checkpoint,"Actual click reveals clue without reward, checkpoint or quest mutation")
 check(g.npc_dialogue.choices.has("leave") and g.npc_dialogue.choices.has("story_oath_protect"),"Existing quest, oath and leave options remain available")
 await capture("riel_answer")
 print("TRACE122_RESULT ",failures);g.queue_free();await process_frame;quit(failures)
