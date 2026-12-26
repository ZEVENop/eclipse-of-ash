extends SceneTree
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("INTRO14_PASS " if ok else "INTRO14_FAIL ")+label)
 if not ok:failed+=1
func frames(n:int)->void:
 for i in range(n):await physics_frame
func game_instance()->Node3D:
 var game:Node3D=load("res://main.tscn").instantiate()
 root.add_child(game)
 await frames(3)
 return game
func run()->void:
 root.size=Vector2i(1280,720)
 var game:=await game_instance()
 game.start_game(false,true)
 await frames(4)
 var intro:Node3D=game.intro
 check(game.mode=="intro" and is_instance_valid(intro),"Normal intro starts")
 if not is_instance_valid(intro):quit(1);return
 check(root.disable_3d and game.realm.process_mode==Node.PROCESS_MODE_DISABLED and game.battle.process_mode==Node.PROCESS_MODE_DISABLED,"World and AI disabled during intro")
 check(intro.video.stream is VideoStreamTheora and intro.video.is_playing(),"Native Theora playback")
 check(intro.skip_button.visible and intro.skip_button.get_global_rect().size.x>=100,"Top-right skip visible")
 if DisplayServer.get_name()!="headless":
  await create_timer(3.0).timeout
  var frame_a:Texture2D=intro.video.get_video_texture()
  check(is_instance_valid(frame_a) and frame_a.get_width()==960,"Video texture has correct dimensions")
  await RenderingServer.frame_post_draw
  var first:=root.get_texture().get_image()
  first.save_png("res://QA/v13/intro-video-native.png")
  var pos:float=intro.video.stream_position
  await create_timer(2.0).timeout
  check(intro.video.stream_position>pos+1.0,"Video advances in real time")
  await RenderingServer.frame_post_draw
  var second:=root.get_texture().get_image()
  check(first.get_data()!=second.get_data(),"Actual movie changes rendered pixels")
 intro.skip_button.pressed.emit()
 check(not root.disable_3d and not intro.video.is_playing(),"Skip stops video and restores world immediately")
 await frames(2)
 check(game.mode=="play" and game.battle.process_mode!=Node.PROCESS_MODE_DISABLED,"Skip enters actual gameplay")
 game.queue_free();await process_frame;await process_frame
 game=await game_instance()
 game.action("survival_start")
 await frames(3)
 check(game.mode=="play" and game.survival.active and not is_instance_valid(game.intro),"Survival goes straight into distinct gameplay")
 game.queue_free();await process_frame;await process_frame
 print("INTRO14_RESULT ",failed)
 quit(failed)
