extends PanelContainer
## Fixed-size arrow-paged catalogue. No popup, scroll list, or select-on-swipe.
## The small OptionButton-shaped API deliberately keeps existing authoring tests,
## filters and PLACE integration stable.
signal selection_changed(index:int)
signal accepted
signal closed
signal search_changed(query:String)
signal filter_requested
const PAGE_SIZE:=12
const COLS:=4
const THUMB_PATH:="res://ui/creator_thumbs/"
var selected: int = -1
var item_count: int = 0
var page:=0
var labels:Array[String]=[]
var icons:Array[String]=[]
var cards:Array[Button]=[]
var card_labels:Array[Label]=[]
var card_pictures:Array[TextureRect]=[]
var card_badges:Array[Label]=[]
var image_cache:Dictionary={}
var previous_button:Button
var next_button:Button
var page_label:Label
var selection_label:Label
var search:LineEdit
var filter:Button
var use_button:Button
var grid:GridContainer
var _built:=false
var _style_normal:StyleBoxFlat
var _style_selected:StyleBoxFlat

## Only an intentional, stationary tap emits pressed; emulated mouse or screen
## touch events are both supported, and drifting on a card never selects it.
class TapCard extends Button:
 var _press_point:=Vector2.ZERO
 var _pressed_pointer:=-2
 var _dragged:=false
 var _last_touch_end:=0
 const DRAG_LIMIT:=9.0
 func _ready()->void:
  button_mask=0
  focus_mode=Control.FOCUS_NONE
 func _gui_input(event:InputEvent)->void:
  if disabled:return
  if event is InputEventScreenTouch:
   if event.pressed:
    if _pressed_pointer<0 or _pressed_pointer==event.index:
     _pressed_pointer=event.index
     _press_point=event.position
     _dragged=false
   elif _pressed_pointer==event.index:
    var ok:=not _dragged and _press_point.distance_to(event.position)<=DRAG_LIMIT and Rect2(Vector2.ZERO,size).has_point(event.position)
    _pressed_pointer=-2
    _last_touch_end=Time.get_ticks_msec()
    if ok:pressed.emit()
   accept_event()
  elif event is InputEventScreenDrag:
   if _pressed_pointer==event.index and event.position.distance_to(_press_point)>DRAG_LIMIT:_dragged=true
   accept_event()
  elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
   if _pressed_pointer>=0 or (_last_touch_end>0 and Time.get_ticks_msec()-_last_touch_end<140):
    accept_event();return
   if event.pressed:
    _pressed_pointer=-1;_press_point=event.position;_dragged=false
   elif _pressed_pointer==-1:
    var ok:=not _dragged and _press_point.distance_to(event.position)<=DRAG_LIMIT and Rect2(Vector2.ZERO,size).has_point(event.position)
    _pressed_pointer=-2
    if ok:pressed.emit()
   accept_event()
  elif event is InputEventMouseMotion:
   if _pressed_pointer==-1 and event.position.distance_to(_press_point)>DRAG_LIMIT:_dragged=true
   accept_event()
 func reset_pointer()->void:
  _pressed_pointer=-2
  _dragged=false

func _ready()->void:
 _build()
func _box_style(color:Color,border:Color,px:int)->StyleBoxFlat:
 var sb:=StyleBoxFlat.new()
 sb.bg_color=color
 sb.set_border_width_all(px)
 sb.border_color=border
 sb.set_corner_radius_all(5)
 return sb
