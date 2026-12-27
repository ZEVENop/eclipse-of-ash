extends SceneTree
const D=preload("res://story/debt_of_heaven_mission.gd")
const C=preload("res://story/campaign.gd")
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("DEBT_PASS " if ok else "DEBT_FAIL ")+msg)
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
   g._teleport(p.position)
   g.action("talk")
   return g.npc_dialogue.is_open()
 return false
func run()->void:
 root.size=Vector2i(960,540)
 var legacy=C.new()
 legacy.tavernkeeper=true;legacy.riel=true;legacy.scouts=2
 legacy.load_story({"version":1,"witnesses":{"keeper":true},"oath":"protect"})
 check(legacy.story.debt_phase==D.INACTIVE and legacy.quest_id()=="scouts" and legacy.story.witness_count()==1,"Legacy save retains campaign and testimony; new quest available, not forced")
 for invalid in [-1,6,2.5,"3",{},null]:
  legacy.load_story({"debt_phase":invalid})
  check(legacy.story.debt_phase==D.INACTIVE,"Malformed quest phase safely rejected: "+str(invalid))
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 await frames(4)
 g.start_game(false,false)
 await frames(4)
 g.set_physics_process(false)
 var checkpoint:Vector3=g.saved_checkpoint
 check(g.campaign.story.debt_phase==D.INACTIVE and not g.debt_patch.visible,"New world starts normally, no unearned relic")
 check(approach(g,"tavern","tavernkeep") and click(g,"quest"),"Actual Mara opens opening campaign")
 check(click(g,"debt_begin") and g.campaign.story.debt_phase==D.FIND_IVO,"Mara's dialogue starts tracked story mission")
 check(g.campaign.goal().contains("Ivo") and g._debt_navigation().position==g.gnome.position,"HUD and map target actual Ivo position")
 check(not g.npc_dialogue.choices.has("debt_begin"),"Accept action cannot be repeated")
 click(g,"leave");g._leave_interior()
 # Open this mission from the bridge road, not by teleporting directly onto Ivo.
 var ivo:Vector3=g.gnome.position
 var road:Vector3=Vector3(g.realm.path_x(ivo.z)+1.0,g.realm.road_y(ivo.z),ivo.z)
 g._teleport(road)
 check(absf(ivo.y-g._floor_y(ivo))<.12 and absf(ivo.y-g.hero.position.y)<.25 and g.hero.position.distance_to(ivo)<3.5,"Ivo stands on the traversable approach, reachable from the road")
 g.action("talk")
 check(g.npc_focused_actor==g.gnome and root.get_camera_3d()==g.npc_camera,"Ivo has a real unobstructed conversation camera from the road")
 check(g.npc_dialogue.is_open() and click(g,"debt_ivo") and g.campaign.story.debt_phase==D.RECOVER_PATCH,"Actual returned soldier dialogue unlocks physical keepsake")
 click(g,"leave")
 var target:Vector3=g.debt_patch.position
 g._teleport(target+Vector3(0,0,4.5))
 g.action("talk")
 check(g.campaign.story.debt_phase==D.RECOVER_PATCH,"Distant interaction cannot collect the relic")
 # This spot is now legitimately within Ivo's talk range. Dismiss that
 # dialogue before walking to the patch, just as the player would.
 if g.npc_dialogue.is_open():click(g,"leave")
 g._update_debt_patch()
 check(g.debt_patch.visible and g._debt_navigation().position==g.debt_patch.position,"Physical cloth visible in world with matching navigation")
 var floor:float=g._floor_y(g.debt_patch.position)
 check(absf(g.debt_patch.position.y-floor-.024)<.12,"Patch placed on actual traversable road surface")
 g._teleport(g.debt_patch.position)
 g.action("talk")
 check(g.campaign.story.debt_phase==D.RETURN_MARA and not g.debt_patch.visible,"TALK at real relic retrieves it only once")
 g.action("talk")
 check(g.campaign.story.debt_phase==D.RETURN_MARA,"Duplicate pickup cannot advance or reward")
 check(g._debt_navigation().position==g.interiors.exit_spawn("tavern"),"GPS directs return to Mara")
 check(approach(g,"tavern","tavernkeep") and g._debt_navigation().has("local"),"Local interior pin targets Mara")
 check(click(g,"debt_return") and g.campaign.story.debt_phase==D.VISIT_BRANN,"Mara recognizes the stitching; directs player to living smith")
 click(g,"leave");g._leave_interior()
 check(g._debt_navigation().position==g.interiors.exit_spawn("blacksmith"),"GPS routes to actual forge door")
 var armor:int=g.battle.armor_level
 check(approach(g,"blacksmith","upgrade_forge") and click(g,"debt_brann"),"Brann's actual dialogue completes repair")
 check(g.campaign.story.debt_phase==D.COMPLETE and g.battle.armor_level==armor+1,"Permanent iron reinforcement yields real armor stat")
 check(not g.npc_dialogue.choices.has("debt_brann") and g._debt_navigation().is_empty(),"Reward cannot be repeated; normal GPS resumes")
 check(g.saved_checkpoint==checkpoint,"Quest autosaves preserve original bonfire checkpoint")
 var data=JSON.parse_string(FileAccess.get_file_as_string("user://eclipse_blade.save"))
 check(data is Dictionary and data.story.debt_phase==D.COMPLETE and data.armor==armor+1,"Actual save includes mission completion and earned armor")
 click(g,"leave");g._leave_interior()
 g.campaign.story.debt_phase=D.INACTIVE
 g._load_checkpoint()
 g.set_physics_process(false)
 check(g.campaign.story.debt_phase==D.COMPLETE and g.battle.armor_level==armor+1,"Actual reload restores earned mission progression and armor")
 g.campaign.chill=true
 g.campaign.story.debt_phase=D.RECOVER_PATCH
 g._update_debt_patch()
 check(not g.debt_patch.visible and g._debt_navigation().is_empty() and g.campaign.goal().begins_with("CHILL"),"Chill hides story objectives and item")
 g.campaign.chill=false;g.campaign.survival=true
 g._update_debt_patch()
 check(not g.debt_patch.visible and g._debt_navigation().is_empty() and g.campaign.goal().begins_with("SURVIVE"),"Survival remains independent")
 print("DEBT_RESULT ",failures)
 g.queue_free()
 await process_frame
 quit(failures)
