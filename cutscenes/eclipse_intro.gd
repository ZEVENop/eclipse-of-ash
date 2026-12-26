extends Node3D
## Approved thirty-second Blood Eclipse movie. Normal mode only.
## No 3D rendering, AI or ambient audio behind it; skip always responds.
const TOTAL:=30.0
const MOVIE=preload("res://cutscenes/media/eclipse_blood_intro_v14.ogv")
var total:=TOTAL
var t:=0.0
var done:=false
var restored:=false
var survival_mode:=false
var ui
var intro_viewport:Viewport
var previous_3d_disabled:=false
var intro_realm:Node
var previous_realm_process:=Node.PROCESS_MODE_INHERIT
var ambient:AudioStreamPlayer
var previous_ambient_paused:=false
var overlay:Control
var video:VideoStreamPlayer
var skip_button:Button
var old_visibility:Dictionary={}
var story_caption:Label
# Original captions accompany the existing approved cinematic and narration.
# They add the betrayal without replacing the user's established world visuals.
const STORY_CAPTIONS:Array=[
 [0.3,4.5,"In the kingdom’s last war, the moon turned to blood."],
 [4.7,9.0,"King Aurelian asked the night for victory."],
 [9.2,15.6,"The legions came. The price was the names of his own army."],
 [15.9,21.0,"Soldiers vanished from the rolls. The crown called them deserters."],
 [21.3,26.0,"One exile returns to Obsidian Keep. The stolen names still wait."],
 [26.2,29.5,"ECLIPSE BLADE  ·  THE LEDGER OF NIGHT"]
]

func _full(control:Control,parent:Control)->void:
 parent.add_child(control)
 control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 control.mouse_filter=Control.MOUSE_FILTER_IGNORE

func prepare(_cam,realm,s,hud,survival:bool=false)->void:
 survival_mode=survival
 ui=hud
 if survival_mode:
  done=true
  return
 intro_viewport=get_viewport()
 previous_3d_disabled=intro_viewport.disable_3d
 intro_viewport.disable_3d=true
 intro_realm=realm
 if is_instance_valid(intro_realm):
  previous_realm_process=intro_realm.process_mode
  intro_realm.process_mode=Node.PROCESS_MODE_DISABLED
 if is_instance_valid(s) and is_instance_valid(s.loops):
  ambient=s.loops
  previous_ambient_paused=ambient.stream_paused
  ambient.stream_paused=true
 for child in ui.cinema.get_children():
  if child is Control:
   old_visibility[child]=child.visible
   child.hide()
 overlay=Control.new()
 overlay.name="BloodEclipseMovie"
 _full(overlay,ui.cinema)
 var backdrop:=ColorRect.new()
 backdrop.color=Color.BLACK
 _full(backdrop,overlay)
 var aspect:=AspectRatioContainer.new()
 aspect.ratio=16.0/9.0
 aspect.stretch_mode=AspectRatioContainer.STRETCH_FIT
 _full(aspect,overlay)
 video=VideoStreamPlayer.new()
 video.name="ApprovedBloodEclipseVideo"
 video.expand=true
 video.mouse_filter=Control.MOUSE_FILTER_IGNORE
 video.stream=MOVIE
 aspect.add_child(video)
 video.finished.connect(skip)
 story_caption=Label.new()
 story_caption.name="StoryCaption"
 overlay.add_child(story_caption)
 story_caption.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
 story_caption.offset_left=-380
 story_caption.offset_right=380
 story_caption.offset_top=-86
 story_caption.offset_bottom=-24
 story_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 story_caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 story_caption.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 story_caption.mouse_filter=Control.MOUSE_FILTER_IGNORE
 story_caption.add_theme_font_size_override("font_size",19)
 story_caption.add_theme_color_override("font_color",Color("#f4e8ce"))
 story_caption.add_theme_color_override("font_shadow_color",Color(0,0,0,.98))
 story_caption.add_theme_constant_override("shadow_offset_x",2)
 story_caption.add_theme_constant_override("shadow_offset_y",2)
 story_caption.add_theme_constant_override("outline_size",5)
 story_caption.add_theme_color_override("font_outline_color",Color(0,0,0,.9))
 skip_button=Button.new()
 skip_button.name="SkipMovie"
 skip_button.text="SKIP  >"
 overlay.add_child(skip_button)
 skip_button.anchor_left=1.0
 skip_button.anchor_right=1.0
 skip_button.offset_left=-124
 skip_button.offset_right=-16
 skip_button.offset_top=16
 skip_button.offset_bottom=56
 skip_button.focus_mode=Control.FOCUS_NONE
 skip_button.add_theme_font_size_override("font_size",18)
 skip_button.add_theme_color_override("font_color",Color("#f7e5b8"))
 var style:=StyleBoxFlat.new()
 style.bg_color=Color(.02,.018,.025,.88)
 style.border_color=Color("#e0c08b")
 style.set_border_width_all(1)
 style.set_corner_radius_all(5)
 for state in ["normal","hover","pressed","focus"]:
  skip_button.add_theme_stylebox_override(state,style)
 skip_button.pressed.connect(skip)
 video.play()

func update_intro(dt:float)->bool:
 if not done:
  t+=dt
  if is_instance_valid(story_caption):
   var value:String=""
   for caption in STORY_CAPTIONS:
    if t>=float(caption[0]) and t<float(caption[1]):
     value=str(caption[2]);break
   if story_caption.text!=value:story_caption.text=value
  # Fail safe for any unavailable or interrupted native decoder.
  if t>=TOTAL+2.0:
   skip()
 if done:
  finish()
  return true
 return false

func skip()->void:
 done=true
 if is_instance_valid(ui) and is_instance_valid(ui.cinema):
  ui.cinema.hide()
 _restore()

func _restore()->void:
 if restored:return
 restored=true
 if is_instance_valid(video):video.stop()
 if is_instance_valid(overlay):
  overlay.hide()
  overlay.queue_free()
 for child in old_visibility:
  if is_instance_valid(child):child.visible=old_visibility[child]
 old_visibility.clear()
 if is_instance_valid(intro_realm):intro_realm.process_mode=previous_realm_process
 if is_instance_valid(intro_viewport):intro_viewport.disable_3d=previous_3d_disabled
 if is_instance_valid(ambient):ambient.stream_paused=previous_ambient_paused

func finish()->void:
 if is_instance_valid(ui) and is_instance_valid(ui.cinema):ui.cinema.hide()
 _restore()
 if not is_queued_for_deletion():queue_free()

func _exit_tree()->void:
 _restore()
