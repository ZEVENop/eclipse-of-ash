extends SceneTree
const D=preload("res://story/debt_of_heaven_mission.gd")
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("SIMPLE_PASS " if ok else "SIMPLE_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int)->void:
 for i in n:await physics_frame
func click(g:Node3D,id:String)->bool:
 if not g.npc_dialogue.choices.has(id):return false
 g.npc_dialogue.choices[id].pressed.emit()
 return true
func approach(g:Node3D,room:String,id:String)->bool:
 if g.interior_kind!=room:
  if not g.interior_kind.is_empty():g._leave_interior()
  g._enter_interior(room)
 for p in g.interiors.interaction_pins(room):
  if p.id==id:
   g._teleport(p.position);g.action("talk")
   return g.npc_dialogue.is_open()
 return false
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 await frames(4)
 var start:Button
 for n in g.ui.menu.find_children("*","Button",true,false):
  if n.text=="NEW GAME  ·  STORY MISSION":start=n
 check(is_instance_valid(start),"Actual primary menu offers clear Story Mission")
 if not is_instance_valid(start):quit(1);return
 start.pressed.emit()
 check(g.ui.modal=="class" and g.ui.pending_guided_story and not g.ui.pending_intro,"Main button opens class selector, not old film")
 g.ui.preview_selected_class("elf")
 check(g.ui.preview_class=="swordsman" and g.ui.pending_simple_knight and not g.ui.class_options["elf"].visible and not g.ui.class_left.visible,"Simple Story presents only the original Fallen Knight")
 g.ui.confirm_class()
 await frames(4)
 g.set_physics_process(false)
 check(g.mode=="play" and g.current_class=="swordsman" and g.campaign.story.guided_start,"Actual selected class starts playable guided story")
 check(g.resting and g.campaign.story.awakening_stage==1 and g.campaign.goal().contains("Rise"),"Fresh actual hero awakens at original fire")
 g.action("talk");check(not g.resting and g.campaign.story.awakening_stage==2 and g.campaign.quest_id()=="keeper" and not g._debt_active(),"Actual stand-up leads to Mara")
 check(approach(g,"tavern","tavernkeep") and click(g,"quest"),"Mara's actual story acceptance works")
 check(not g.npc_dialogue.choices.has("debt_begin") and g.campaign.quest_id()=="riel","Tutorial has coherent order and does not skip skill training")
 var saved=JSON.parse_string(FileAccess.get_file_as_string("user://eclipse_blade.save"))
 check(saved.story.guided_start and saved.story.debt_phase==D.INACTIVE,"Guided route saved before training, no new checkpoint schema loss")
 click(g,"leave")
 check(approach(g,"tavern","riel") and click(g,"quest"),"Riel's live conversation and class lesson")
 check(g.campaign.story.debt_phase==D.FIND_IVO and g.battle.skills_unlocked,"Training automatically begins cinematic-linked playable mission")
 check(g._debt_navigation().position==g.gnome.position and g.campaign.goal().contains("Ivo"),"HUD and GPS lead to real Ivo")
 saved=JSON.parse_string(FileAccess.get_file_as_string("user://eclipse_blade.save"))
 check(saved.story.guided_start and saved.story.debt_phase==D.FIND_IVO,"Actual checkpoint contains persisted mission state")
 click(g,"leave");g._leave_interior()
 g._load_checkpoint();g.set_physics_process(false)
 check(g.current_class=="swordsman" and g.campaign.goal().contains("Ivo") and g.campaign.story.guided_start,"Actual resume restores guided objective and class")
 check(not g.campaign.survival and not g.campaign.chill,"Guide does not activate alternate modes")
 print("SIMPLE_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
