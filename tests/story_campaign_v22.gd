extends SceneTree
const Campaign=preload("res://story/campaign.gd")
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("STORY22_PASS " if ok else "STORY22_FAIL ")+msg)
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
func defeat(g:Node3D,a:Node3D)->bool:
 if not is_instance_valid(a):return false
 a.set_meta("ai_suspended",false)
 g.battle.damage_enemy(a,100000.0)
 return a.dead
func patrol(g:Node3D,key:String)->Node3D:
 for a in g.battle.enemies:
  if is_instance_valid(a) and a.get_meta("story_patrol","")==key:return a
 return null
func run()->void:
 root.size=Vector2i(960,540)
 # Versionless old checkpoint reconstruction never changes numerical counts.
 var old=Campaign.new()
 old.tavernkeeper=true;old.riel=true;old.scouts=2;old.warriors=1
 old.load_story({})
 check(old.scouts==2 and old.warriors==1 and old.story_patrols.has("scout:0") and old.story_patrols.has("scout:1") and old.story_patrols.has("warrior:0"),"Legacy partial quest counts migrate to unique patrol identities")
 old.defeat("scout","scout:0")
 check(old.scouts==2,"Already-counted patrol cannot inflate quest")
 old.defeat("scout","scout:2")
 check(old.scouts==3,"Remaining unique patrol advances quest")
 var branch=Campaign.new()
 branch.survival=true
 branch.defeat("scout","scout:0")
 check(branch.scouts==0 and branch.story_dialogue("riel",{},"swordsman").is_empty() and branch.goal().contains("60"),"Independent 60-target Survival mode")
 branch.survival=false;branch.chill=true
 check(branch.story_dialogue("riel",{},"swordsman").is_empty() and branch.goal().begins_with("CHILL"),"Chill mode has no forced story")
 branch.chill=false
 branch.warden=true;branch.vespera=true;branch.marrow=true;branch.kaelen=true;branch.regent=true;branch.demon_ignis=true;branch.demon_king=true
 check(branch.can_choose("freedom") and branch.can_choose("throne") and not branch.can_choose("covenant") and not branch.can_choose("unknown"),"Both standard endings remain accessible; covenant requires three testimonies; invalid choice rejected")
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 await frames(3)
 g.start_game(false,false)
 await frames(4)
 g.set_physics_process(false)
 var checkpoint:Vector3=g.saved_checkpoint
 check(g.campaign.quest_id()=="keeper" and not is_instance_valid(g.battle.objective_enemy()),"New game starts with tavern quest instead of unsolicited enemy marker")
 check(approach(g,"tavern","tavernkeep"),"Actual tavern conversation opens")
 check(g.npc_dialogue.role.text.contains("MARA"),"NPC motive and named identity visible")
 check(not g.campaign.tavernkeeper and click(g,"quest") and g.campaign.tavernkeeper,"Keeper choice accepts actual quest")
 check(click(g,"story_witness") and g.campaign.story.witness_count()==1 and g.saved_checkpoint==checkpoint,"Mara witness saved without shifting bonfire")
 check(not g.npc_dialogue.choices.has("story_witness"),"Witness can be recorded only once")
 click(g,"leave")
 check(approach(g,"tavern","riel") and click(g,"quest") and g.battle.skills_unlocked,"Riel teaching unlocks actual class abilities")
 var before:int=g.economy.count("health_potion")
 check(click(g,"story_oath_protect") and g.campaign.story.oath=="protect" and g.economy.count("health_potion")==before+1,"Protect oath chooses persistent stance and grants real potion")
 check(not g.npc_dialogue.choices.has("story_oath_expose"),"Mutually exclusive oath cannot reward twice")
 check(click(g,"story_witness") and g.campaign.story.witness_count()==2,"Riel's erased card recorded")
 click(g,"leave")
 g._leave_interior()
 check(g.campaign.quest_id()=="scouts" and g.battle.objective_enemy().has_meta("story_patrol"),"Objective tracks a real primary patrol")
 for key in ["scout:0","scout:1","scout:2","warrior:0","warrior:1"]:
  check(defeat(g,patrol(g,key)),"Actual battle defeats "+key)
 check(g.campaign.quest_id()=="watcher","Patrol clear unlocks watcher chapter")
 g.battle.sync_encounters()
 var watcher:Node3D=g.battle.objective_enemy()
 check(is_instance_valid(watcher) and watcher.kind=="fiend" and watcher.get_meta("story_objective",false),"Actual Eclipse Gargoyle spawns and becomes objective")
 check(defeat(g,watcher) and g.campaign.quest_id()=="seal","Gargoyle defeat drives sigil quest")
 g._teleport(g.sigil_marker.position)
 g.action("talk")
 check(g.campaign.sigil and g.campaign.quest_id()=="dead","Actual sigil interaction unlocks cave")
 g._teleport(g.gnome.position)
 g._open_npc_dialogue("gnome",g.gnome.position)
 check(click(g,"story_witness") and g.campaign.story.witness_count()==3,"Third living testimony records at bridge")
 click(g,"leave")
 for key in ["undead:0","undead:1","elite:0","elite:1"]:
  check(defeat(g,patrol(g,key)),"Actual battle defeats "+key)
 check(g.campaign.quest_id()=="ascent","Cave cleared before storm ride")
 var z:float=-160
 g._teleport(Vector3(g.realm.path_x(z),g.realm.road_y(z),z))
 g.action("mount")
 g.set_physics_process(true)
 await frames(5)
 g.set_physics_process(false)
 check(g.campaign.rode_storm and g.campaign.quest_id()=="beacon","Mounted Storm Ascent triggers next chapter")
 if g.riding:g.action("mount")
 g._teleport(g.beacon.position)
 g.action("talk")
 check(g.campaign.beacon and g.beacon.lit and g.campaign.quest_id()=="warden","Real Obsidian beacon interaction opens last oath")
 g.battle.sync_encounters()
 var warden:Node3D=g.battle.objective_enemy()
 check(is_instance_valid(warden) and warden.kind=="warden","Hollow Winged Knight actual spawned objective")
 check(defeat(g,warden) and g.campaign.quest_id()=="banshee","Warden opens Demon Realm route")
 g._activate_demon_realm()
 var distinct:Dictionary={}
 for id in ["crimson_banshee","plague_lord","soul_reaper","fallen_archangel","eclipse_general_malakor","demon_king"]:
  var p:Vector3=g.battle.story_destination()
  distinct[str(p)]=true
  g._teleport(p)
  g.battle._sync_demon_boss()
  var a:Node3D=g.battle.demon_boss
  check(is_instance_valid(a) and a.get_meta("roster_id","")==id and a.get_meta("story_objective",false) and g.battle.objective_enemy()==a,"Actual staged boss "+id)
  if id=="demon_king" and is_instance_valid(a):
   a.set_meta("ai_suspended",false)
   g.battle.damage_enemy(a,a.max_health*.55)
   check(int(a.get_meta("boss_phase",0))==2 and not a.dead,"Final Demon King transitions to phase II")
   g.battle.damage_enemy(a,a.max_health*.27)
   check(int(a.get_meta("boss_phase",0))==3 and not a.dead,"Final Demon King transitions to phase III")
  check(defeat(g,a),"Actual defeat "+id)
 check(distinct.size()==6 and g.campaign.all_lords_defeated() and g.campaign.quest_id()=="final","Six distinct Demon Realm stages drive final return")
 g._leave_demon_realm()
 g._teleport(g.beacon.position)
 g.action("talk")
 check(g.mode=="ending" and g.ui.ending_title.text=="THE LEDGER OF NIGHT" and g.campaign.can_choose("covenant"),"Final beacon offers witness-unlocked ending")
 var covenant:Button
 for node in g.ui.ending_view.get_children():
  if node is Button and node.text=="RETURN THE STOLEN NAMES":covenant=node;break
 check(is_instance_valid(covenant) and covenant.visible,"Third ending is a visible actual choice")
 g.choose_ending("return")
 check(g.mode=="play" and g.campaign.ending.is_empty(),"Pending ending can return to kingdom without committing")
 g.action("talk")
 check(g.mode=="ending" and covenant.visible,"Return to beacon reopens pending choice")
 if is_instance_valid(covenant):covenant.pressed.emit()
 check(g.campaign.ending=="covenant" and g.ui.ending_title.text=="THE NAMES RETURN","Actual choice resolves unique epilogue")
 check(not g.campaign.choose("throne"),"Ending cannot be silently overwritten")
 check(absf(g.realm.day_night.get_hour()-6.5)<.05 and g.campaign.story_dialogue("riel",{},"swordsman").line.contains("Ciran"),"Covenant brings visible dawn and a distinct postgame NPC reaction")
 var d=JSON.parse_string(FileAccess.get_file_as_string("user://eclipse_blade.save"))
 check(d is Dictionary and d.ending=="covenant" and d.story.oath=="protect" and d.story.witnesses.size()==3 and d.story.patrols.size()==9,"Real saved checkpoint contains full oath, testimony, patrol and chosen ending")
 print("STORY22_RESULT ",failures)
 g.queue_free()
 await process_frame
 quit(failures)
