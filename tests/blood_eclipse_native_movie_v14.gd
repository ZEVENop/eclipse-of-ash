extends SceneTree
const Intro=preload("res://cutscenes/eclipse_intro.gd")
var failed:=0
class StubHUD extends CanvasLayer:
 var cinema:Control
 func _ready()->void:
  cinema=Control.new()
  add_child(cinema)
  cinema.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
class StubSound extends Node:
 var loops:AudioStreamPlayer
 func _ready()->void:
  loops=AudioStreamPlayer.new()
  add_child(loops)
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("NATIVE_MOVIE_PASS " if ok else "NATIVE_MOVIE_FAIL ")+msg)
 if not ok:failed+=1
func run()->void:
 root.size=Vector2i(960,540)
 var hud:=StubHUD.new();root.add_child(hud)
 var sound:=StubSound.new();root.add_child(sound)
 var realm:=Node3D.new();root.add_child(realm)
 var intro:=Intro.new();root.add_child(intro)
 intro.prepare(null,realm,sound,hud,false)
 await create_timer(3.).timeout
 check(intro.video.is_playing() and intro.video.stream_position>1.5,"Actual native video advancing")
 var texture:Texture2D=intro.video.get_video_texture()
 print("NATIVE_MOVIE_TEXTURE ",texture.get_size() if texture else Vector2.ZERO)
 check(texture!=null and texture.get_width()==960 and texture.get_height() in [540,544],"960px-wide native Theora texture with codec padding")
 await RenderingServer.frame_post_draw
 var first:=root.get_texture().get_image()
 first.save_png("res://QA/v13/intro-native-frame.png")
 var start:float=intro.video.stream_position
 await create_timer(2.).timeout
 await RenderingServer.frame_post_draw
 check(intro.video.stream_position>start+1. and first.get_data()!=root.get_texture().get_image().get_data(),"Real movie pixels animate")
 var end_time:=Time.get_ticks_msec()+35000
 while not intro.done and Time.get_ticks_msec()<end_time:
  await process_frame
 check(intro.done and (not is_instance_valid(intro.video) or not intro.video.is_playing()) and not root.disable_3d,"Natural playback finished, world restored")
 check(intro.update_intro(0.),"Completion signals gameplay transition")
 print("NATIVE_MOVIE_RESULT ",failed)
 quit(failed)
