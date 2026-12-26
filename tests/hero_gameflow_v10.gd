extends SceneTree
const Profiles=preload("res://core/class_profiles.gd")
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,description:String)->void:
	print(("CLASS_PASS " if ok else "CLASS_FAIL ")+description)
	if not ok:failures+=1
func frames(n:int)->void:
	for i in range(n):await process_frame
func click(button:Control)->void:
	var pos:=button.get_global_rect().get_center()
	var e:=InputEventMouseButton.new()
	e.position=pos;e.global_position=pos;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=true
	root.push_input(e,true)
	await process_frame
	e=InputEventMouseButton.new()
	e.position=pos;e.global_position=pos;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=false
	root.push_input(e,true)
	await frames(2)
func run()->void:
	var g=load("res://main.tscn").instantiate()
	root.add_child(g);await frames(4)
	var ui=g.ui
	check(not ui.class_modal.visible and g.mode=="menu","No hero selection before New Game")
	var new_game:Button
	for b in ui.menu.find_children("*","Button",true,false):
		if b.text.begins_with("NEW GAME"):new_game=b;break
	await click(new_game)
	check(ui.class_modal.visible and g.mode=="menu" and ui.pending_start,"New Game opens hero selector BEFORE intro")
	await click(ui.class_right)
	check(ui.preview_class=="mage","Right arrow changes class")
	await click(ui.class_left)
	check(ui.preview_class=="swordsman","Left arrow changes class")
	var keys=Profiles.ORDER
	var weapon_nodes=["Sword","ArcaneStaff","KaelLongbow","StoneforgeWarhammer","Sword"]
	for i in range(keys.size()):
		var key:String=keys[i]
		await click(ui.class_options[key])
		await frames(6)
		var prof:Dictionary=Profiles.get_profile(key)
		var actor:Node3D=ui.class_preview.actor
		var bar_count:=0
		for k in ui.class_stat_cells:bar_count+=ui.class_stat_cells[k].size()
		check(ui.preview_class==key and ui.class_title.text==prof.name and ui.class_options[key].button_pressed and bar_count==40 and ui.class_ability.text.contains(str(prof.ability)),"Tab, selected state, 40 stat cells and actual ability: "+key)
		check(is_instance_valid(actor) and actor.has_skeleton() and actor.visual.find_child(weapon_nodes[i],true,false)!=null,"Actual skeletal model and visible class weapon: "+key)
		if DisplayServer.get_name()!="headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://QA/v10/hero-live-"+key+".png")
	await click(ui.class_options["elf"])
	var old_yaw:float=ui.class_preview.orbit_yaw
	var prev:Control=ui.class_preview
	var pointer:=prev.get_global_rect().get_center()
	var e:=InputEventScreenTouch.new();e.index=1;e.position=pointer;e.pressed=true
	prev._gui_input(e)
	var d:=InputEventScreenDrag.new();d.index=1;d.position=pointer+Vector2(95,0);d.relative=Vector2(95,0)
	prev._gui_input(d)
	e=InputEventScreenTouch.new();e.index=1;e.position=pointer;e.pressed=false;prev._gui_input(e)
	check(absf(ui.class_preview.orbit_yaw-old_yaw)>1.0,"Swipe rotates real 3D preview")
	await click(ui.class_begin)
	await frames(4)
	check(g.mode=="intro" and g.current_class=="elf" and not ui.class_modal.visible and g.battle.max_health==90.0 and g.battle.max_mana==90.0 and absf(g.class_agility-1.18)<.001,"Begin starts chosen class and intro with real class stats")
	check(ui.class_preview.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED and ui.class_preview.actor.process_mode==Node.PROCESS_MODE_DISABLED,"Hidden preview no longer renders or animates")
	g.intro.skip();await frames(4)
	check(g.mode=="play" and g.hero.visual.find_child("KaelLongbow",true,false)!=null,"Selected hero and bow persist into gameplay")
	print("CLASS_RESULT ",failures)
	g.queue_free();await frames(1);quit(failures)
