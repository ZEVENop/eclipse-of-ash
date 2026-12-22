extends CanvasLayer
signal action(name:String)
signal start_game(chill:bool, intro:bool)
signal skip_intro
signal ending(choice:String)

const Mobile=preload("res://ui/mobile_controls.gd")
const KingdomMap=preload("res://ui/kingdom_map.gd")
const DESIGN:=Vector2(960,540)
var root:Control
var menu:Control
var play:Control
var cinema:Control
var ending_view:Control
var controls_layer:Control
var map_modal:Control
var settings_modal:Control
var mini_map:Control
var full_map:Control
var joystick:Control
var title:Label
var sub:Label
var progress:ProgressBar
var chapter:Label
var quest:Label
var distance_text:Label
var health:ProgressBar
var stamina:ProgressBar
var gold:Label
var prompt:Label
var boss:Label
var boss_health:ProgressBar
var ending_title:Label
var ending_body:Label
var quality_label:Label
var music_button:Button
var guard_held:=false
var mode:="menu"
var modal:=""
var ui_theme:Theme
var font_color:=Color("#e9dcc0")
var violet:=Color("#141325")
var bronze:=Color("#b99764")
var action_buttons:Dictionary={}
var block_controls:Array[Control]=[]
var last_nav:=Vector3(INF,INF,INF)
var nav_goal:=Vector3(INF,INF,INF)
var quality:="medium"
var music_enabled:=true

func _ready() -> void:
	root=Control.new()
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ui_theme=Theme.new()
	var flat:=StyleBoxFlat.new()
	flat.bg_color=Color(0.035,0.022,0.075,0.84)
	flat.border_color=bronze
	flat.set_border_width_all(1)
	flat.set_corner_radius_all(5)
	flat.content_margin_left=5
	flat.content_margin_right=5
	flat.content_margin_top=6
	flat.content_margin_bottom=6
	ui_theme.set_stylebox("normal","Button",flat)
	var pressed:=flat.duplicate() as StyleBoxFlat
	pressed.bg_color=Color(0.24,0.14,0.25,0.95)
	pressed.border_color=Color("#efd09a")
	ui_theme.set_stylebox("pressed","Button",pressed)
	ui_theme.set_stylebox("hover","Button",pressed)
	ui_theme.set_color("font_color","Button",font_color)
	ui_theme.set_font_size("font_size","Button",14)
	ui_theme.set_color("font_color","Label",font_color)
	ui_theme.set_color("font_shadow_color","Label",Color(0,0,0,0.85))
	ui_theme.set_constant("shadow_offset_x","Label",2)
	ui_theme.set_constant("shadow_offset_y","Label",2)
	root.theme=ui_theme
	make_menu()
	make_play()
	make_cinema()
	make_ending()
	make_modals()
	switch("menu")

func container(parent:Node=root) -> Control:
	var c:=Control.new()
	parent.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return c

## Design-relative placement plus responsive anchors. The actual landscape
## viewport can stretch/widen; corner controls stay against their safe edge.
func place(n:Control,pos:Vector2,sz:Vector2,hx:float=0.0,vy:float=0.0) -> void:
	var offset:=pos-DESIGN*Vector2(hx,vy)
	n.set_anchor(SIDE_LEFT,hx)
	n.set_anchor(SIDE_RIGHT,hx)
	n.set_anchor(SIDE_TOP,vy)
	n.set_anchor(SIDE_BOTTOM,vy)
	n.offset_left=offset.x
	n.offset_top=offset.y
	n.offset_right=offset.x+sz.x
	n.offset_bottom=offset.y+sz.y

func panel(parent:Node,color:Color,pos:Vector2,sz:Vector2,hx:float=0.0,vy:float=0.0) -> ColorRect:
	var r:=ColorRect.new()
	parent.add_child(r)
	place(r,pos,sz,hx,vy)
	r.color=color
	r.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return r

func label(parent:Node,value:String,pos:Vector2,sz:Vector2,font_size:int=16,align:int=HORIZONTAL_ALIGNMENT_LEFT,hx:float=0.0,vy:float=0.0) -> Label:
	var l:=Label.new()
	parent.add_child(l)
	l.text=value
	l.horizontal_alignment=align
	l.add_theme_font_size_override("font_size",font_size)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	l.clip_text=true
	place(l,pos,sz,hx,vy)
	return l

