extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 print(("HUD_CACHE72_PASS " if ok else "HUD_CACHE72_FAIL ")+label)
 if not ok:failures+=1
func draws(n:int):
 for i in range(n):
  await process_frame
  RenderingServer.force_draw(false,0.)
  await process_frame
func region()->Image:
 return root.get_texture().get_image().get_region(Rect2i(0,0,340,110))
func difference(a:Image,b:Image)->float:
 if a.get_size()!=b.get_size():return INF
 var sum:=0.0
 for y in a.get_height():
  for x in a.get_width():
   var c:=a.get_pixel(x,y);var d:=b.get_pixel(x,y)
   sum+=(absf(c.r-d.r)+absf(c.g-d.g)+absf(c.b-d.b))/3.
 return sum/float(a.get_width()*a.get_height())*255.
func run():
 if DisplayServer.get_name()=="headless":
  print("HUD_CACHE72_SKIP requires true native renderer");quit();return
 RenderingServer.render_loop_enabled=false
 var panel:=Control.new();root.add_child(panel);panel.size=Vector2(340,110)
 var bg:=ColorRect.new();bg.color=Color(.035,.055,.085);bg.size=panel.size;panel.add_child(bg)
 var theme:=Theme.new();theme.set_color("font_color","Label",Color("#e9dcc0"));theme.set_color("font_shadow_color","Label",Color(0,0,0,.85));theme.set_constant("shadow_offset_x","Label",2);theme.set_constant("shadow_offset_y","Label",2);panel.theme=theme
 var source:=Label.new();panel.add_child(source);source.position=Vector2(15,15);source.size=Vector2(308,65);source.text="III · STORM ASCENT\nSpeak to Mara at the Embered Flagon";source.mouse_filter=Control.MOUSE_FILTER_IGNORE
 source.add_theme_font_size_override("font_size",11);source.add_theme_constant_override("outline_size",2);source.add_theme_color_override("font_outline_color",Color(.015,.015,.018,.8))
 await draws(3)
 var native:=region()
 var cache:=preload("res://ui/static_hud_text_cache_v72.gd").new();root.add_child(cache);cache.setup([source])
 await draws(5)
 check(cache.active and not cache.pending and not source.visible and cache.entries[0].image.is_visible_in_tree(),"Native text hidden only after completed atlas draws")
 var cached:=region()
 var error:=difference(native,cached)
 check(error<1.0,"Native rendered text and cached pixels match: average RGB error below 1/255")
 check(cache.entries[0].copy.get_theme_color("font_color")==source.get_theme_color("font_color") and cache.entries[0].copy.get_theme_constant("shadow_offset_x")==source.get_theme_constant("shadow_offset_x"),"Inherited original color, font and shadow styling are retained")
 check(cache.entries[0].image.mouse_filter==Control.MOUSE_FILTER_IGNORE and cache.entries[0].image.position==source.position and cache.entries[0].image.size==source.size,"Cache retains original layout and cannot intercept touch")
 var refresh:int=cache.refresh_count
 await draws(5)
 check(cache.refresh_count==refresh and cache.target.render_target_update_mode==SubViewport.UPDATE_DISABLED,"Stable labels require no offscreen redraw")
 source.text="OUTER FOREST · LEVEL 1"
 cache._process(0.)
 check(source.visible and not cache.entries[0].image.visible and cache.pending,"Changed text immediately falls back to original native label")
 await draws(5)
 check(cache.active and not source.visible and cache.entries[0].copy.text==source.text,"New text becomes cached only after completed rendering")
 var second:=region()
 cache._live();await draws(2)
 var current_native:=region()
 var error2:=difference(second,current_native)
 check(error2<1.0,"Updated atlas image equals current native label, not stale content")
 cache._queue_update();await draws(5)
 root.size=Vector2i(1280,600)
 await draws(8)
 check(cache.active and not cache.pending and cache.entries[0].image.position==source.position and cache.entries[0].image.size==source.size,"Ultrawide window maintains native layout and active cache")
 var wide_cached:=region()
 cache._live();await draws(3)
 var wide_native:=region()
 var error3:=difference(wide_cached,wide_native)
 check(error3<1.5,"Ultrawide cached label remains visually equivalent to native label")
 print("HUD_CACHE72_METRIC initial_rgb_mae=",error," changed_rgb_mae=",error2," wide_rgb_mae=",error3," wide_scale=",cache.pixel_scale," window=",root.size," refresh=",cache.refresh_count)
 print("HUD_CACHE72_RESULT ",failures)
 quit(failures)