func _build()->void:
 if _built:return
 _built=true
 mouse_filter=Control.MOUSE_FILTER_STOP
 var shell:=_box_style(Color("#111924"),Color("#986a37"),2)
 shell.content_margin_left=7;shell.content_margin_right=7;shell.content_margin_top=6;shell.content_margin_bottom=6
 add_theme_stylebox_override("panel",shell)
 _style_normal=_box_style(Color("#283342"),Color("#67788c"),1)
 _style_selected=_box_style(Color("#344e4b"),Color("#efc86d"),3)
 var box:=VBoxContainer.new();box.add_theme_constant_override("separation",4);add_child(box)
 var header:=HBoxContainer.new();box.add_child(header)
 var title:=Label.new();title.text="WORLD ASSET LIBRARY";title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;title.add_theme_font_size_override("font_size",16);header.add_child(title)
 var cancel:=Button.new();cancel.name="CatalogClose";cancel.text="✕ CLOSE";cancel.custom_minimum_size=Vector2(84,28);header.add_child(cancel);cancel.pressed.connect(func():closed.emit())
 var controls:=HBoxContainer.new();box.add_child(controls)
 search=LineEdit.new();search.name="CatalogSearch";search.placeholder_text="Search monsters or props…";search.size_flags_horizontal=Control.SIZE_EXPAND_FILL;search.custom_minimum_size.y=28;search.add_theme_font_size_override("font_size",13);controls.add_child(search);search.text_changed.connect(func(q):search_changed.emit(q))
 filter=Button.new();filter.name="CatalogFilter";filter.text="ALL ASSETS";filter.custom_minimum_size=Vector2(126,28);filter.add_theme_font_size_override("font_size",12);controls.add_child(filter);filter.pressed.connect(func():filter_requested.emit())
 grid=GridContainer.new();grid.name="AssetGrid";grid.columns=COLS;grid.add_theme_constant_override("h_separation",4);grid.add_theme_constant_override("v_separation",4);grid.size_flags_vertical=Control.SIZE_EXPAND_FILL;box.add_child(grid)
 for i in PAGE_SIZE:
  var c:=TapCard.new();c.name="AssetCard%d"%i;c.custom_minimum_size=Vector2(98,92);c.size_flags_horizontal=Control.SIZE_EXPAND_FILL;c.size_flags_vertical=Control.SIZE_EXPAND_FILL;c.clip_contents=true
  c.add_theme_stylebox_override("normal",_style_normal);c.add_theme_stylebox_override("hover",_style_normal);c.add_theme_stylebox_override("pressed",_style_selected);c.add_theme_stylebox_override("focus",_style_selected)
  grid.add_child(c)
  var body:=VBoxContainer.new();body.mouse_filter=Control.MOUSE_FILTER_IGNORE;body.add_theme_constant_override("separation",1);c.add_child(body);body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);body.offset_left=3;body.offset_right=-3;body.offset_top=3;body.offset_bottom=-3
  var pic:=TextureRect.new();pic.mouse_filter=Control.MOUSE_FILTER_IGNORE;pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;pic.custom_minimum_size=Vector2(0,55);pic.size_flags_vertical=Control.SIZE_EXPAND_FILL;body.add_child(pic)
  var badge:=Label.new();badge.mouse_filter=Control.MOUSE_FILTER_IGNORE;badge.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;badge.add_theme_font_size_override("font_size",12);badge.add_theme_color_override("font_color",Color("#9fe1cd"));body.add_child(badge)
  var label:=Label.new();label.mouse_filter=Control.MOUSE_FILTER_IGNORE;label.add_theme_font_size_override("font_size",10);label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;label.max_lines_visible=2;label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;label.custom_minimum_size.y=25;body.add_child(label)
  cards.append(c);card_labels.append(label);card_pictures.append(pic);card_badges.append(badge)
  c.pressed.connect(func():_card_pressed(i))
 var navigation:=HBoxContainer.new();box.add_child(navigation)
 previous_button=Button.new();previous_button.name="CatalogUp";previous_button.text="▲  UP";previous_button.custom_minimum_size=Vector2(106,34);navigation.add_child(previous_button);previous_button.pressed.connect(previous_page)
 page_label=Label.new();page_label.name="CatalogPage";page_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;page_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;page_label.add_theme_font_size_override("font_size",13);navigation.add_child(page_label)
 next_button=Button.new();next_button.name="CatalogDown";next_button.text="DOWN  ▼";next_button.custom_minimum_size=Vector2(106,34);navigation.add_child(next_button);next_button.pressed.connect(next_page)
 var footer:=HBoxContainer.new();box.add_child(footer)
 selection_label=Label.new();selection_label.name="SelectedAsset";selection_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;selection_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;selection_label.add_theme_font_size_override("font_size",12);footer.add_child(selection_label)
 use_button=Button.new();use_button.name="CatalogUseSelected";use_button.text="USE SELECTED";use_button.custom_minimum_size=Vector2(139,34);footer.add_child(use_button);use_button.pressed.connect(func():if selected>=0:accepted.emit())
 _refresh()
func clear()->void:
 labels.clear();icons.clear();selected=-1;item_count=0;page=0
func add_item(label:String,monster_id:String="",fallback_badge:String="")->void:
 labels.append(label)
 # Monster image filename is the authoritative roster id; all 50 are shipped.
 icons.append(monster_id if not monster_id.is_empty() else "@"+fallback_badge)
 item_count=labels.size()
func get_item_text(index:int)->String:
 return labels[index] if index>=0 and index<labels.size() else ""
func select(index:int)->void:
 if index<0 or index>=item_count:return
 selected=index
 page=int(index/PAGE_SIZE)
 _refresh()
 selection_changed.emit(selected)
func finish_items()->void:
 page=clampi(page,0,page_count()-1)
 _refresh()
func page_count()->int:
 return maxi(1,ceili(float(item_count)/PAGE_SIZE))
func previous_page()->void:
 if page>0:page-=1;_refresh()
func next_page()->void:
 if page+1<page_count():page+=1;_refresh()
func _card_pressed(slot:int)->void:
 var index:=page*PAGE_SIZE+slot
 if index>=item_count:return
 selected=index
 _refresh()
 selection_changed.emit(selected)
func _get_texture(id:String)->Texture2D:
 if id.begins_with("@") or id.is_empty():return null
 if not image_cache.has(id):
  var path:=THUMB_PATH+id+".png"
  image_cache[id]=load(path) as Texture2D if ResourceLoader.exists(path) else null
 return image_cache[id]
func _refresh()->void:
 if not _built:return
 var first:=page*PAGE_SIZE
 for slot in PAGE_SIZE:
  var idx:=first+slot
  var card:=cards[slot]
  card.reset_pointer()
  var valid:=idx<item_count
  card.disabled=not valid
  card.modulate=Color.WHITE if valid else Color(1,1,1,.25)
  card.add_theme_stylebox_override("normal",_style_selected if idx==selected and valid else _style_normal)
  card.add_theme_stylebox_override("hover",_style_selected if idx==selected and valid else _style_normal)
  card_labels[slot].text=labels[idx].trim_prefix("LIVE · ") if valid else ""
  var id:=icons[idx] if valid else ""
  var texture:=_get_texture(id)
  card_pictures[slot].texture=texture
  card_pictures[slot].visible=valid and texture!=null
  card_badges[slot].text="" if not valid else ("LIVE" if not id.begins_with("@") else id.trim_prefix("@"))
  if valid and texture==null:card_badges[slot].size_flags_vertical=Control.SIZE_EXPAND_FILL
  else:card_badges[slot].size_flags_vertical=Control.SIZE_SHRINK_CENTER
 previous_button.disabled=page<=0
 next_button.disabled=page+1>=page_count()
 page_label.text="%d / %d   ·   %d–%d of %d"%[page+1,page_count(),first+1 if item_count>0 else 0,mini(item_count,first+PAGE_SIZE),item_count]
 selection_label.text="Selected: "+get_item_text(selected) if selected>=0 else "Tap an asset card"
 use_button.disabled=selected<0