func button(parent:Node,value:String,pos:Vector2,sz:Vector2,method:Callable,hx:float=0.0,vy:float=0.0) -> Button:
	var b:=Button.new()
	parent.add_child(b)
	b.text=value
	b.focus_mode=Control.FOCUS_NONE
	place(b,pos,sz,hx,vy)
	b.pressed.connect(method)
	return b

func bar(parent:Node,pos:Vector2,sz:Vector2,col:Color,hx:float=0.0,vy:float=0.0) -> ProgressBar:
	var p:=ProgressBar.new()
	parent.add_child(p)
	p.show_percentage=false
	p.add_theme_font_size_override("font_size",1)
	p.value=100
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var bg:=StyleBoxFlat.new()
	bg.bg_color=Color(0.04,0.02,0.08,0.7)
	bg.border_color=Color("#78634c")
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(3)
	var fill:=StyleBoxFlat.new()
	fill.bg_color=col
	fill.set_corner_radius_all(3)
	p.add_theme_stylebox_override("background",bg)
	p.add_theme_stylebox_override("fill",fill)
	place(p,pos,sz,hx,vy)
	return p

func make_menu() -> void:
	menu=container()
	var backdrop:=panel(menu,Color(0.012,0.012,0.035,0.53),Vector2.ZERO,DESIGN)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label(menu,"A  S U R R E A L  D A R K  F A N T A S Y",Vector2(100,65),Vector2(760,30),17,HORIZONTAL_ALIGNMENT_CENTER,0.5,0.5)
	var big:=label(menu,"E C L I P S E   B L A D E",Vector2(100,103),Vector2(760,82),48,HORIZONTAL_ALIGNMENT_CENTER,0.5,0.5)
	big.add_theme_color_override("font_color",Color("#f1d5a4"))
	label(menu,"Beneath the Watching Sun, nothing dies cleanly.",Vector2(100,194),Vector2(760,35),19,HORIZONTAL_ALIGNMENT_CENTER,0.5,0.5)
	button(menu,"NEW GAME  ·  THE BETRAYAL",Vector2(330,245),Vector2(300,44),func():start_game.emit(false,true),0.5,0.5)
	button(menu,"MISSION  ·  ENTER THORNWICK",Vector2(330,297),Vector2(300,42),func():start_game.emit(false,false),0.5,0.5)
	button(menu,"CHILL  ·  WALK THE FORGOTTEN REALM",Vector2(330,347),Vector2(300,42),func():start_game.emit(true,false),0.5,0.5)
	button(menu,"SETTINGS",Vector2(390,398),Vector2(180,36),func():open_overlay("settings"),0.5,0.5)
	label(menu,"ECLIPSE BLADE   ·   GODOT 4 / BLENDER",Vector2(210,486),Vector2(540,28),13,HORIZONTAL_ALIGNMENT_CENTER,0.5,1.0)

func add_action(name:String,caption:String,pos:Vector2,diameter:float,fs:int=11,secondary:String="") -> Control:
	var b:=Mobile.RoundAction.new()
	b.key_name=name
	b.caption=caption
	b.secondary=secondary
	b.font_size=fs
	controls_layer.add_child(b)
	place(b,pos,Vector2(diameter,diameter),1.0,1.0)
	action_buttons[name]=b
	block_controls.append(b)
	if name=="guard":
		b.held_changed.connect(func(down:bool):
			guard_held=down
			if down:action.emit("guard")
			else:action.emit("guard_release")
		)
	else:
		b.activated.connect(func():action.emit(name))
	return b

