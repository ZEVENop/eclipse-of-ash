extends SceneTree
const Debt=preload("res://story/debt_of_heaven_mission.gd")
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("AWAKE121_PASS " if ok else "AWAKE121_FAIL ")+msg)
 if not ok:failures+=1
func button(g:Node3D,caption:String)->Button:
 for n in g.ui.menu.find_children("*","Button",true,false):
  if n.text==caption:return n
 return null
func run():
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 var sun:Node3D=g.realm.sun;var moon:Node3D=g.realm.moon
 var original_patrols:Dictionary={}
 for a in g.battle.enemies:
  if a.has_meta("story_patrol"):original_patrols[a.get_meta("story_patrol")]=a
 var story_button:=button(g,"NEW GAME  ·  STORY MISSION")
 check(is_instance_valid(story_button),"Original primary Story button retained")
 story_button.pressed.emit()
 check(g.ui.pending_simple_knight and g.ui.preview_class=="swordsman" and g.ui.class_counter.text.begins_with("1 / 1") and g.ui.class_title.text=="The Nameless Knight","Single Knight origin presentation with real preview")
 g.ui.cycle_class(1);g.ui.preview_selected_class("dwarf")
 check(g.ui.preview_class=="swordsman" and not g.ui.class_options["dwarf"].visible and not g.ui.class_left.visible and not g.ui.class_right.visible,"Arrow and alternate origin selection cannot change the new Simple hero")
 g.ui.confirm_class();await frames(6)
 check(g.mode=="play" and g.current_class=="swordsman" and g.hero.visual.scene_file_path.ends_with("/fallen_knight.glb"),"Actual new Story starts exact Fallen Knight")
 check(g.resting and g.rest_fire==g.bonfires[0] and g.hero.position.distance_to(g.rest_fire.position)<3.3 and g.hero.rig.current_state=="rest","Main hero genuinely awakens in original bonfire seat with native animation")
 check(g.campaign.story.awakening_stage==1 and g.campaign.goal().contains("Rise") and g.campaign.quest_lore().contains("betrayal") and not g.navigation_marker.visible,"New mystery begins at interactive awakening, not old movie or premature guide beam")
 var raw:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("user://eclipse_blade.save"))
 check(raw.class=="swordsman" and raw.story.simple_knight and raw.story.awakening_stage==1,"Actual awakening autosave records one hero and state")
 g.action("class_elf")
 check(g.current_class=="swordsman","Normal in-game alternate hero request cannot replace the main Knight")
 var intact:bool=g.realm.sun==sun and g.realm.moon==moon
 for key in original_patrols:
  intact=intact and is_instance_valid(original_patrols[key]) and original_patrols[key].get_meta("story_patrol")==key
 check(intact,"Original celestial nodes and all authored story patrol identities retained")
 g.queue_free();await process_frame
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 g.action("continue");await frames(4)
 check(g.resting and g.campaign.story.awakening_stage==1 and g.current_class=="swordsman","Actual Continue restores seated awakening without skipping story")
 g.action("talk");await frames(4)
 check(not g.resting and g.campaign.story.awakening_stage==2 and g.campaign.goal().contains("Mara") and g.campaign.quest_id()=="keeper","Actual player interaction stands up and first existing story objective activates")
 raw=JSON.parse_string(FileAccess.get_file_as_string("user://eclipse_blade.save"))
 check(raw.story.awakening_stage==2 and raw.story.simple_knight and raw.class=="swordsman","Actual new checkpoint preserves completed awakening")
 g.queue_free();await process_frame
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 g.action("continue");await frames(5)
 check(not g.resting and g.campaign.story.awakening_stage==2 and g.campaign.quest_id()=="keeper","Continue after standing does not replay the prologue")
 g.queue_free();await process_frame
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 var chill_button:=button(g,"CHILL  ·  WALK THE FORGOTTEN REALM")
 check(is_instance_valid(chill_button),"Chill entry remains independently selectable")
 chill_button.pressed.emit();g.ui.preview_selected_class("mage")
 check(g.ui.pending_simple_knight and g.ui.preview_class=="swordsman" and g.ui.class_preview.model_key=="fallen_knight","Separate Chill selects the same unique main hero")
 g.ui.confirm_class();await frames(6)
 check(g.campaign.chill and g.current_class=="swordsman" and g.hero.visual.scene_file_path.ends_with("/fallen_knight.glb") and not g.resting and g.campaign.story.awakening_stage==0 and g.campaign.goal().begins_with("CHILL"),"Chill has same Knight, no forced story or awakening")
 check(g.battle.active_ai.is_empty() and g.battle.health==g.battle.max_health,"Original Chill non-aggressive logic retained")
 print("AWAKE121_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
