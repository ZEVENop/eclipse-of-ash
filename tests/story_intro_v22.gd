extends SceneTree
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("STORY22_INTRO_PASS " if ok else "STORY22_INTRO_FAIL ")+msg)
 if not ok:failures+=1
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 await process_frame
 g.start_game(false,true)
 await process_frame
 var cinematic:Node3D=g.intro
 check(g.mode=="intro" and is_instance_valid(cinematic) and cinematic.video.is_playing(),"Approved original Blood Eclipse film plays")
 if not is_instance_valid(cinematic):quit(1);return
 cinematic.t=0.0
 cinematic.update_intro(5.2)
 check(cinematic.story_caption.text.contains("Aurelian") and cinematic.story_caption.visible and cinematic.story_caption.get_global_rect().end.y<=root.get_visible_rect().end.y,"Original betrayal caption visible on movie inside screen")
 cinematic.update_intro(12.0)
 check(cinematic.story_caption.text.contains("deserters"),"Timed lore explains vanished soldiers")
 cinematic.skip_button.pressed.emit()
 for i in range(4):await physics_frame
 check(g.mode=="play" and not root.disable_3d and g.campaign.quest_id()=="keeper","Skip remains usable and opens first actual story quest")
 print("STORY22_INTRO_RESULT ",failures)
 g.queue_free()
 await process_frame
 quit(failures)