func make_play() -> void:
	play=container()
	# Compact corner panel, leaving the world and camera visible.
	panel(play,Color(0.013,0.012,0.04,0.66),Vector2(10,10),Vector2(390,98))
	chapter=label(play,"",Vector2(20,15),Vector2(373,25),17)
	chapter.add_theme_color_override("font_color",Color("#f0ca90"))
	quest=label(play,"",Vector2(20,40),Vector2(370,34),12)
	quest.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	label(play,"HP",Vector2(20,77),Vector2(27,20),11)
	health=bar(play,Vector2(48,81),Vector2(125,7),Color("#b74352"))
	label(play,"STA",Vector2(187,77),Vector2(29,20),11)
	stamina=bar(play,Vector2(218,81),Vector2(145,7),Color("#9bbf7b"))
	distance_text=label(play,"",Vector2(20,111),Vector2(390,25),12)
	distance_text.add_theme_color_override("font_color",Color("#fff080"))
	gold=label(play,"◈ 0",Vector2(732,9),Vector2(105,26),18,HORIZONTAL_ALIGNMENT_RIGHT,1.0,0.0)
	var pause_button:=button(play,"Ⅱ",Vector2(844,10),Vector2(45,35),toggle_pause,1.0,0.0)
	var sound_button:=button(play,"♪",Vector2(898,10),Vector2(48,35),func():action.emit("sound"),1.0,0.0)
	block_controls.append(pause_button)
	block_controls.append(sound_button)
	mini_map=KingdomMap.new()
	mini_map.compact=true
	play.add_child(mini_map)
	place(mini_map,Vector2(806,53),Vector2(138,138),1.0,0.0)
	var map_button:=button(play,"KINGDOM MAP",Vector2(812,191),Vector2(125,28),func():open_overlay("map"),1.0,0.0)
	map_button.add_theme_font_size_override("font_size",11)
	block_controls.append(map_button)
	# The map itself is also a protected control region, not an orbit gesture.
	block_controls.append(mini_map)
	boss=label(play,"",Vector2(270,125),Vector2(420,22),13,HORIZONTAL_ALIGNMENT_CENTER,0.5,0.0)
	boss_health=bar(play,Vector2(328,148),Vector2(304,7),Color("#b55d90"),0.5,0.0)
	prompt=label(play,"",Vector2(198,322),Vector2(564,44),16,HORIZONTAL_ALIGNMENT_CENTER,0.5,1.0)
	prompt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	controls_layer=container(play)
	joystick=Mobile.Thumbstick.new()
	controls_layer.add_child(joystick)
	place(joystick,Vector2(13,338),Vector2(178,186),0.0,1.0)
	block_controls.append(joystick)
	# Three skills above the main attack cluster, intentionally routed as
	# separate gameplay action names for skill cooldown/runic unlock hooks.
	add_action("skill1","I",Vector2(683,278),52,17,"SKILL")
	add_action("skill2","II",Vector2(746,278),52,17,"SKILL")
	add_action("skill3","III",Vector2(809,278),52,17,"SKILL")
	add_action("guard","GUARD",Vector2(877,280),62,11)
	add_action("bolt","BOLT",Vector2(650,350),53,11)
	add_action("cannon","CANNON",Vector2(711,350),57,10)
	add_action("heavy","HEAVY",Vector2(781,342),68,12)
	add_action("strike","ATTACK",Vector2(857,349),91,14)
	add_action("roll","DODGE",Vector2(786,415),64,12)
	add_action("jump","JUMP",Vector2(881,450),65,13)
	add_action("sheathe","SHEATHE",Vector2(618,483),47,9)
	add_action("mount","MOUNT",Vector2(671,483),47,10)
	add_action("talk","TALK",Vector2(724,483),47,10)
	add_action("lock","LOCK",Vector2(777,483),47,10)
	add_action("view","FPP",Vector2(830,483),47,10)
	# No desktop keyboard banner on mobile; the unobstructed center belongs
	# to the camera and player rather than redundant instructions.

func make_cinema() -> void:
	cinema=container()
	var top:=panel(cinema,Color(0.006,0.004,0.015,1),Vector2(0,0),Vector2(960,58))
	top.set_anchor(SIDE_RIGHT,1.0);top.offset_right=0
	var bottom:=panel(cinema,Color(0.006,0.004,0.015,1),Vector2(0,450),Vector2(960,90),0,1)
	bottom.set_anchor(SIDE_RIGHT,1.0);bottom.offset_right=0
	title=label(cinema,"",Vector2(190,14),Vector2(580,30),25,HORIZONTAL_ALIGNMENT_CENTER,0.5,0.0)
	sub=label(cinema,"",Vector2(35,465),Vector2(890,48),19,HORIZONTAL_ALIGNMENT_CENTER,0.5,1.0)
	sub.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	progress=bar(cinema,Vector2(90,528),Vector2(780,3),bronze,0.5,1.0)
	button(cinema,"SKIP INTRO",Vector2(810,11),Vector2(135,36),func():skip_intro.emit(),1.0,0.0)

