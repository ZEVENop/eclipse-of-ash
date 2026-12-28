extends SceneTree
const C=preload("res://story/campaign.gd")
const D=preload("res://story/debt_of_heaven_mission.gd")
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 print(("CLUE124_PASS " if ok else "CLUE124_FAIL ")+label)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func clue(c,id:String,fragment:String,previous:Array[String]):
 var text:String=c.quest_lore()
 check(c.quest_id()==id and text.contains(fragment) and not previous.has(text) and text.length()<=175,"Distinct original journal clue: "+id)
 previous.append(text)
func run():
 var c=C.new();c.story.simple_knight=true;c.story.guided_start=true;c.story.debt_phase=D.COMPLETE
 c.tavernkeeper=true;c.riel=true;c.scouts=3
 var past:Array[String]=[]
 clue(c,"warriors","Deep Forest",past);c.warriors=2
 clue(c,"watcher","guard its flying bolts",past);c.fiend=true
 clue(c,"seal","iron seal",past);c.sigil=true
 clue(c,"dead","cave holds soldiers",past);c.undead=2
 clue(c,"guards","Bone Knight",past);c.elites=2
 clue(c,"ascent","Mount",past);c.rode_storm=true
 clue(c,"beacon","light the original fire",past);c.beacon=true
 clue(c,"warden","western road",past);c.warden=true
 clue(c,"banshee","caravan blocks its arch",past);c.vespera=true
 clue(c,"plague","Ashen Refuge",past);c.marrow=true
 clue(c,"reaper","Obsidian Spires",past);c.kaelen=true
 clue(c,"archangel","throne gate",past);c.regent=true
 clue(c,"general","Marshal",past);c.demon_ignis=true
 clue(c,"demon_king","last Keeper",past)
 c.story.simple_knight=false
 check(c.quest_lore()=="The demon throne houses the custodians of the stolen names. Defeat each keeper in order.","Legacy journal wording and route unchanged")
 c.story.simple_knight=true;c.chill=true
 check(c.quest_id()=="chill","Chill mode remains free exploration")
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 g.campaign.story.simple_knight=true;g.campaign.story.guided_start=true;g.start_game(false,false);await frames(5)
 var q=g.campaign;q.tavernkeeper=true;q.riel=true;q.story.debt_phase=D.COMPLETE;q.scouts=3;q.warriors=2;q.fiend=true;q.sigil=true;q.undead=2;q.elites=2;q.rode_storm=true;q.beacon=true;q.warden=true
 g.ui.open_overlay("map");await frames(6)
 var lore:Label=g.ui.story_journal_lore
 check(lore.text.contains("caravan blocks its arch") and lore.get_visible_line_count()==lore.get_line_count(),"Actual map shows tested portal route clue without text clipping")
 await capture("portal_journal")
 q.vespera=true;await frames(5)
 check(lore.text.contains("Ashen Refuge") and lore.get_visible_line_count()==lore.get_line_count(),"Actual map updates distinct tested refuge guidance without clipping")
 await capture("refuge_journal")
 # Rendered Label metrics for every new chapter, not only minimum Control size.
 var clipped:=[]
 for sentence in past:
  lore.text=sentence
  await process_frame
  if lore.get_visible_line_count()!=lore.get_line_count():clipped.append(sentence)
 check(clipped.is_empty(),"All 14 new clues fit the native journal text area")
 if not clipped.is_empty():print("CLUE124_CLIPPED ",clipped)
 print("CLUE124_RESULT ",failures);RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
