extends SceneTree
## Exhaustive controlled narrative/UI fixture. Genuine postgame routes verified separately.
const C=preload("res://story/campaign.gd")
const D=preload("res://story/debt_of_heaven_mission.gd")
var failures:=0
var g:Node3D
const PEOPLE:Array[String]=["tavernkeep","riel","gnome","upgrade_forge","outdoor_alchemist","merchant"]
const ENDS:Array[String]=["freedom","covenant","throne"]
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,label:String):
 print(("EPILOGUE127_PASS " if ok else "EPILOGUE127_FAIL ")+label)
 if not ok:failures+=1
func merchant(id:String)->Dictionary:
 return {"type":"king","name":"King Aurelian","settlement":"Royal Palace"} if id=="merchant" else {}
func finish_fixture(c):
 c.story.simple_knight=true;c.story.guided_start=true;c.story.awakening_stage=2;c.story.debt_phase=D.COMPLETE
 c.tavernkeeper=true;c.riel=true;c.scouts=3;c.warriors=2;c.fiend=true;c.sigil=true;c.undead=2;c.elites=2;c.rode_storm=true;c.beacon=true
 c.warden=true;c.vespera=true;c.marrow=true;c.kaelen=true;c.regent=true;c.demon_ignis=true;c.demon_king=true
func touch(b:Button):
 var e:=InputEventScreenTouch.new();e.index=15;e.pressed=true;e.position=root.get_final_transform()*b.get_global_rect().get_center()
 root.push_input(e,false);await frames(2)
 e.pressed=false;root.push_input(e,false);await frames(4)
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func room_at(id:String)->Vector3:
 var room:String="tavern" if id in ["tavernkeep","riel"] else "blacksmith"
 if not g.interior_kind.is_empty() and g.interior_kind!=room:g._leave_interior()
 if g.interior_kind!=room:g._enter_interior(room)
 for pin in g.interiors.interaction_pins(room):
  if str(pin.id)==id:return pin.position
 return Vector3.INF
func at_fixture(id:String)->Vector3:
 if id in ["tavernkeep","riel","upgrade_forge"]:return room_at(id)
 if not g.interior_kind.is_empty():g._leave_interior()
 if id=="gnome":return g.gnome.position
 if id=="outdoor_alchemist":return g.realm.alchemist.position
 return g.hero.position
func run():
 var c=C.new();finish_fixture(c)
 var all_lines:Array[String]=[]
 for e in ENDS:
  c.ending=e
  for id in PEOPLE:
   var before:Dictionary=c.save_story()
   var page:Dictionary=c.story_dialogue(id,merchant(id),"swordsman")
   var reply:Dictionary=c.story_reply(id,merchant(id),"talk")
   var line:String=str(reply.get("line",""))
   check(str(page.get("talk_label","")).length()>5 and page.talk_label!="Ask about the kingdom" and line.length()>40 and line.length()<175 and not all_lines.has(line) and page.options.is_empty() and not reply.get("changed",true) and before==c.save_story(),"Distinct read-only "+e+" "+id)
   all_lines.append(line)
 c.story.simple_knight=false;c.ending="freedom"
 check(c.story_dialogue("riel",{},"swordsman").talk_label=="Ask about the kingdom","Legacy postgame retained")
 c.chill=true;c.story.simple_knight=true
 check(c.story_dialogue("riel",{},"swordsman").is_empty() and c.story_reply("riel",{},"talk").is_empty(),"Chill unaffected")
 c.chill=false;c.ending=""
 check(c.story_dialogue("riel",{},"swordsman").talk_label=="Why does the beacon know me?","Earlier story retains pre-ending mystery")
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 g.action("simple_knight_story");g.action("class_swordsman");g.start_game(false,false);await frames(8)
 if g.resting:g.action("talk");await frames(8)
 finish_fixture(g.campaign);g.battle.sync_encounters();g.battle.skills_unlocked=true
 var all_fit:=true
 for e in ENDS:
  g.campaign.ending=e
  for id in PEOPLE:
   var point:Vector3=at_fixture(id)
   if not point.is_finite():check(false,"Fixture pin "+id);continue
   g._teleport(point);await frames(5)
   g._open_npc_dialogue(id,point,merchant(id));await frames(5)
   if not g.npc_dialogue.is_open():check(false,"Fixture conversation "+id);continue
   var btn:Button=g.npc_dialogue.choices.get("talk")
   var before:Dictionary=g.campaign.save_story()
   var gold:int=g.battle.coins;var hp:float=g.battle.health;var checkpoint:Vector3=g.saved_checkpoint
   var opening_fit:bool=g.npc_dialogue.text.get_visible_line_count()==g.npc_dialogue.text.get_line_count()
   if not is_instance_valid(btn) or not btn.is_visible_in_tree():check(false,"Actual question option "+id);g._close_npc_dialogue();continue
   await touch(btn)
   var expected:String=g.campaign.story_reply(id,merchant(id),"talk").line
   var text_fit:bool=g.npc_dialogue.text.get_visible_line_count()==g.npc_dialogue.text.get_line_count()
   var leave:Button=g.npc_dialogue.choices.get("leave")
   var leave_fit:bool=is_instance_valid(leave) and g.npc_dialogue.plate.get_global_rect().encloses(leave.get_global_rect())
   all_fit=all_fit and opening_fit and text_fit and leave_fit
   check(g.npc_dialogue.is_open() and g.npc_dialogue.text.text==expected and before==g.campaign.save_story() and gold==g.battle.coins and hp==g.battle.health and checkpoint==g.saved_checkpoint,"Actual raw choice "+e+" "+id+" read-only")
   if not opening_fit or not text_fit or not leave_fit:print("EPILOGUE127_FIT ",e," ",id," ",opening_fit," ",text_fit," ",leave_fit)
   if id in ["riel","gnome","upgrade_forge"]:await capture(e+"_"+id)
   if is_instance_valid(leave):await touch(leave)
   if g.npc_dialogue.is_open():g._close_npc_dialogue()
 check(all_fit,"Actual all 18 opening/answer/Leave fit inside original dialogue panel")
 print("EPILOGUE127_RESULT ",failures);RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
