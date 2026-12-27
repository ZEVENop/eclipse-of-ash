extends SceneTree
const D=preload("res://story/debt_of_heaven_mission.gd")
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("VOICE_PASS " if ok else "VOICE_FAIL ")+msg)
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
 root.add_child(g);await frames(4)
 g.start_game(false,false);await frames(4);g.set_physics_process(false)
 var sound:Node3D=g.sound
 var music_db:float=sound.loops.volume_db
 check(is_instance_valid(sound.dialogue_voice) and sound.dialogue_voice.get_parent()==sound,"One bounded world dialogue player")
 for id in sound.NPC_DIALOGUE_IDS:
  check(ResourceLoader.exists("res://assets/sound/story/"+id+".ogg"),"Actual original cue present "+id)
 check(not sound.play_dialogue("unlisted"),"Unknown voice ID ignored")
 check(approach(g,"tavern","tavernkeep") and click(g,"quest") and click(g,"debt_begin"),"Mara's real quest starts")
 click(g,"leave");g._leave_interior();g._teleport(g.gnome.position);g.action("talk")
 check(click(g,"debt_ivo") and sound.dialogue_cue=="09_soldier" and sound.dialogue_voice.playing,"Ivo's original voiced memory plays in real modal")
 check(g.npc_dialogue.text.text.contains("I said I'd be home") and sound.loops.volume_db==music_db-8.0,"Matching subtitle and local music duck")
 click(g,"leave")
 check(sound.dialogue_cue.is_empty() and not sound.dialogue_voice.playing and sound.loops.volume_db==music_db,"Closing conversation stops speech and restores music")
 g._teleport(g.debt_patch.position);g.action("talk")
 check(g.campaign.story.debt_phase==D.RETURN_MARA,"Physical keepsake recovers")
 check(approach(g,"tavern","tavernkeep") and click(g,"debt_return") and sound.dialogue_cue=="10_mara","Mara says approved exact patch line")
 check(g.npc_dialogue.text.text.contains("I remember making it"),"Actual matching Mara subtitle")
 click(g,"leave");g._leave_interior()
 check(approach(g,"blacksmith","upgrade_forge") and sound.dialogue_cue=="17_brann" and g.npc_dialogue.text.text.contains("Not his face"),"Brann's first conversation has original voice")
 var armor:int=g.battle.armor_level
 check(click(g,"debt_brann") and sound.dialogue_cue=="19_brann" and g.battle.armor_level==armor+1,"Reward cue switches, real armor stat earned")
 click(g,"leave")
 check(not sound.dialogue_voice.playing and sound.loops.volume_db==music_db,"Reward voice stopped on exit; no lingering audio")
 sound.toggle_music()
 check(not sound.music_enabled and sound.play_dialogue("17_brann") and sound.dialogue_voice.playing and sound.loops.stream_paused,"Dialogue is separate from BGM toggle")
 sound.toggle()
 check(not sound.enabled and not sound.dialogue_voice.playing and not sound.play_dialogue("17_brann"),"Master sound off cancels and prevents voice")
 sound.toggle();sound.toggle_music()
 check(sound.enabled and sound.music_enabled and sound.loops.volume_db==music_db and not sound.loops.stream_paused,"Sound preferences and volume restored")
 print("VOICE_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