func make_ending() -> void:
	ending_view=container()
	var backdrop:=panel(ending_view,Color(0.012,0.01,0.03,0.78),Vector2.ZERO,DESIGN)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ending_title=label(ending_view,"",Vector2(100,118),Vector2(760,56),34,HORIZONTAL_ALIGNMENT_CENTER,0.5,0.5)
	ending_body=label(ending_view,"",Vector2(130,186),Vector2(700,65),20,HORIZONTAL_ALIGNMENT_CENTER,0.5,0.5)
	ending_body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	button(ending_view,"SHATTER THE WATCHING SUN",Vector2(330,270),Vector2(300,48),func():ending.emit("freedom"),0.5,0.5)
	button(ending_view,"CLAIM THE IRON THRONE",Vector2(330,330),Vector2(300,48),func():ending.emit("throne"),0.5,0.5)
	button(ending_view,"RETURN TO TITLE",Vector2(330,413),Vector2(300,48),func():get_tree().reload_current_scene(),0.5,0.5)

func modal_back(parent:Control) -> void:
	var shade:=panel(parent,Color(0.008,0.006,0.022,0.8),Vector2.ZERO,DESIGN)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter=Control.MOUSE_FILTER_STOP

func make_modals() -> void:
	map_modal=container()
	modal_back(map_modal)
	full_map=KingdomMap.new()
	full_map.compact=false
	map_modal.add_child(full_map)
	place(full_map,Vector2(172,76),Vector2(616,405),0.5,0.5)
	label(map_modal,"THE FORGOTTEN KINGDOM",Vector2(230,28),Vector2(500,40),25,HORIZONTAL_ALIGNMENT_CENTER,0.5,0.5)
	label(map_modal,"YELLOW · ACTIVE ROUTE     CYAN · YOU     GOLD · OBJECTIVE",Vector2(230,492),Vector2(500,25),11,HORIZONTAL_ALIGNMENT_CENTER,0.5,0.5)
	button(map_modal,"CLOSE MAP",Vector2(800,32),Vector2(130,36),close_overlay,1.0,0.0)
	settings_modal=container()
	modal_back(settings_modal)
	panel(settings_modal,Color(0.06,0.047,0.102,0.94),Vector2(277,92),Vector2(406,366),0.5,0.5)
	label(settings_modal,"PAUSE  ·  SETTINGS",Vector2(293,112),Vector2(375,40),24,HORIZONTAL_ALIGNMENT_CENTER,0.5,0.5)
	quality_label=label(settings_modal,"GRAPHICS  ·  MEDIUM",Vector2(297,172),Vector2(366,26),14,HORIZONTAL_ALIGNMENT_CENTER,0.5,0.5)
	for opt in ["low","medium","high"]:
		var index:int=["low","medium","high"].find(opt)
		button(settings_modal,opt.to_upper(),Vector2(307+index*118,208),Vector2(110,40),func():select_quality(opt),0.5,0.5)
	music_button=button(settings_modal,"BGM  ·  ON",Vector2(317,270),Vector2(326,42),toggle_music,0.5,0.5)
	button(settings_modal,"KINGDOM MAP",Vector2(317,322),Vector2(326,42),func():open_overlay("map"),0.5,0.5)
	button(settings_modal,"RESUME / CLOSE",Vector2(317,384),Vector2(326,43),close_overlay,0.5,0.5)
	map_modal.hide()
	settings_modal.hide()

func select_quality(level:String) -> void:
	quality=level
	quality_label.text="GRAPHICS  ·  "+quality.to_upper()
	action.emit("quality_"+quality)

func toggle_music() -> void:
	music_enabled=not music_enabled
	music_button.text="BGM  ·  "+("ON" if music_enabled else "OFF")
	action.emit("music")

