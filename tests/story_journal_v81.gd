extends SceneTree
var failures:=0
const D=preload("res://story/debt_of_heaven_mission.gd")
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("JOURNAL81_PASS " if ok else "JOURNAL81_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func capture(label:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+label+".png")
 RenderingServer.render_loop_enabled=false
func run()->void:
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.campaign.story.guided_start=true;g.start_game(false,false)
 await frames(4)
 var c=g.campaign
 var u=g.ui
 c.tavernkeeper=true;c.riel=true
 c.story.debt_phase=D.RECOVER_PATCH
 c.story.witnesses={"keeper":true,"riel":true};c.story.oath="expose"
 u.open_overlay("map");await frames(4)
 check(u.story_journal_panel.is_visible_in_tree() and u.story_journal_objective.text==c.goal() and u.story_journal_lore.text.contains("Three crooked red stitches"),"Actual map exposes matching mission and concise clue")
 check(u.story_journal_witnesses.text.contains("2/5") and u.story_journal_witnesses.text.contains("Expose the crown"),"Actual recorded oath and witnesses displayed")
 var map_rect:Rect2=u.full_map.get_global_rect()
 var panel_rect:Rect2=u.story_journal_panel.get_global_rect()
 check(not map_rect.intersects(panel_rect) and panel_rect.end.x<=root.size.x+1 and panel_rect.end.y<=root.size.y+1,"Journal fits real map margin without reducing map or blocking touch")
 check(u.story_journal_panel.mouse_filter==Control.MOUSE_FILTER_IGNORE and u.full_map.mouse_filter!=Control.MOUSE_FILTER_IGNORE,"Map remains interactive")
 await capture("Guided_patch")
 var existing= u.story_journal_state.duplicate(true)
 await frames(4)
 check(u.story_journal_state==existing,"Unchanged journal state cached")
 c.story.debt_phase=D.VISIT_BRANN
 await frames(3)
 check(u.story_journal_lore.text.contains("Brann") and u.story_journal_objective.text==c.goal(),"Next mission updates in same actual map")
 await capture("Guided_brann")
 c.story.debt_phase=D.COMPLETE
 await frames(3)
 check(u.story_journal_lore.text.contains("road patrols") or u.story_journal_lore.text.contains("seek"),"Existing campaign lore resumes after guided side mission")
 c.chill=true;await frames(3)
 check(not u.story_journal_panel.visible,"Chill and original modes retain original map")
 c.chill=false;c.story.guided_start=false;await frames(3)
 check(not u.story_journal_panel.visible,"Legacy open-world map remains unaltered")
 await capture("Legacy_map")
 print("JOURNAL81_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
