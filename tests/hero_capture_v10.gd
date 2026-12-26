extends SceneTree
var failures:=0
var count:=0
func _initialize()->void:call_deferred("run")
func frames(n:int)->void:
	for i in range(n):await process_frame
func test(ok:bool,msg:String)->void:
	print(("HERO_PASS " if ok else "HERO_FAIL ")+msg)
	if not ok:failures+=1
func run()->void:
	var ui=load("res://ui/hud.gd").new()
	root.add_child(ui)
	await frames(4)
	ui.request_start(false,true);await frames(20)
	var preview=ui.class_preview
	test(root.disable_3d and preview.selector_active,"World-root 3D rendering disabled while separate 3D hero stage runs")
	var keys=["swordsman","mage","elf","dwarf","monster"]
	var weapons=["SheathedSword","ArcaneStaff","KaelLongbow","StoneforgeWarhammer","SheathedSword"]
	for i in range(keys.size()):
		var key:String=keys[i]
		ui.preview_selected_class(key)
		await frames(2)
		test(is_instance_valid(preview.actor) and preview.actor.has_skeleton() and preview.actor.visual.find_child(weapons[i],true,false)!=null,"Same real skeletal model and proper weapon: "+key)
		test(preview.actor.animation.get_animation_list().size()<=2,"Selector-only animation pack: "+key)
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://QA/v10/hero-final-"+key+".png")
		var shown=0
		for a in preview.cache.values():
			if a.visible and a.process_mode!=Node.PROCESS_MODE_DISABLED:shown+=1
		test(shown==1,"Exactly one active hero; cached peers do not animate")
		if i==0 or i==4:
			test(preview.actor.visual.find_child("HeroTemperedCuirass",true,false)!=null and preview.actor.visual.find_child("HeroTemperedShoulderL",true,false)!=null,"Forged chest and arm silhouette expanded on "+key)
		# Swipe to turn physically visible model. Then leave time for auto-rotation.
		var pointer:Vector2=preview.get_global_rect().get_center()
		var e:=InputEventScreenTouch.new();e.index=0;e.position=pointer;e.pressed=true;preview._gui_input(e)
		for step in range(22):
			var d:=InputEventScreenDrag.new();d.index=0;d.position=pointer+Vector2(step*8,0);d.relative=Vector2(8,0)
			preview._gui_input(d)
			await process_frame
		e=InputEventScreenTouch.new();e.index=0;e.position=pointer+Vector2(176,0);e.pressed=false;preview._gui_input(e)
		await frames(38)
	test(preview.cache.size()==5 and preview.built_count==5,"Five distinct cached instances, not repeated scene rebuilds")
	var times:=PackedInt32Array()
	for i in range(20):
		ui.preview_selected_class(keys[i%5]);times.append(preview.last_switch_usec)
		await process_frame
	times.sort()
	print("HERO_SWITCH_CACHED median_us=%d max_us=%d hits=%d"%[times[times.size()/2],times[-1],preview.cache_hits])
	test(preview.cache_hits>=20,"Every repeated class switch reused cached instances")
	ui.close_overlay();await frames(2)
	test(not root.disable_3d and preview.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED and preview.actor.process_mode==Node.PROCESS_MODE_DISABLED,"Main world restored; hidden 3D preview no render/animation")
	print("HERO_RESULT ",failures)
	quit(failures)
