extends SceneTree
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("STORY22_SAVE_PASS " if ok else "STORY22_SAVE_FAIL ")+msg)
 if not ok:failures+=1
func run()->void:
 # Standalone actual save fixture using the production checkpoint schema.
 var fixture:Dictionary={"x":0.0,"y":0.35,"z":5.0,"class":"elf","keeper":true,"riel":true,"fiend":true,"sigil":true,"scouts":3,"warriors":2,"undead":2,"elites":2,"rode":true,"beacon":true,"warden":true,"vespera":true,"marrow":true,"kaelen":true,"regent":true,"demon_ignis":true,"demon_king":true,"ending":"covenant","coins":81,"xp":340,"health":70.0,"flasks":2,"story":{"version":1,"oath":"expose","witnesses":{"keeper":true,"riel":true,"king":true},"patrols":{"scout:0":true,"scout:1":true,"scout:2":true,"warrior:0":true,"warrior:1":true,"undead:0":true,"undead:1":true,"elite:0":true,"elite:1":true}}}
 var file:=FileAccess.open("user://eclipse_blade.save",FileAccess.WRITE)
 file.store_string(JSON.stringify(fixture));file.close()
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 await process_frame
 g._load_checkpoint()
 g.set_physics_process(false)
 await process_frame
 check(g.mode=="play" and g.current_class=="elf" and g.campaign.quest_id()=="complete" and g.campaign.ending=="covenant","Completed campaign loads into playable world with original class and ending")
 check(g.campaign.story.oath=="expose" and g.campaign.story.witness_count()==3 and g.campaign.story_patrols.size()==9,"Persistent oath, witnesses and unique patrol identities restored")
 var cleared:int=0
 for a in g.battle.enemies:
  if is_instance_valid(a) and a.has_meta("story_patrol") and g.campaign.story_patrols.has(str(a.get_meta("story_patrol"))) and a.dead and not a.visible:cleared+=1
 check(cleared==9,"All nine counted patrols remain defeated after actual game reload")
 check(g.battle.coins==81 and g.battle.experience==340 and g.battle.flasks==2,"Story migration retains inventory advancement")
 g.battle.sync_encounters()
 check(not is_instance_valid(g.battle.objective_enemy()),"No obsolete quest enemy becomes active after story ending")
 g._teleport(g.beacon.position)
 g.action("talk")
 check(g.mode=="ending" and g.ui.ending_title.text=="THE NAMES RETURN" and not g.campaign.choose("freedom"),"Reloaded ending shows saved epilogue rather than reopening the choice")
 print("STORY22_SAVE_RESULT ",failures)
 g.queue_free()
 await process_frame
 quit(failures)
