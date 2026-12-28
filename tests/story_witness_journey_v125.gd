extends SceneTree
## Controlled ending/route fixtures; actual playthrough proofs are separate.
const D=preload("res://story/debt_of_heaven_mission.gd")
const C=preload("res://story/campaign.gd")
var failures:=0
var g:Node3D
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("WITNESS125_PASS " if ok else "WITNESS125_FAIL ")+msg)
 if not ok:failures+=1
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func finish_fixture(c):
 c.tavernkeeper=true;c.riel=true;c.scouts=3;c.warriors=2;c.fiend=true;c.sigil=true;c.undead=2;c.elites=2;c.rode_storm=true;c.beacon=true
 c.warden=true;c.vespera=true;c.marrow=true;c.kaelen=true;c.regent=true;c.demon_ignis=true;c.demon_king=true
 c.story.debt_phase=D.COMPLETE
func tap(b:Button):
 var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.pressed=true;e.position=root.get_final_transform()*b.get_global_rect().get_center()
 root.push_input(e,false);await frames(2)
 e.pressed=false;root.push_input(e,false);await frames(6)
func run():
 var c=C.new();finish_fixture(c)
 check(not c.story.witness_offer(c) and not c.ending_text().get("seek_witnesses",false),"Legacy final has no new optional guide")
 c.story.simple_knight=true;c.story.guided_start=true
 check(c.story.witness_offer(c) and c.story.witness_target(c).is_empty() and c.goal().contains("Beacon"),"Guide offered only at final; default remains original Beacon")
 c.story.witness_journey=true
 check(c.story.witness_target(c)=="tavernkeep" and c.goal().contains("Mara"),"Optional first guide Mara")
 var old=c.story.save_state();var c2=C.new();finish_fixture(c2);c2.load_story(old)
 check(c2.story.witness_journey and c2.story.witness_target(c2)=="tavernkeep","Opt-in persisted and restored")
 c2.story.witnesses["keeper"]=true
 check(c2.story.witness_target(c2)=="riel" and c2.quest_lore().contains("oath"),"Next route Riel oath and testimony")
 c2.story.witnesses["riel"]=true
 check(c2.story.witness_target(c2)=="upgrade_forge" and c2.goal().contains("Brann"),"Next route Brann Forge")
 c2.story.witnesses["forge"]=true
 check(c2.story.witness_target(c2).is_empty() and c2.story.can_covenant(c2) and c2.goal().contains("Beacon"),"Three witnesses restore Beacon objective")
 check(c2.choose("covenant") and not c2.story.witness_journey,"Ending completes and clears optional guide")
 c2.chill=true
 check(not c2.story.witness_offer(c2) and c2.story.witness_target(c2).is_empty(),"Chill never enters optional final guide")
 var old_save=old.duplicate();old_save.erase("witness_journey")
 c2.load_story(old_save)
 check(not c2.story.witness_journey,"Older saves default to no guide")
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 g.campaign.story.simple_knight=true;g.campaign.story.guided_start=true;g.start_game(false,false);await frames(5)
 var q=g.campaign;finish_fixture(q);g.battle.sync_encounters()
 # Controlled state fixture, actual UI and route calculations below.
 g._teleport(g.beacon.position+Vector3(0,0,2.0));await frames(8)
 g.action("talk");await frames(6)
 check(g.mode=="ending" and g.ui.ending_witness_button.is_visible_in_tree() and not g.ui.ending_covenant_button.is_visible_in_tree(),"Actual final offers optional witness journey alongside two original endings")
 check(g.ui.ending_body.text.contains("Mara and Riel") and g.ui.ending_body.get_visible_line_count()==g.ui.ending_body.get_line_count(),"Actual final explanatory text fits")
 await capture("01_final_witness_offer")
 await tap(g.ui.ending_witness_button);await frames(20)
 check(g.mode=="play" and q.story.witness_journey and g.ui.nav_goal.distance_to(g.interiors.exit_spawn("tavern"))<.3,"Actual visible button enables route to Tavern")
 var saved:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("user://eclipse_blade.save"))
 check(saved.story.witness_journey,"Actual optional state saved")
 g.ui.open_overlay("map");await frames(8)
 check(g.ui.story_journal_witnesses.text.contains("0/3") and g.ui.story_journal_objective.text.contains("Mara") and g.ui.story_journal_lore.get_visible_line_count()==g.ui.story_journal_lore.get_line_count(),"Actual journal new route and clue fit")
 await capture("02_witness_route")
 g.ui.close_overlay()
 # Controlled testimony transitions through original story APIs; original map/room pins.
 q.story_reply("tavernkeep",{},"story_witness");await frames(20)
 check(q.story.witness_target(q)=="riel" and g.ui.nav_goal.distance_to(g.interiors.exit_spawn("tavern"))<.3,"Mara's original testimony progresses Riel route")
 q.story_reply("riel",{},"story_oath_protect");q.story_reply("riel",{},"story_witness");await frames(20)
 check(q.story.witness_target(q)=="upgrade_forge" and g.ui.nav_goal.distance_to(g.interiors.exit_spawn("blacksmith"))<.3,"Riel original testimony progresses actual Forge route")
 g.ui.open_overlay("map");await frames(8)
 check(g.ui.story_journal_witnesses.text.contains("2/3") and g.ui.story_journal_lore.get_visible_line_count()==g.ui.story_journal_lore.get_line_count(),"Forge story clue fit and correct three-witness threshold")
 await capture("03_forge_route")
 g.ui.close_overlay()
 q.story_reply("upgrade_forge",{},"story_witness");await frames(20)
 check(q.story.can_covenant(q) and g.ui.nav_goal.distance_to(g.beacon.position)<.3,"Three original testimony choices restore actual Beacon route")
 g.action("talk");await frames(6)
 check(g.ui.ending_covenant_button.is_visible_in_tree() and not g.ui.ending_witness_button.is_visible_in_tree(),"Actual eligible ending replaces optional guide button")
 await capture("04_covenant_ready")
 await tap(g.ui.ending_explore_button);await frames(20)
 check(g.mode=="play" and not q.story.witness_journey and q.story.witness_count()==3,"Keep Exploring cancels guide without deleting testimonies")
 print("WITNESS125_RESULT ",failures)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