func toggle_pause() -> void:
	if modal=="settings":close_overlay()
	else:open_overlay("settings")

func open_overlay(kind:String) -> void:
	if mode!="menu" and mode!="play":return
	if kind=="map" and mode=="menu":return
	modal=kind
	map_modal.visible=kind=="map"
	settings_modal.visible=kind=="settings"
	controls_layer.hide()
	joystick.reset()
	guard_held=false

func close_overlay() -> void:
	modal=""
	if is_instance_valid(map_modal):map_modal.hide()
	if is_instance_valid(settings_modal):settings_modal.hide()
	if is_instance_valid(controls_layer):controls_layer.visible=mode=="play"

func overlay_open() -> bool:
	return not modal.is_empty()

func ui_blocks_input(position:Vector2) -> bool:
	if overlay_open():return true
	if mode!="play":return true
	for node in block_controls:
		if is_instance_valid(node) and node.is_visible_in_tree() and node.get_global_rect().has_point(position):return true
	return false

func finish(dead:bool,choice:String="") -> void:
	switch("ending")
	ending_title.text="FALLEN IN ASH" if dead else ("THE FINAL CHOICE" if choice.is_empty() else ("FREEDOM IN ASH" if choice=="freedom" else "THE LORD OF NIGHT"))
	ending_body.text="The eclipse remembers. Rise again." if dead else ("The Hollow Regent has fallen. Choose the fate of the kingdom." if choice.is_empty() else ("The watching sky is silent. Dawn belongs to the living." if choice=="freedom" else "The crown of darkness is yours. Another eclipse begins."))
	for n in ending_view.get_children():
		if n is Button and n.text!="RETURN TO TITLE":n.visible=not dead and choice.is_empty()

func switch(m:String) -> void:
	mode=m
	menu.visible=m=="menu"
	play.visible=m=="play"
	cinema.visible=m=="intro"
	ending_view.visible=m=="ending"
	close_overlay()
	joystick.reset()
	guard_held=false

func cinematic(t:String,s:String,seconds:float) -> void:
	title.text=t
	sub.text=s
	progress.value=seconds/75.0*100.0

func move_axis() -> Vector2:
	if mode!="play" or overlay_open():return Vector2.ZERO
	return joystick.axis

func sprint_active() -> bool:
	return mode=="play" and not overlay_open() and joystick.sprinting()

func set_skill_state(name:String,remaining_fraction:float) -> void:
	if action_buttons.has(name):action_buttons[name].set_cooldown(remaining_fraction)

func set_locked(value:bool) -> void:
	if action_buttons.has("lock"):action_buttons["lock"].set_selected(value)

func set_navigation(hero:Vector3,goal:Vector3,realm:Node,heading:float=0.0) -> void:
	if not is_instance_valid(mini_map):return
	if last_nav.distance_to(hero)>0.2 or nav_goal.distance_to(goal)>0.2 or mini_map.route.is_empty():
		last_nav=hero
		nav_goal=goal
		mini_map.set_route(hero,goal,realm)
		full_map.set_route(hero,goal,realm)
		var d:float=Vector2(hero.x,hero.z).distance_to(Vector2(goal.x,goal.z))
		distance_text.text="◆  OBJECTIVE  ·  %d m" % roundi(d)
	mini_map.heading=heading
	full_map.heading=heading

func refresh(c,b,text:String) -> void:
	var zone=c.get("zone_title")
	chapter.text=str(zone) if zone is String and not str(zone).is_empty() else c.NAMES[c.act]
	quest.text=c.goal()
	health.value=b.health
	stamina.value=b.stamina
	gold.text="◈  %d" % b.coins
	prompt.text=text
	var enemy=b.nearest(7)
	boss.visible=enemy!=null and enemy.kind in ["fiend","warden","regent"]
	boss_health.visible=boss.visible
	if boss.visible:
		boss.text={"fiend":"THE UMBRAL HELIAC","warden":"HOLLOW SAGE","regent":"THE FALLEN FALCON"}.get(enemy.kind,"")
		boss_health.value=enemy.health/enemy.max_health*100.0
