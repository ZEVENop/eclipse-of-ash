extends CanvasLayer
## Original conversation surface: authored dialogue with explicit, large touch
## choices. Gameplay/economy remain owned by Game, never by this view.
signal choice_selected(id: String)
signal dismissed
const INK=Color("#e6dfd1")
const GOLD=Color("#d9b77e")
var shade: ColorRect
var plate: Panel
var speaker: Label
var role: Label
var text: Label
var buttons: GridContainer
var choices: Dictionary={}
var opened:=false
var close_button:Button
var touch_pointer:=-1
var touch_button:Button
var touch_start:=Vector2.ZERO
var touch_dragged:=false
const TOUCH_DRAG_LIMIT:=14.0

func _ready()->void:
 layer=40
 shade=ColorRect.new()
 shade.color=Color(.018,.012,.04,.14)
 shade.mouse_filter=Control.MOUSE_FILTER_STOP
 add_child(shade)
 shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 plate=Panel.new()
 plate.name="DialoguePlate"
 shade.add_child(plate)
 plate.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
 plate.offset_left=-405
 plate.offset_right=405
 plate.offset_top=-246
 plate.offset_bottom=-9
 plate.add_theme_stylebox_override("panel",_style(Color(.075,.067,.105,.96),GOLD,2,8))
 var crest:=_label("◆",24,GOLD)
 plate.add_child(crest)
 crest.position=Vector2(19,12)
 crest.size=Vector2(26,34)
 speaker=_label("",21,GOLD)
 speaker.name="SpeakerName"
 plate.add_child(speaker)
 speaker.position=Vector2(53,8)
 speaker.size=Vector2(680,28)
 role=_label("",11,Color("#bdb6c4"))
 role.name="SpeakerRole"
 plate.add_child(role)
 role.position=Vector2(54,36)
 role.size=Vector2(676,16)
 var close:=_button("×")
 close_button=close
 close.name="CloseDialogue"
 close.custom_minimum_size=Vector2(48,42)
 plate.add_child(close)
 close.position=Vector2(744,10)
 close.size=Vector2(48,42)
 close.pressed.connect(func():dismissed.emit())
 var divider:=ColorRect.new()
 divider.color=Color(.60,.46,.30,.56)
 plate.add_child(divider)
 divider.position=Vector2(18,57)
 divider.size=Vector2(774,1)
 divider.mouse_filter=Control.MOUSE_FILTER_IGNORE
 text=_label("",18,INK)
 text.name="ConversationText"
 text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 text.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 plate.add_child(text)
 text.position=Vector2(22,62)
 text.size=Vector2(766,66)
 buttons=GridContainer.new()
 buttons.name="Choices"
 buttons.columns=2
 buttons.add_theme_constant_override("h_separation",10)
 buttons.add_theme_constant_override("v_separation",5)
 plate.add_child(buttons)
 buttons.position=Vector2(19,135)
 buttons.size=Vector2(772,85)
 shade.hide()

func _style(bg:Color,border:Color,width:int,radius:int)->StyleBoxFlat:
 var style:=StyleBoxFlat.new()
 style.bg_color=bg
 style.border_color=border
 style.set_border_width_all(width)
 style.set_corner_radius_all(radius)
 style.content_margin_left=12
 style.content_margin_right=12
 return style

func _label(value:String,fs:int,color:Color)->Label:
 var l:=Label.new()
 l.text=value
 l.mouse_filter=Control.MOUSE_FILTER_IGNORE
 l.add_theme_font_size_override("font_size",fs)
 l.add_theme_color_override("font_color",color)
 return l

func _button(value:String)->Button:
 var btn:=Button.new()
 btn.text=value
 btn.focus_mode=Control.FOCUS_NONE
 btn.custom_minimum_size=Vector2(362,46)
 btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 btn.add_theme_font_size_override("font_size",16)
 btn.add_theme_color_override("font_color",INK)
 btn.add_theme_color_override("font_hover_color",GOLD)
 btn.add_theme_stylebox_override("normal",_style(Color("#252331"),Color("#695846"),1,5))
 btn.add_theme_stylebox_override("hover",_style(Color("#352d3d"),GOLD,1,5))
 btn.add_theme_stylebox_override("pressed",_style(Color("#413341"),GOLD,2,5))
 return btn

func show_dialogue(who:String,subtitle:String,line:String,options:Array)->void:
 _clear_touch()
 speaker.text=who
 role.text=subtitle.to_upper()
 text.text=line
 choices.clear()
 for old in buttons.get_children():
  buttons.remove_child(old)
  old.queue_free()
 for option in options:
  var id:String=option[0]
  var btn:=_button(str(option[1]))
  btn.name="Choice_"+id
  buttons.add_child(btn)
  choices[id]=btn
  btn.pressed.connect(func():
   if opened and choices.get(id)==btn:
    if id=="leave":dismissed.emit()
    else:choice_selected.emit(id))
 # Fit all existing story choices in the visible plate; no hidden bottom row.
 var rows:int=ceili(float(options.size())/float(buttons.columns))
 var grid_height:float=float(rows)*46.0+float(maxi(0,rows-1))*5.0
 buttons.size.y=maxf(85.0,grid_height)
 plate.offset_top=plate.offset_bottom-maxf(237.0,135.0+grid_height+12.0)
 opened=true
 shade.show()

func is_open()->bool:
 return opened

func close_dialogue()->void:
 _clear_touch()
 opened=false
 choices.clear()
 shade.hide()

# Dialogues accept native screen-touch events directly. They do not depend on
# Android mouse emulation: one held finger can select only its original button.
func _clear_touch()->void:
 touch_pointer=-1
 touch_button=null
 touch_dragged=false

func _touch_hit(btn:Button,point:Vector2)->bool:
 if not is_instance_valid(btn) or btn.disabled or not btn.is_visible_in_tree():return false
 return Rect2(Vector2.ZERO,btn.size).has_point(btn.get_global_transform_with_canvas().affine_inverse()*point)

func _input(event:InputEvent)->void:
 if not opened:return
 if event is InputEventScreenTouch:
  if event.canceled:
   if touch_pointer==event.index:_clear_touch()
  elif event.pressed and touch_pointer==-1:
   touch_pointer=event.index
   touch_start=event.position
   touch_dragged=false
   if _touch_hit(close_button,event.position):touch_button=close_button
   else:
    for btn in choices.values():
     if _touch_hit(btn,event.position):touch_button=btn;break
  elif not event.pressed and touch_pointer==event.index:
   var btn:Button=touch_button
   var activate:bool=not touch_dragged and touch_start.distance_to(event.position)<=TOUCH_DRAG_LIMIT and _touch_hit(btn,event.position)
   _clear_touch()
   if activate:btn.pressed.emit()
  get_viewport().set_input_as_handled()
 elif event is InputEventScreenDrag:
  if event.index==touch_pointer and touch_start.distance_to(event.position)>TOUCH_DRAG_LIMIT:touch_dragged=true
  get_viewport().set_input_as_handled()
 elif event is InputEventMouseButton and event.device==InputEvent.DEVICE_ID_EMULATION:
  # A synthetic mouse event from a touch must never repeat a native choice.
  get_viewport().set_input_as_handled()
