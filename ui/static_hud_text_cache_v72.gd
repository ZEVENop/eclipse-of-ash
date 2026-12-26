extends Node
## Cache only rare-changing native HUD text. Original Label stays authoritative
## and draws live while its cache is dirty; no touch area or layout is changed.
## Other HUD values, buttons, map and interactions remain native as before.
var entries:Array[Dictionary]=[]
var target:SubViewport
var pending:=false
var stable_draws:=0
var pixel_scale:=1.0
var refresh_count:=0
var active:=false

func setup(labels:Array)->void:
 if DisplayServer.get_name()=="headless":return
 for source:Label in labels:
  entries.append({"source":source,"original_modulate":source.self_modulate,"text":"","copy":null,"image":null})
 if entries.is_empty():return
 _rebuild()
 set_process(true)

func _scale_for_view()->float:
 # Cache at physical canvas scale, rather than stretching low-res glyphs
 # on modern wide high-res phones. Native fallback on extreme resolutions.
 var physical:=Vector2(DisplayServer.window_get_size())
 var logical:=get_viewport().get_visible_rect().size
 return clampf(minf(physical.x/maxf(1.,logical.x),physical.y/maxf(1.,logical.y)),1.0,3.0)

func _live()->void:
 active=false
 for e in entries:
  if is_instance_valid(e.source):
   e.source.self_modulate=e.original_modulate;e.source.show()
  if is_instance_valid(e.image):e.image.hide()

func _rebuild()->void:
 _live()
 pending=false
 if is_instance_valid(target):target.queue_free()
 pixel_scale=_scale_for_view()
 var width:=0
 var height:=2
 for e in entries:
  var source:Label=e.source
  width=maxi(width,ceili(source.size.x*pixel_scale)+4)
  height+=ceili(source.size.y*pixel_scale)+4
 target=SubViewport.new()
 target.name="RareHudTextAtlas"
 target.size=Vector2i(width,height)
 target.disable_3d=true
 target.transparent_bg=true
 target.world_2d=World2D.new()
 target.render_target_update_mode=SubViewport.UPDATE_DISABLED
 add_child(target)
 var yy:=2
 var blend:=CanvasItemMaterial.new()
 blend.blend_mode=CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
 for e in entries:
  var source:Label=e.source
  if is_instance_valid(e.image):
   e.image.get_parent().remove_child(e.image)
   e.image.queue_free()
  var copy:=source.duplicate(0) as Label
  copy.name="NativeTextCache"
  # The detached viewport does not inherit the original HUD parent's
  # Theme. Retain its complete effective styling, including warm text,
  # shadows and the original custom serif font.
  copy.add_theme_font_override("font",source.get_theme_font("font"))
  copy.add_theme_font_size_override("font_size",source.get_theme_font_size("font_size"))
  copy.add_theme_stylebox_override("normal",source.get_theme_stylebox("normal"))
  for key in ["font_color","font_shadow_color","font_outline_color"]:
   copy.add_theme_color_override(key,source.get_theme_color(key))
  for key in ["shadow_offset_x","shadow_offset_y","outline_size","shadow_outline_size","line_spacing"]:
   copy.add_theme_constant_override(key,source.get_theme_constant(key))
  target.add_child(copy)
  copy.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
  copy.position=Vector2(2,yy)
  copy.size=source.size
  copy.scale=Vector2.ONE*pixel_scale
  copy.self_modulate=e.original_modulate
  copy.mouse_filter=Control.MOUSE_FILTER_IGNORE
  var pixels:=Vector2(ceili(source.size.x*pixel_scale),ceili(source.size.y*pixel_scale))
  var atlas:=AtlasTexture.new()
  atlas.atlas=target.get_texture()
  atlas.region=Rect2(Vector2(2,yy),pixels)
  atlas.filter_clip=true
  var image:=TextureRect.new()
  image.name="CachedNativeLabel"
  image.texture=atlas
  image.material=blend
  image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
  image.stretch_mode=TextureRect.STRETCH_SCALE
  image.mouse_filter=Control.MOUSE_FILTER_IGNORE
  var parent:Control=source.get_parent()
  parent.add_child(image)
  parent.move_child(image,source.get_index()+1)
  for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
   image.set_anchor(side,source.get_anchor(side))
   image.set_offset(side,source.get_offset(side))
  image.hide()
  e.copy=copy
  e.image=image
  e.text=source.text
  e.size=source.size
  yy+=int(pixels.y)+4
 _queue_update()

func _queue_update()->void:
 pending=true
 stable_draws=0
 _live()
 for e in entries:
  e.copy.text=e.source.text
  e.text=e.source.text
 target.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 if not RenderingServer.frame_post_draw.is_connected(_on_rendered):
  RenderingServer.frame_post_draw.connect(_on_rendered)
 refresh_count+=1

func _on_rendered()->void:
 if not pending or not is_instance_valid(target):return
 for e in entries:
  if e.source.text!=e.text:
   _queue_update();return
 # Layout commands are deferred by Labels; two completed actual draws
 # ensure the texture contains current content before hiding live text.
 stable_draws+=1
 if stable_draws<2:return
 pending=false
 target.render_target_update_mode=SubViewport.UPDATE_DISABLED
 RenderingServer.frame_post_draw.disconnect(_on_rendered)
 for e in entries:
  e.source.hide()
  e.image.show()
 active=true

func _process(_dt:float)->void:
 if entries.is_empty() or not is_instance_valid(target):return
 if not entries[0].source.get_parent().is_visible_in_tree():return
 if absf(_scale_for_view()-pixel_scale)>.02:
  _rebuild();return
 for e in entries:
  if e.source.size!=e.size:
   _rebuild();return
 for e in entries:
  if e.source.text!=e.text:
   _queue_update();return
