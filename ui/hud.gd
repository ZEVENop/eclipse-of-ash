extends CanvasLayer
signal action(name: String)
signal start_game(chill: bool, intro: bool)
signal skip_intro
signal ending(choice: String)
signal waypoint_changed(position: Vector3, enabled: bool)

const Mobile = preload("res://ui/mobile_controls.gd")
const KingdomMap = preload("res://ui/kingdom_map.gd")
const MerchantPanel = preload("res://ui/merchant_panel.gd")
const ClassPreview = preload("res://ui/class_preview.gd")
const ClassProfiles = preload("res://core/class_profiles.gd")
const CheckpointSlots = preload("res://core/checkpoint_slots.gd")
const SELECTOR_SERIF=preload("res://assets/maps/atlas_serif.ttf")
const DESIGN: = Vector2(960, 540)
var root: Control
var menu: Control
var play: Control
var cinema: Control
var ending_view: Control
var controls_layer: Control
var static_text_cache:Node
var map_modal: Control
var settings_modal: Control
var class_modal: Control
var merchant_modal: Control
var class_label: Label
var nearby_enemy_label: Label
var target_health:ProgressBar
var target_back:TextureRect
var class_button: Button
var continue_button: Button
var chill_continue_button:Button
var class_preview: SubViewportContainer
var class_preview_label: Label
var class_title: Label
var class_description: Label
var class_weapon: Label
var class_ability: Label
var class_stat_cells: Dictionary = {}
var class_stat_values: Dictionary = {}
var class_counter: Label
var class_left: Button
var class_right: Button
var class_options: Dictionary = {}
var preview_class: = "swordsman"
var pending_start: = false
var pending_chill: = false
var pending_intro: = true
var pending_guided_story:bool=false
var pending_simple_knight:bool=false
var pending_survival: = false
var survival_continue_button: Button
var class_begin: Button
var class_mode_label: Label
var destination_buttons: Dictionary = {}
var map_destination_label: Label
var map_title_label: Label
var story_journal_panel:ColorRect
var story_journal_objective:Label
var story_journal_lore:Label
var story_journal_witnesses:Label
var story_journal_state:Dictionary={}
var story_journal_enabled:=false
var story_memories:Array[Dictionary]=[]
var story_memories_open:=false
var story_memory_index:=0
var story_memory_button:Button
var story_memory_panel:ColorRect
var story_memory_number:Label
var story_memory_title:Label
var story_memory_body:Label
var story_memory_prev:Button
var story_memory_next:Button
var story_memory_touch_index:=-1
var story_memory_touch_button:Button
var story_memory_touch_start:=Vector2.ZERO
var story_memory_dragged:=false
var story_memory_emulated:=false
var selected_destination: = ""
var creator_warp_button: Button
var creator_warp_target: = Vector3.ZERO
const DESTINATIONS: = ["Thornwick", "Embermere", "Moonwillow", "Gloamreach", "Ironhollow", "Royal Palace"]
var map_zoom_button: Button
var waypoint_button: Button
var mana: ProgressBar
var tavern_near: = false
var selected_class: = "swordsman"
var custom_waypoint: = Vector3.ZERO
var waypoint_enabled: = false
var last_realm: Node
var mini_map: Control
var full_map: Control
var joystick: Control
var joystick_size_button: Button
var joystick_size_index: int = 1
const STICK_NAMES: = ["COMPACT", "NORMAL", "LARGE"]
const STICK_SCALES: = [1.0, 1.12, 1.24]
var title: Label
var sub: Label
var progress: ProgressBar
var chapter: Label
var quest: Label
var distance_text: Label
var hp_value: Label
var sta_value: Label
var mp_value: Label
var health: ProgressBar
var stamina: ProgressBar
var gold: Label
var clock_label: Label
var progress_level_label: Label
var prompt: Label
var boss: Label
var boss_health: ProgressBar
var boss_trail: ProgressBar
var boss_phase_label: Label
var boss_chrome: ColorRect
var boss_target_id: int = 0
var boss_hold: float = 0.0
var aim_crosshair: Control
var aimed: = false
var ending_title: Label
var ending_body: Label
var ending_covenant_button:Button
var ending_witness_button:Button
var ending_explore_button:Button
var ending_return_button:Button
var quality_label: Label
var music_button: Button
var creator_mode: = false
var creator_one_hit: = false
var creator_toggle: Button
var settings_backplate: ColorRect
var settings_resume: Button
var source_button: Button
var guard_held: = false
var skill_three_press_ms: int = 0
var mode: = "menu"
var modal: = ""
var ui_theme: Theme
var font_color: = Color("#e9dcc0")
var violet: = Color("#141325")
var bronze: = Color("#b99764")
var action_buttons: Dictionary = {}
var block_controls: Array[Control] = []
var last_nav: = Vector3(INF, INF, INF)
var nav_goal: = Vector3(INF, INF, INF)
var quality: = "medium"
var measured_play_fps: = 0
# Cache derived strings only. Every actual gameplay value is observed on
# the same original HUD update and controls change immediately.
var cached_goal_input:=""
var cached_goal_text:=""
var cached_flask_count:int=-1
var cached_flask_text:=""
var cached_crew_count:int=-1
var cached_crew_text:=""

var measure_clock: = 0.0
var music_enabled: = true
var near_interaction: = false
var indoors_context: = false
var rest_context: = false
var arm_open: = false
var power_open: = false
var action_menu_back: Panel
var action_menu_title: Label
var creator_panel_open := false
const MAIN_ACTIONS := ["strike", "guard", "roll", "jump", "arm_menu"]
const QUICK_ACTIONS := ["mount","view"]
var torch_available:=false
const GEAR_ACTIONS := ["flask", "sprint_lock", "crew", "lock", "sheathe", "heavy", "bolt", "cannon"]
const POWER_ACTIONS := ["skill1", "skill2", "skill3", "ultimate"]


var responsive_items: Dictionary = {}
var fullscreen_items: Array[Control] = []
var fullwidth_items: Array[Control] = []

func _ready() -> void :
	root = Control.new()
	add_child(root)
	fill_screen(root)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_theme = Theme.new()
	var flat: = StyleBoxFlat.new()
	flat.bg_color = Color(0.035, 0.022, 0.075, 0.84)
	flat.border_color = bronze
	flat.set_border_width_all(1)
	flat.set_corner_radius_all(5)
	flat.content_margin_left = 5
	flat.content_margin_right = 5
	flat.content_margin_top = 6
	flat.content_margin_bottom = 6
	ui_theme.set_stylebox("normal", "Button", flat)
	var pressed: = flat.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.24, 0.14, 0.25, 0.95)
	pressed.border_color = Color("#efd09a")
	ui_theme.set_stylebox("pressed", "Button", pressed)
	ui_theme.set_stylebox("hover", "Button", pressed)
	ui_theme.set_color("font_color", "Button", font_color)
	ui_theme.set_font_size("font_size", "Button", 14)
	ui_theme.set_color("font_color", "Label", font_color)
	ui_theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.85))
	ui_theme.set_constant("shadow_offset_x", "Label", 2)
	ui_theme.set_constant("shadow_offset_y", "Label", 2)
	root.theme = ui_theme
	var stick_config: = ConfigFile.new()
	if stick_config.load("user://ui_controls.cfg") == OK:
		joystick_size_index = clampi(int(stick_config.get_value("controls", "joystick_size", 1)), 0, 2)
	make_menu()
	make_play()
	make_cinema()
	make_ending()
	make_modals()
	switch("menu")
	get_viewport().size_changed.connect(_viewport_resized)
	call_deferred("_reflow_layout")

func container(parent: Node = root) -> Control:
	var c: = Control.new()
	parent.add_child(c)
	fill_screen(c)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c



func place(n: Control, pos: Vector2, sz: Vector2, hx: float = 0.0, vy: float = 0.0) -> void :
	responsive_items[n] = [pos, sz, hx, vy]
	_apply_place(n, pos, sz, hx, vy)

func _apply_place(n: Control, pos: Vector2, sz: Vector2, hx: float, vy: float) -> void :
	var offset: = pos - DESIGN * Vector2(hx, vy)
	n.set_anchor(SIDE_LEFT, hx)
	n.set_anchor(SIDE_RIGHT, hx)
	n.set_anchor(SIDE_TOP, vy)
	n.set_anchor(SIDE_BOTTOM, vy)
	n.offset_left = offset.x
	n.offset_top = offset.y
	n.offset_right = offset.x + sz.x
	n.offset_bottom = offset.y + sz.y

func fill_screen(n: Control) -> void :
	responsive_items.erase(n)
	if not fullscreen_items.has(n): fullscreen_items.append(n)
	n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func fill_width(n: Control) -> void :
	responsive_items.erase(n)
	if not fullwidth_items.has(n): fullwidth_items.append(n)
	n.set_anchor(SIDE_LEFT, 0.0)
	n.set_anchor(SIDE_RIGHT, 1.0)
	n.offset_left = 0.0
	n.offset_right = 0.0

func _viewport_resized() -> void :


	call_deferred("_reflow_layout")

func _reflow_layout() -> void :
	for n in fullscreen_items:
		if is_instance_valid(n): n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for n in fullwidth_items:
		if is_instance_valid(n):
			n.set_anchor(SIDE_LEFT, 0.0)
			n.set_anchor(SIDE_RIGHT, 1.0)
			n.offset_left = 0.0
			n.offset_right = 0.0
	for node in responsive_items:
		if not is_instance_valid(node): continue
		var data: Array = responsive_items[node]
		_apply_place(node, data[0], data[1], data[2], data[3])

func panel(parent: Node, color: Color, pos: Vector2, sz: Vector2, hx: float = 0.0, vy: float = 0.0) -> ColorRect:
	var r: = ColorRect.new()
	parent.add_child(r)
	place(r, pos, sz, hx, vy)
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func label(parent: Node, value: String, pos: Vector2, sz: Vector2, font_size: int = 16, align: int = HORIZONTAL_ALIGNMENT_LEFT, hx: float = 0.0, vy: float = 0.0) -> Label:
	var l: = Label.new()
	parent.add_child(l)
	l.text = value
	l.horizontal_alignment = align
	l.add_theme_font_size_override("font_size", font_size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = true
	place(l, pos, sz, hx, vy)
	return l

func button(parent: Node, value: String, pos: Vector2, sz: Vector2, method: Callable, hx: float = 0.0, vy: float = 0.0) -> Button:
	var b: = Button.new()
	parent.add_child(b)
	b.text = value
	b.focus_mode = Control.FOCUS_NONE
	place(b, pos, sz, hx, vy)
	b.pressed.connect(method)
	if parent==play and value=="BAG":_style_play_button(b,"bag")
	return b

func bar(parent: Node, pos: Vector2, sz: Vector2, col: Color, hx: float = 0.0, vy: float = 0.0) -> ProgressBar:
	var p: = ProgressBar.new()
	parent.add_child(p)
	p.show_percentage = false
	p.add_theme_font_size_override("font_size", 1)
	p.value = 100
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg: = StyleBoxFlat.new()
	bg.bg_color = Color(0.04, 0.02, 0.08, 0.7)
	bg.border_color = Color("#78634c")
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(3)
	var fill: = StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(3)
	p.add_theme_stylebox_override("background", bg)
	p.add_theme_stylebox_override("fill", fill)
	place(p, pos, sz, hx, vy)
	return p

func make_menu() -> void :
	menu = container()
	var backdrop: = panel(menu, Color(.013,.015,.018,.59), Vector2.ZERO, DESIGN)
	fill_screen(backdrop)
	label(menu, "A DARK FANTASY RPG", Vector2(100, 43), Vector2(760, 30), 15, HORIZONTAL_ALIGNMENT_CENTER, 0.5, 0.5)
	var big: = label(menu, "ECLIPSE BLADE", Vector2(100, 83), Vector2(760, 82), 48, HORIZONTAL_ALIGNMENT_CENTER, 0.5, 0.5)
	big.add_theme_color_override("font_color",Color("#e6d4b4"))
	big.add_theme_font_override("font",SELECTOR_SERIF)
	panel(menu,Color("#78674c"),Vector2(190,164),Vector2(580,1),.5,.5)
	label(menu, "THE DEBT OF HEAVEN", Vector2(100, 167), Vector2(760, 35), 19, HORIZONTAL_ALIGNMENT_CENTER, 0.5, 0.5)
	button(menu, "NEW GAME  ·  STORY MISSION", Vector2(185, 218), Vector2(290, 39), func(): request_start(false, false, false, true), 0.5, 0.5)
	continue_button = button(menu, "CONTINUE  ·  LAST CHECKPOINT", Vector2(185, 263), Vector2(290, 39), func(): action.emit("continue"), 0.5, 0.5)
	var outbreak: = button(menu, "SURVIVAL  ·  ZOMBIE OUTBREAK", Vector2(485, 218), Vector2(290, 39), func(): request_start(false, true, true), 0.5, 0.5)
	outbreak.add_theme_color_override("font_color", Color("#b0e6ae"))
	survival_continue_button = button(menu, "CONTINUE  ·  SURVIVAL", Vector2(485, 263), Vector2(290, 39), func(): action.emit("survival_continue"), 0.5, 0.5)
	button(menu, "OPEN WORLD  ·  ORIGINAL QUESTS", Vector2(330, 314), Vector2(300, 39), func(): request_start(false, false), 0.5, 0.5)
	button(menu, "CHILL  ·  WALK THE FORGOTTEN REALM", Vector2(185, 359), Vector2(290, 39), func(): request_start(true, false), 0.5, 0.5)
	chill_continue_button=button(menu, "CONTINUE  ·  CHILL", Vector2(485,359), Vector2(290,39), func(): action.emit("chill_continue"), .5,.5)
	_refresh_continue()
	button(menu, "SETTINGS", Vector2(390, 403), Vector2(180, 34), func(): open_overlay("settings"), 0.5, 0.5)
	# Required attribution for the licensed revised Knight mount geometry.
	var art_credit:=label(menu,"Horse anatomy: b2przemo · CC BY 3.0 · modified",Vector2(120,445),Vector2(720,19),13,HORIZONTAL_ALIGNMENT_CENTER,.5,.5)
	art_credit.add_theme_color_override("font_color",Color("#ae9e85"))
	var art_source:=label(menu,"blendswap.com/blends/view/76528 · creativecommons.org/licenses/by/3.0",Vector2(65,463),Vector2(830,18),11,HORIZONTAL_ALIGNMENT_CENTER,.5,.5)
	art_source.add_theme_color_override("font_color",Color("#a99779"))
	var footer:=label(menu,"A realm forsaken. A choice remains.",Vector2(210,487),Vector2(540,28),13,HORIZONTAL_ALIGNMENT_CENTER,.5,1.0)
	footer.add_theme_color_override("font_color",Color("#a99779"))
	for n in menu.find_children("*","Button",true,false):
		n.add_theme_stylebox_override("normal",_selector_button_style(Color(.055,.054,.051,.88),Color("#8f7a59")))
		n.add_theme_stylebox_override("hover",_selector_button_style(Color("#42392b"),Color("#d2b78a")))
		n.add_theme_stylebox_override("pressed",_selector_button_style(Color("#584530"),Color("#e9c99b"),2))

func add_action(name: String, caption: String, pos: Vector2, diameter: float, fs: int = 11, secondary: String = "", anchor_y: float = 1.0, utility: bool = false, anchor_x: float = 1.0) -> Control:
	var b: = Mobile.RoundAction.new()
	b.key_name = name
	b.caption = caption
	b.secondary = secondary
	b.font_size = fs
	b.utility = utility
	b.hit_allowed = _mobile_hit_allowed
	controls_layer.add_child(b)
	place(b, pos, Vector2(diameter, diameter), anchor_x, anchor_y)
	action_buttons[name] = b
	block_controls.append(b)
	b.cancelled.connect(func():
		if name=="strike":action.emit("aim_cancel")
		elif name=="guard":guard_held=false;action.emit("guard_release")
		elif name=="skill3":skill_three_press_ms=0
	)
	if name == "guard":
		b.held_changed.connect( func(down: bool):
			guard_held = down
			if down: action.emit("guard")
			else: action.emit("guard_release")
		)
	elif name == "strike":
		b.held_changed.connect( func(down: bool):
			if down:
				action.emit("aim_start")
				if selected_class in ["swordsman", "dwarf"]: action.emit("strike")
			else: action.emit("aim_release")
		)
	elif name == "skill3":
		b.held_changed.connect( func(down: bool):
			if down: skill_three_press_ms = Time.get_ticks_msec()
			elif mode == "play" and modal.is_empty() and power_open and skill_three_press_ms > 0:
				action.emit("ultimate" if Time.get_ticks_msec() - skill_three_press_ms >= 650 else "skill3")
				skill_three_press_ms = 0
				set_power_menu(false)
		)
	elif name == "power_menu":
		b.activated.connect(func():
			if power_open: set_arm_menu(true)
			else: set_power_menu(true)
		)
	elif name in ["skill1", "skill2"]:
		b.activated.connect( func():
			action.emit(name)
			set_power_menu(false)
		)
	elif name == "arm_menu":
		b.activated.connect(toggle_arm_menu)
	elif name == "mount":
		b.activated.connect(func(): action.emit("mount");set_arm_menu(false))
	elif name == "sprint_lock":
		b.activated.connect( func():
			joystick.toggle_lock()
			_sync_sprint_lock()
			set_arm_menu(false)
		)
	elif name in ["crew", "hero_party", "lock", "sheathe", "heavy", "bolt", "cannon", "flask", "view", "torch"]:
		b.activated.connect( func():
			action.emit(name)
			set_arm_menu(false)
		)
	elif name == "ultimate":
		b.activated.connect(func(): action.emit(name);set_power_menu(false))
	else:
		b.activated.connect( func(): action.emit(name))
	return b

func _hud_fade(parent:Control,rect:Rect2,from:Vector2,to:Vector2,alpha:float,hx:float=0,vy:float=0,centered:bool=false)->TextureRect:
	var tex:Texture2D
	if centered:
		var gr:=Gradient.new()
		gr.offsets=PackedFloat32Array([0,.23,.75,1])
		gr.colors=PackedColorArray([Color(0,0,0,0),Color(.015,.015,.015,alpha),Color(.015,.015,.015,alpha),Color(0,0,0,0)])
		var gradient_texture:=GradientTexture2D.new()
		gradient_texture.gradient=gr;gradient_texture.fill_from=from;gradient_texture.fill_to=to
		gradient_texture.width=128;gradient_texture.height=4
		tex=gradient_texture
	else:
		# A tiny generated texture feathers in both axes. No hard rectangle
		# obscures the world under the quest title.
		var pic:=Image.create(128,64,false,Image.FORMAT_RGBA8)
		for y in 64:
			var fade_y:=1.0-smoothstep(.64,1.0,float(y)/63.0)
			for x in 128:
				var fade_x:=1.0-smoothstep(.47,1.0,float(x)/127.0)
				pic.set_pixel(x,y,Color(.015,.015,.018,alpha*fade_x*fade_y))
		tex=ImageTexture.create_from_image(pic)
	var r:=TextureRect.new();r.texture=tex;r.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;r.stretch_mode=TextureRect.STRETCH_SCALE
	r.mouse_filter=Control.MOUSE_FILTER_IGNORE;parent.add_child(r);place(r,rect.position,rect.size,hx,vy)
	return r

func _quiet_gauge(gauge:ProgressBar)->void:
	var bg:=StyleBoxFlat.new();bg.bg_color=Color(.045,.043,.041,.83);bg.border_color=Color("#b5a084");bg.set_border_width_all(1);bg.set_corner_radius_all(1)
	gauge.add_theme_stylebox_override("background",bg)
	var fill:=gauge.get_theme_stylebox("fill").duplicate() as StyleBoxFlat
	fill.set_corner_radius_all(1)
	fill.border_color=fill.bg_color.lightened(.17);fill.border_width_top=1
	gauge.add_theme_stylebox_override("fill",fill)

func _style_play_button(b:Button,key:String)->void:
	var shape:String='<path d="M8 5v14M16 5v14"/>' if key=="pause" else '<path d="M8 6V3h8v3M6 7h12l2 4v10H4V11zM4 13h16M9 13v3h6v-3"/>'
	var pic:=Image.new()
	if pic.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"><g fill="none" stroke="#e2cfb1" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">'+shape+'</g></svg>')==OK:
		b.icon=ImageTexture.create_from_image(pic)
		b.expand_icon=true
	elif key=="pause":b.text="Ⅱ"
	b.add_theme_constant_override("icon_max_width",18 if key=="bag" else 22)
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_font_size_override("font_size",10)
	b.add_theme_stylebox_override("normal",_selector_button_style(Color(.024,.022,.020,.55),Color("#917c5e")))
	b.add_theme_stylebox_override("pressed",_selector_button_style(Color("#584330"),Color("#d7bb8b")))
	b.add_theme_stylebox_override("hover",_selector_button_style(Color("#332b23"),Color("#baa282")))

func _hide_target()->void:
	for n in [target_back,nearby_enemy_label,target_health]:
		if is_instance_valid(n):n.hide()

func _update_target(b,target:Node3D,boss_actor:Node3D)->void:
	if not is_instance_valid(target) or target==boss_actor or target.health<=0:
		_hide_target();return
	var record:Dictionary=target.get_meta("roster_record",{})
	var display:String=str(record.get("name",""))
	if display.is_empty():
		for n in target.get_children():
			if n is Label3D:
				display=n.text.get_slice(" · ",1);break
	if display.is_empty():display=str(target.kind).replace("_"," ").capitalize()
	var locked:bool=is_instance_valid(b.get_parent()) and "lock_target" in b.get_parent() and b.get_parent().lock_target==target
	nearby_enemy_label.text=("%sLv. %d · %s"%["◆ " if locked else "",int(target.get_meta("level",1)),display])
	target_health.max_value=maxf(1.0,float(target.max_health));target_health.value=target.health
	for n in [target_back,nearby_enemy_label,target_health]:n.show()

func make_play() -> void :
	play = container()


	# Calm, legible upper-left status group; no large opaque HUD rectangles.
	_hud_fade(play,Rect2(0,0,346,184),Vector2.ZERO,Vector2(1,0),.63)
	class_label=label(play,"CLASS · KNIGHT",Vector2(15,12),Vector2(140,17),11)
	class_label.add_theme_color_override("font_color",Color("#e0d0b3"))
	progress_level_label=label(play,"LV 1 · 0 XP",Vector2(146,12),Vector2(108,17),10,HORIZONTAL_ALIGNMENT_RIGHT)
	progress_level_label.add_theme_color_override("font_color",Color("#c9b58d"))
	var hp_tag:=label(play,"HP",Vector2(15,34),Vector2(27,15),10)
	health=bar(play,Vector2(40,37),Vector2(165,10),Color("#ad4c4c"))
	hp_value=label(play,"100/100",Vector2(213,32),Vector2(48,17),10,HORIZONTAL_ALIGNMENT_RIGHT)
	var sta_tag:=label(play,"STA",Vector2(15,50),Vector2(27,15),10)
	stamina=bar(play,Vector2(40,53),Vector2(165,8),Color("#849e5d"))
	sta_value=label(play,"100/100",Vector2(213,48),Vector2(48,17),10,HORIZONTAL_ALIGNMENT_RIGHT)
	var mp_tag:=label(play,"MP",Vector2(15,66),Vector2(27,15),10)
	mana=bar(play,Vector2(40,69),Vector2(165,8),Color("#7397bb"))
	mp_value=label(play,"100/100",Vector2(213,64),Vector2(48,17),10,HORIZONTAL_ALIGNMENT_RIGHT)
	for gauge in [health,stamina,mana]:_quiet_gauge(gauge)
	for l in [hp_value,sta_value,mp_value]:l.add_theme_color_override("font_color",Color("#d1c5b2"))
	chapter=label(play,"",Vector2(15,87),Vector2(308,18),14)
	chapter.add_theme_font_override("font",SELECTOR_SERIF)
	chapter.add_theme_color_override("font_color",Color("#e2c99e"))
	quest=label(play,"",Vector2(15,106),Vector2(326,45),11)
	quest.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;quest.max_lines_visible=3
	quest.clip_text=false
	quest.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	quest.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	distance_text=label(play,"",Vector2(15,152),Vector2(306,17),11)
	distance_text.add_theme_color_override("font_color",Color("#c8b689"))
	for l in [chapter,quest,distance_text]:
		l.add_theme_color_override("font_outline_color",Color(.015,.015,.018,.8))
		l.add_theme_constant_override("outline_size",2)
	clock_label=label(play,"NIGHT · 23:00",Vector2(406,10),Vector2(148,18),11,HORIZONTAL_ALIGNMENT_CENTER,.5,0)
	clock_label.add_theme_color_override("font_color",Color("#d3c9b6"))
	# World-space enemy labels can grow huge in FPP. This compact screen-space
	# target display stays a constant size and is hidden when no target exists.
	target_back=_hud_fade(play,Rect2(344,31,272,40),Vector2(0,.5),Vector2(1,.5),.67,.5,0,true)
	nearby_enemy_label=label(play,"",Vector2(344,35),Vector2(272,18),12,HORIZONTAL_ALIGNMENT_CENTER,.5,0)
	nearby_enemy_label.name="NearbyActiveEnemy"
	nearby_enemy_label.add_theme_color_override("font_color",Color("#efdcc3"))
	nearby_enemy_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	target_health=bar(play,Vector2(384,55),Vector2(192,6),Color("#b4514a"),.5,0)
	_quiet_gauge(target_health)
	_hide_target()
	gold=label(play,"◈ 0",Vector2(750,13),Vector2(132,23),14,HORIZONTAL_ALIGNMENT_RIGHT,1.0,0.0)
	gold.add_theme_color_override("font_color",Color("#ddc6a0"))
	var pause_button:=button(play,"",Vector2(898,10),Vector2(48,35),toggle_pause,1.0,0.0)
	_style_play_button(pause_button,"pause")
	block_controls.append(pause_button)
	mini_map = KingdomMap.new()
	mini_map.compact = true
	play.add_child(mini_map)
	place(mini_map,Vector2(843,52),Vector2(101,101),1.0,0.0)

	block_controls.append(mini_map)

	mini_map.mouse_filter = Control.MOUSE_FILTER_STOP
	mini_map.gui_input.connect( func(event: InputEvent):
		if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			open_overlay("map")
			mini_map.accept_event()
	)


	boss_chrome = panel(play,Color(.018,.016,.016,.58),Vector2(305,489),Vector2(350,43),.5,1.0)
	boss = label(play, "", Vector2(307,487),Vector2(346,17),12, HORIZONTAL_ALIGNMENT_CENTER, 0.5, 1.0)
	boss.add_theme_color_override("font_color", Color("#f1d6ab"))
	boss_phase_label = label(play, "", Vector2(311,504),Vector2(338,14),10, HORIZONTAL_ALIGNMENT_CENTER, 0.5, 1.0)
	boss_phase_label.add_theme_color_override("font_color", Color("#cda470"))
	boss_trail = bar(play, Vector2(319,521),Vector2(322,7),Color("#c4a06b"), 0.5, 1.0)
	boss_health = bar(play, Vector2(319,521),Vector2(322,7),Color("#9b4144"), 0.5, 1.0)
	_quiet_gauge(boss_trail)
	_quiet_gauge(boss_health)
	boss_health.add_theme_stylebox_override("background",StyleBoxEmpty.new())
	_hide_boss()


	aim_crosshair = Control.new()
	play.add_child(aim_crosshair)
	place(aim_crosshair, Vector2(467, 257), Vector2(26, 26), 0.5, 0.5)
	aim_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for r in [Rect2(12,0,2,6),Rect2(12,20,2,6),Rect2(0,12,6,2),Rect2(20,12,6,2),Rect2(12,12,2,2)]:
		panel(aim_crosshair, Color(.93,.86,.72,.83), r.position, r.size)
	aim_crosshair.hide()
	prompt = label(play, "", Vector2(198,432),Vector2(564,42),13, HORIZONTAL_ALIGNMENT_CENTER, 0.5, 1.0)
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls_layer = container(play)
	joystick = Mobile.Thumbstick.new()
	controls_layer.add_child(joystick)
	joystick.hit_allowed = _mobile_hit_allowed


	place(joystick, Vector2(48, 306), Vector2(178, 186), 0.0, 1.0)
	block_controls.append(joystick)


	# One thumbstick, direct Horse + FPP/TPP beside the stick, four combat
	# actions and a single secondary menu for less frequent actions.
	action_menu_back=Panel.new()
	controls_layer.add_child(action_menu_back)
	place(action_menu_back,Vector2(715,158),Vector2(239,147),1,1)
	action_menu_back.mouse_filter=Control.MOUSE_FILTER_IGNORE
	action_menu_back.add_theme_stylebox_override("panel",_selector_button_style(Color(.028,.027,.025,.86),Color("#8c7656")))
	action_menu_title=label(controls_layer,"Gear",Vector2(727,168),Vector2(144,21),14,HORIZONTAL_ALIGNMENT_LEFT,1,1)
	action_menu_title.add_theme_font_override("font",SELECTOR_SERIF)
	action_menu_title.add_theme_color_override("font_color",Color("#ddc8a6"))
	add_action("torch","TORCH",Vector2(780,158),43,9,"OFF",1.0,true,1.0)
	add_action("hero_party","PARTY",Vector2(843,158),43,9,"4 HEROES",1.0,true,1.0)
	add_action("power_menu","SKILLS",Vector2(901,161),43,9,"",1.0,true,1.0)
	var gear_labels:Dictionary={"flask":"HEAL","sprint_lock":"SPRINT","crew":"CREW","lock":"LOCK","sheathe":"STOW","heavy":"HEAVY","bolt":"BOLT","cannon":"CANNON"}
	for i in GEAR_ACTIONS.size():
		var name:String=GEAR_ACTIONS[i]
		var pos:=Vector2(727+(i%4)*55,205+int(i/4)*48)
		add_action(name,gear_labels[name],pos,45,9,"×3" if name=="flask" else "",1.0,true,1.0)
	# Keep direct travel controls beside the joystick per owner preference.
	add_action("view","FPP/TPP",Vector2(245,285),54,9,"",1.0,true,0.0)
	add_action("mount","HORSE",Vector2(245,345),54,10,"",1.0,true,0.0)
	add_action("skill1","ECLIPSE",Vector2(727,215),48,9,"SLASH",1.0,true,1.0)
	add_action("skill2","SHADOW",Vector2(782,215),48,9,"DASH",1.0,true,1.0)
	add_action("skill3","EMERALD",Vector2(837,215),48,9,"BURST",1.0,true,1.0)
	add_action("ultimate","GOLDEN",Vector2(892,215),48,9,"SLASH",1.0,true,1.0)
	add_action("arm_menu","MORE",Vector2(886,308),53,11,"",1.0,true)
	add_action("guard","GUARD",Vector2(803,384),56,10)
	add_action("strike","ATTACK",Vector2(867,373),80,12)
	add_action("roll","DODGE",Vector2(801,459),57,10)
	add_action("jump","JUMP",Vector2(879,465),57,10)
	# Dedicated, wide contextual touch target, below the prompt and clear of combat.
	var talk: = add_action("talk","TALK",Vector2(672,475),58,16)
	place(talk,Vector2(672,475),Vector2(118,58),1.0,1.0)
	talk.contextual=true
	set_joystick_size(joystick_size_index,false)
	_sync_control_visibility()
	static_text_cache=preload("res://ui/static_hud_text_cache_v72.gd").new()
	add_child(static_text_cache)
	static_text_cache.setup([class_label,progress_level_label,hp_tag,sta_tag,mp_tag,chapter,quest])

func _mobile_hit_allowed(position:Vector2)->bool:
	# On a covered button, the Creator editor/catalogue or higher UI gets
	# the actual touch. Invisible/raw-input mobile actions may never steal it.
	if mode!="play" or overlay_open():return false
	for node in block_controls:
		if not is_instance_valid(node) or not node.is_visible_in_tree():continue
		if node==joystick or action_buttons.values().has(node):continue
		if node.get_global_rect().has_point(position):return false
	return true

func _set_action_visible(name:String,value:bool)->void:
	if not action_buttons.has(name):return
	var b=action_buttons[name]
	if b.visible==value:return
	# Release held fingers exactly once. Stop skill3 before hiding so an
	# interrupted long press doesn't cast a spell.
	b.visible=value
	if not value and b.pointer!=-1:b.cancel()

func _sync_control_visibility()->void:
	var menu_open:bool=(arm_open or power_open) and not creator_panel_open and not rest_context
	for name in MAIN_ACTIONS:
		_set_action_visible(name,not rest_context and not creator_panel_open)
	for name in QUICK_ACTIONS:
		_set_action_visible(name,not rest_context and not creator_panel_open and (name!="mount" or not indoors_context))
	for name in GEAR_ACTIONS:
		_set_action_visible(name,menu_open and arm_open)
	for name in POWER_ACTIONS:_set_action_visible(name,menu_open and power_open)
	_set_action_visible("torch",menu_open and arm_open and torch_available)
	_set_action_visible("hero_party",menu_open and arm_open and not indoors_context)
	_set_action_visible("power_menu",menu_open)
	_set_action_visible("talk",near_interaction and not creator_panel_open and not menu_open)
	if is_instance_valid(action_menu_back):action_menu_back.visible=menu_open
	if is_instance_valid(action_menu_title):
		action_menu_title.visible=menu_open
		action_menu_title.text="Skills" if power_open else "Gear"
	if action_buttons.has("arm_menu"):
		action_buttons["arm_menu"].caption="CLOSE" if menu_open else "MORE"
		action_buttons["arm_menu"].set_selected(menu_open)
		action_buttons["arm_menu"].queue_redraw()
	if action_buttons.has("power_menu"):
		action_buttons["power_menu"].caption="GEAR" if power_open else "SKILLS"
		action_buttons["power_menu"].set_selected(power_open)
		action_buttons["power_menu"].queue_redraw()

func set_torch_state(available:bool,wanted:bool)->void:
	if not action_buttons.has("torch"):return
	var b:Control=action_buttons["torch"]
	var changing:bool=torch_available!=available
	torch_available=available
	var value:String="ON" if wanted else "OFF"
	if b.secondary!=value:
		b.secondary=value;b.set_selected(wanted);b.queue_redraw()
	if changing:_sync_control_visibility()

func set_sword_ready(fallen:bool,stowed:bool)->void:
	if not action_buttons.has("sheathe"):return
	var button:Control=action_buttons["sheathe"]
	var value:String="DRAW" if fallen and stowed else "STOW"
	if button.caption!=value:
		button.caption=value
		button.queue_redraw()

func set_resting(value: bool) -> void :
	if rest_context==value:return
	rest_context=value
	if value:
		arm_open=false;power_open=false;skill_three_press_ms=0
		set_aiming(false)
		joystick.reset()
		_sync_sprint_lock()
	_sync_control_visibility()

func set_context_controls(near_interaction_: bool, indoors: bool) -> void :
	if near_interaction==near_interaction_ and indoors_context==indoors:return
	near_interaction=near_interaction_
	indoors_context=indoors
	_sync_control_visibility()

func set_arm_menu(value: bool) -> void :
	arm_open=value and not rest_context and not creator_panel_open
	if arm_open:power_open=false;skill_three_press_ms=0
	_sync_control_visibility()

func set_power_menu(value: bool) -> void :
	power_open=value and not rest_context and not creator_panel_open
	if power_open:arm_open=false
	if not power_open:skill_three_press_ms=0
	_sync_control_visibility()


func toggle_arm_menu() -> void :
	if arm_open or power_open:
		arm_open=false;power_open=false;skill_three_press_ms=0
		_sync_control_visibility()
	else:set_arm_menu(true)

func make_cinema() -> void :
	cinema = container()
	var top: = panel(cinema, Color(0.006, 0.004, 0.015, 1), Vector2(0, 0), Vector2(960, 58))
	fill_width(top)
	var bottom: = panel(cinema, Color(0.006, 0.004, 0.015, 1), Vector2(0, 450), Vector2(960, 90), 0, 1)
	fill_width(bottom)
	title = label(cinema, "", Vector2(190, 14), Vector2(580, 30), 25, HORIZONTAL_ALIGNMENT_CENTER, 0.5, 0.0)
	sub = label(cinema, "", Vector2(35, 465), Vector2(890, 48), 19, HORIZONTAL_ALIGNMENT_CENTER, 0.5, 1.0)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	progress = bar(cinema, Vector2(90, 528), Vector2(780, 3), bronze, 0.5, 1.0)
	button(cinema, "SKIP INTRO", Vector2(810, 11), Vector2(135, 36), func(): skip_intro.emit(), 1.0, 0.0)

func make_ending() -> void :
	ending_view=container()
	var backdrop:=panel(ending_view,Color(0.015,0.014,0.017,.96),Vector2.ZERO,DESIGN)
	fill_screen(backdrop)
	panel(ending_view,Color("#78674c"),Vector2(190,112),Vector2(580,1),.5,.5)
	ending_title=label(ending_view,"",Vector2(50,53),Vector2(860,55),32,HORIZONTAL_ALIGNMENT_CENTER,.5,.5)
	ending_title.add_theme_font_override("font",SELECTOR_SERIF)
	ending_title.add_theme_color_override("font_color",Color("#dcc6a2"))
	ending_body=label(ending_view,"",Vector2(75,125),Vector2(810,150),18,HORIZONTAL_ALIGNMENT_CENTER,.5,.5)
	ending_body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;ending_body.clip_text=false
	button(ending_view,"BREAK THE MOON",Vector2(316,282),Vector2(328,43),func():ending.emit("freedom"),.5,.5)
	button(ending_view,"CLAIM THE IRON THRONE",Vector2(316,333),Vector2(328,43),func():ending.emit("throne"),.5,.5)
	ending_covenant_button=button(ending_view,"RETURN THE STOLEN NAMES",Vector2(316,384),Vector2(328,43),func():ending.emit("covenant"),.5,.5)
	ending_covenant_button.hide()
	ending_witness_button=button(ending_view,"SEEK THREE WITNESSES",Vector2(316,384),Vector2(328,43),func():ending.emit("witnesses"),.5,.5)
	ending_witness_button.hide()
	ending_explore_button=button(ending_view,"KEEP EXPLORING",Vector2(316,465),Vector2(328,43),func():ending.emit("return"),.5,.5)
	ending_return_button=button(ending_view,"RETURN TO TITLE",Vector2(316,465),Vector2(328,43),func():get_tree().reload_current_scene(),.5,.5)

func modal_back(parent: Control) -> void :
	var shade: = panel(parent, Color(0.008, 0.006, 0.022, 0.8), Vector2.ZERO, DESIGN)
	fill_screen(shade)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP

func make_modals() -> void :
	map_modal = container()
	modal_back(map_modal)
	full_map = KingdomMap.new()
	full_map.compact = false
	full_map.overview = true
	map_modal.add_child(full_map)
	place(full_map, Vector2(172, 76), Vector2(616, 405), 0.5, 0.5)
	map_title_label = label(map_modal, "THE FORGOTTEN KINGDOM", Vector2(230, 16), Vector2(500, 32), 25, HORIZONTAL_ALIGNMENT_CENTER, 0.5, 0.5)
	map_destination_label = label(map_modal, "CHOOSE A DESTINATION", Vector2(172, 48), Vector2(616, 26), 15, HORIZONTAL_ALIGNMENT_CENTER, 0.5, 0.5)
	map_destination_label.add_theme_color_override("font_color", Color("#fff080"))
	label(map_modal, "DRAG TO PAN · PINCH TO ZOOM · TAP FOR GPS", Vector2(218, 492), Vector2(524, 25), 11, HORIZONTAL_ALIGNMENT_CENTER, 0.5, 0.5)
	label(map_modal, "DESTINATIONS", Vector2(14, 75), Vector2(146, 22), 12, HORIZONTAL_ALIGNMENT_CENTER, 0.5, 0.5)
	for i in range(DESTINATIONS.size()):
		var destination: String = DESTINATIONS[i]
		var dest_btn: = button(map_modal, destination.to_upper(), Vector2(12, 100 + i * 42), Vector2(150, 36), func(): set_destination(destination), 0.5, 0.5)
		dest_btn.toggle_mode = true
		dest_btn.disabled = true
		destination_buttons[destination] = dest_btn
	map_zoom_button = button(map_modal, "LOCAL REGION", Vector2(16, 364), Vector2(142, 36), toggle_map_zoom, 0.5, 0.5)
	waypoint_button = button(map_modal, "CLEAR WAYPOINT", Vector2(16, 406), Vector2(142, 36), clear_waypoint, 0.5, 0.5)
	waypoint_button.disabled = true
	full_map.waypoint_selected.connect(set_waypoint)
	full_map.destination_selected.connect(set_waypoint)
	full_map.view_changed.connect( func(value: bool): map_zoom_button.text = _map_zoom_caption(value))
	full_map.world_point_selected.connect( func(p: Vector3):
		if creator_mode: creator_warp_target = p
	)
	if _creator_feature():
		creator_warp_button=button(map_modal,"CREATOR WARP",Vector2(800,83),Vector2(148,40),_request_creator_warp,.5,.5)
		creator_warp_button.hide();creator_warp_button.disabled=true
	button(map_modal, "CLOSE MAP", Vector2(800, 32), Vector2(130, 36), close_overlay, 1.0, 0.0)
	# A read-only quest journal in the previously unused right margin. The
	# full map and existing touch controls retain their original geometry.
	story_journal_panel=panel(map_modal,Color(.04,.035,.045,.94),Vector2(800,130),Vector2(148,350),.5,.5)
	story_journal_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label(story_journal_panel,"STORY JOURNAL",Vector2(7,8),Vector2(134,22),12,HORIZONTAL_ALIGNMENT_CENTER).add_theme_color_override("font_color",Color("#d8bd83"))
	story_journal_objective=label(story_journal_panel,"",Vector2(8,35),Vector2(132,88),12)
	story_journal_objective.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	story_journal_objective.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	story_journal_objective.add_theme_color_override("font_color",Color("#eee1c4"))
	label(story_journal_panel,"WHAT WE KNOW",Vector2(8,129),Vector2(132,19),10).add_theme_color_override("font_color",Color("#d8bd83"))
	story_journal_lore=label(story_journal_panel,"",Vector2(8,151),Vector2(132,130),11)
	story_journal_lore.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	story_journal_lore.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	story_journal_witnesses=label(story_journal_panel,"",Vector2(8,293),Vector2(132,48),11)
	story_journal_witnesses.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	story_journal_witnesses.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	story_journal_witnesses.add_theme_color_override("font_color",Color("#d8bd83"))
	for n in story_journal_panel.get_children():
		if n is Control:n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	story_journal_panel.hide()
	# A second read-only page uses the same unused right margin; the map,
	# quest journal geometry, waypoint buttons and world controls never move.
	story_memory_button=button(map_modal,"MEMORIES",Vector2(800,83),Vector2(148,40),_toggle_story_memories,.5,.5)
	story_memory_button.hide()
	story_memory_panel=panel(map_modal,Color(.04,.035,.045,.94),Vector2(800,130),Vector2(148,350),.5,.5)
	story_memory_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label(story_memory_panel,"RECOVERED MEMORIES",Vector2(5,8),Vector2(138,21),11,HORIZONTAL_ALIGNMENT_CENTER).add_theme_color_override("font_color",Color("#d8bd83"))
	story_memory_number=label(story_memory_panel,"",Vector2(8,34),Vector2(132,23),12,HORIZONTAL_ALIGNMENT_CENTER)
	story_memory_number.add_theme_color_override("font_color",Color("#d8bd83"))
	story_memory_title=label(story_memory_panel,"",Vector2(8,64),Vector2(132,47),13,HORIZONTAL_ALIGNMENT_CENTER)
	story_memory_title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	story_memory_title.add_theme_color_override("font_color",Color("#eee1c4"))
	story_memory_body=label(story_memory_panel,"",Vector2(9,124),Vector2(130,159),12)
	story_memory_body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	story_memory_body.vertical_alignment=VERTICAL_ALIGNMENT_TOP
	story_memory_prev=button(story_memory_panel,"PREV",Vector2(7,288),Vector2(64,43),func():_move_story_memory(-1))
	story_memory_next=button(story_memory_panel,"NEXT",Vector2(77,288),Vector2(64,43),func():_move_story_memory(1))
	for n in story_memory_panel.get_children():
		if n is Label:n.mouse_filter=Control.MOUSE_FILTER_IGNORE
	story_memory_panel.hide()
	settings_modal = container()
	modal_back(settings_modal)
	settings_backplate = panel(settings_modal, Color(0.06, 0.047, 0.102, 0.94), Vector2(277, 48), Vector2(406, 352), 0.5, 0.5)
	label(settings_modal, "PAUSE  ·  SETTINGS", Vector2(293, 67), Vector2(375, 40), 24, HORIZONTAL_ALIGNMENT_CENTER, 0.5, 0.5)
	quality_label = label(settings_modal, "GRAPHICS  ·  MEDIUM", Vector2(297, 115), Vector2(366, 26), 14, HORIZONTAL_ALIGNMENT_CENTER, 0.5, 0.5)
	for opt in ["low", "medium", "high"]:
		var index: int = ["low", "medium", "high"].find(opt)
		button(settings_modal, opt.to_upper(), Vector2(307 + index * 118, 143), Vector2(110, 40), func(): select_quality(opt), 0.5, 0.5)
	music_button = button(settings_modal, "BGM ON", Vector2(317, 193), Vector2(154, 42), toggle_music, 0.5, 0.5)
	source_button = button(settings_modal, "BGM SOURCE", Vector2(482, 193), Vector2(161, 42), func(): action.emit("music_source"), 0.5, 0.5)
	joystick_size_button = button(settings_modal, "JOYSTICK SIZE  ·  " + STICK_NAMES[joystick_size_index], Vector2(317, 243), Vector2(326, 42), cycle_joystick_size, 0.5, 0.5)
	button(settings_modal, "KINGDOM MAP", Vector2(317, 293), Vector2(326, 42), func(): open_overlay("map"), 0.5, 0.5)
	if _creator_feature():
		creator_toggle=button(settings_modal,"CREATOR  ·  ONE HIT OFF",Vector2(317,343),Vector2(326,40),_request_creator_one_hit,.5,.5)
	settings_resume = button(settings_modal, "RESUME / CLOSE", Vector2(317, 343), Vector2(326, 43), close_overlay, 0.5, 0.5)
	set_creator_mode(creator_mode)
	class_modal = container()
	modal_back(class_modal)
	build_class_selector()
	map_modal.hide()
	settings_modal.hide()
	class_modal.hide()
	merchant_modal = MerchantPanel.new()
	root.add_child(merchant_modal)
	fill_screen(merchant_modal)
	merchant_modal.action_selected.connect( func(n: String): action.emit(n))
	merchant_modal.dismissed.connect(close_overlay)

# The four Origins. A restrained iron-and-parchment palette leaves the live
# character as the centerpiece; no external game artwork or UI assets.
func _class_plate(parent:Control,rect:Rect2,base:Color,border:Color)->Panel:
	var p:=Panel.new();parent.add_child(p)
	place(p,rect.position,rect.size,.5,.5)
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var sb:=StyleBoxFlat.new()
	sb.bg_color=base;sb.border_color=border;sb.set_border_width_all(1);sb.set_corner_radius_all(4)
	p.add_theme_stylebox_override("panel",sb)
	return p

func _selector_button_style(fill:Color,edge:Color,border:int=1)->StyleBoxFlat:
	var sb:=StyleBoxFlat.new()
	sb.bg_color=fill;sb.border_color=edge;sb.set_border_width_all(border);sb.set_corner_radius_all(3)
	sb.content_margin_top=2;sb.content_margin_bottom=2
	return sb

func build_class_selector() -> void :
	_class_plate(class_modal,Rect2(19,11,922,518),Color("#151517"),Color("#9d8964"))
	_class_plate(class_modal,Rect2(25,17,910,506),Color("#17181a"),Color("#39372f"))
	class_mode_label=label(class_modal,"CHOOSE YOUR CLASS",Vector2(44,24),Vector2(872,41),27,HORIZONTAL_ALIGNMENT_CENTER,.5,.5)
	class_mode_label.add_theme_font_override("font",SELECTOR_SERIF)
	class_mode_label.add_theme_color_override("font_color",Color("#e8d3aa"))
	panel(class_modal,Color("#88734e"),Vector2(42,67),Vector2(876,1),.5,.5)
	_class_plate(class_modal,Rect2(42,78,433,337),Color("#090a0c"),Color("#675c47"))
	class_preview=ClassPreview.new()
	class_modal.add_child(class_preview)
	place(class_preview,Vector2(44,80),Vector2(429,333),.5,.5)
	# Small arrow affordances sit above the preview's swipe area. No giant
	# arrow strips obscure the character or reduce its actual render width.
	class_left=button(class_modal,"◀",Vector2(51,219),Vector2(42,50),func():cycle_class(-1),.5,.5)
	class_right=button(class_modal,"▶",Vector2(424,219),Vector2(42,50),func():cycle_class(1),.5,.5)
	for arrow in [class_left,class_right]:
		arrow.add_theme_font_size_override("font_size",18)
		arrow.add_theme_stylebox_override("normal",_selector_button_style(Color(.045,.045,.05,.65),Color("#817155")))
		arrow.add_theme_stylebox_override("pressed",_selector_button_style(Color("#3c3428"),Color("#e0c18c")))
		arrow.add_theme_stylebox_override("hover",_selector_button_style(Color("#29251d"),Color("#bfac86")))
	class_preview_label=label(class_modal,"SWIPE TO INSPECT",Vector2(54,385),Vector2(215,20),11,HORIZONTAL_ALIGNMENT_LEFT,.5,.5)
	class_preview_label.add_theme_color_override("font_color",Color("#cbbca4"))
	class_counter=label(class_modal,"1 / 4",Vector2(280,385),Vector2(180,20),11,HORIZONTAL_ALIGNMENT_RIGHT,.5,.5)
	class_counter.add_theme_color_override("font_color",Color("#d3c09a"))
	_class_plate(class_modal,Rect2(488,78,430,337),Color("#1d1e20"),Color("#484137"))
	class_title=label(class_modal,"Knight",Vector2(507,88),Vector2(390,46),34,HORIZONTAL_ALIGNMENT_LEFT,.5,.5)
	class_title.add_theme_font_override("font",SELECTOR_SERIF)
	class_title.add_theme_color_override("font_color",Color("#e4ceb1"))
	var subtitle:=label(class_modal,"",Vector2(509,135),Vector2(390,22),13,HORIZONTAL_ALIGNMENT_LEFT,.5,.5)
	subtitle.name="HeroSubtitle"
	subtitle.add_theme_color_override("font_color",Color("#c5b69f"))
	class_description=label(class_modal,"",Vector2(509,161),Vector2(390,67),14,HORIZONTAL_ALIGNMENT_LEFT,.5,.5)
	class_description.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	class_description.clip_text=false
	var stat_cap:=label(class_modal,"STARTING ATTRIBUTES",Vector2(509,228),Vector2(300,15),11,HORIZONTAL_ALIGNMENT_LEFT,.5,.5)
	stat_cap.add_theme_color_override("font_color",Color("#b49e78"))
	var muted_colors=[Color("#bb8274"),Color("#d1ab74"),Color("#a8b49a"),Color("#879bb7")]
	var stat_keys=["HP","DMG","AGI","MANA"]
	for i in stat_keys.size():
		var key:String=stat_keys[i]
		var y:=246.0+i*22.0
		var title_label:=label(class_modal,key,Vector2(509,y),Vector2(59,20),12,HORIZONTAL_ALIGNMENT_LEFT,.5,.5)
		title_label.add_theme_color_override("font_color",muted_colors[i])
		class_stat_cells[key]=[]
		for j in 10:
			var cell:=panel(class_modal,Color("#373633"),Vector2(574+j*24,y+5),Vector2(20,10),.5,.5)
			class_stat_cells[key].append(cell)
		class_stat_values[key]=label(class_modal,"",Vector2(819,y),Vector2(78,20),13,HORIZONTAL_ALIGNMENT_RIGHT,.5,.5)
	panel(class_modal,Color("#5c4d3a"),Vector2(509,337),Vector2(388,1),.5,.5)
	class_weapon=label(class_modal,"",Vector2(509,344),Vector2(390,22),13,HORIZONTAL_ALIGNMENT_LEFT,.5,.5)
	class_weapon.clip_text=false
	class_ability=label(class_modal,"",Vector2(509,371),Vector2(390,38),13,HORIZONTAL_ALIGNMENT_LEFT,.5,.5)
	class_ability.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	class_ability.clip_text=false
	class_ability.add_theme_color_override("font_color",Color("#c3b79f"))
	for i in range(ClassProfiles.ORDER.size()):
		var key:String=ClassProfiles.ORDER[i]
		var profile:Dictionary=ClassProfiles.get_profile(key)
		var opt:=button(class_modal,"%s\n%s"%[str(profile.name).to_upper(),str(profile.role)],Vector2(42+i*221,423),Vector2(213,53),func():preview_selected_class(key),.5,.5)
		opt.toggle_mode=true
		opt.add_theme_font_size_override("font_size",13)
		var accent:=Color(str(profile.accent))
		opt.add_theme_color_override("font_color",Color("#bfb4a2"))
		opt.add_theme_color_override("font_pressed_color",Color("#f3e9d5"))
		opt.add_theme_stylebox_override("normal",_selector_button_style(Color("#232427"),Color("#625a4c")))
		opt.add_theme_stylebox_override("pressed",_selector_button_style(accent.darkened(.64),accent,2))
		opt.add_theme_stylebox_override("hover",_selector_button_style(Color("#36322d"),accent))
		class_options[key]=opt
	var back:=button(class_modal,"BACK",Vector2(42,483),Vector2(146,36),close_overlay,.5,.5)
	back.add_theme_stylebox_override("normal",_selector_button_style(Color("#242322"),Color("#7e6c52")))
	back.add_theme_stylebox_override("hover",_selector_button_style(Color("#383025"),Color("#bcaa86")))
	class_begin=button(class_modal,"BEGIN AS KNIGHT  ▶",Vector2(198,483),Vector2(720,36),begin_class,.5,.5)
	class_begin.add_theme_font_size_override("font_size",16)
	class_begin.add_theme_stylebox_override("normal",_selector_button_style(Color("#4b3d2a"),Color("#c6ad82"),2))
	class_begin.add_theme_stylebox_override("pressed",_selector_button_style(Color("#715231"),Color("#ead5ae"),2))
	class_begin.add_theme_stylebox_override("hover",_selector_button_style(Color("#5a4932"),Color("#e0c795"),2))
	for label_node in class_modal.find_children("*","Label",true,false):
		if label_node in [class_preview_label,class_counter]:continue
		label_node.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)


func cycle_class(direction: int) -> void :
	if pending_simple_knight:return
	var current: int = ClassProfiles.ORDER.find(preview_class)
	preview_selected_class(ClassProfiles.ORDER[posmod(current + direction, ClassProfiles.ORDER.size())])

func set_joystick_size(index: int, save: bool = true) -> void :
	joystick_size_index = clampi(index, 0, 2)
	var scale_: float = STICK_SCALES[joystick_size_index]
	var dimensions: = Vector2(roundf(178.0 * scale_), roundf(186.0 * scale_))


	var thumb_home: = Vector2(128, 424)
	var origin: = thumb_home - dimensions * 0.5 - Vector2(0, 10)
	if is_instance_valid(joystick):
		place(joystick, origin, dimensions, 0.0, 1.0)
		joystick.set_size_scale(scale_)
	if is_instance_valid(joystick_size_button):
		joystick_size_button.text = "JOYSTICK SIZE  ·  " + STICK_NAMES[joystick_size_index]
	if save:
		var config: = ConfigFile.new()
		config.set_value("controls", "joystick_size", joystick_size_index)
		config.save("user://ui_controls.cfg")

func cycle_joystick_size() -> void :
	set_joystick_size((joystick_size_index + 1) % STICK_NAMES.size())

func _refresh_creator_warp() -> void :
	if is_instance_valid(creator_warp_button):
		creator_warp_button.visible = creator_mode
		creator_warp_button.disabled = not creator_mode or not waypoint_enabled

func get_creator_warp_target() -> Vector3:
	return creator_warp_target if creator_mode and waypoint_enabled else get_waypoint()

func _request_creator_warp() -> void :
	if creator_mode and waypoint_enabled: action.emit("creator_warp")

func _creator_feature()->bool:
	return OS.has_feature("creator_testing") or (OS.has_feature("editor") and "--creator-qa" in OS.get_cmdline_user_args())

func set_creator_mode(enabled: bool) -> void :
	enabled=enabled and _creator_feature()
	if enabled and not creator_mode: creator_one_hit = true
	creator_mode = enabled
	_refresh_creator_warp()
	if not enabled: creator_one_hit = false
	if is_instance_valid(creator_toggle):
		creator_toggle.visible = enabled
		creator_toggle.disabled = not enabled
		creator_toggle.text = "CREATOR  ·  ONE HIT " + ("ON" if creator_one_hit else "OFF")
	if is_instance_valid(settings_resume):
		place(settings_resume, Vector2(317, 395 if enabled else 343), Vector2(326, 43), 0.5, 0.5)
	if is_instance_valid(settings_backplate):
		place(settings_backplate, Vector2(277, 48), Vector2(406, 404 if enabled else 352), 0.5, 0.5)

func set_progress_level(level: int, xp: int, crew_capacity: int) -> void :
	if is_instance_valid(progress_level_label): progress_level_label.text = "LV %d · %d XP" % [maxi(1, level), maxi(0, xp)]
	if action_buttons.has("crew"):
		var capacity:int=maxi(0,crew_capacity)
		if cached_crew_count!=capacity:
			cached_crew_count=capacity;cached_crew_text="CAP %d"%capacity
		var button:Control=action_buttons["crew"]
		if button.secondary!=cached_crew_text:
			button.secondary=cached_crew_text;button.queue_redraw()

func set_creator_one_hit(value: bool) -> void :
	creator_one_hit = creator_mode and value
	if is_instance_valid(creator_toggle):
		creator_toggle.text = "CREATOR  ·  ONE HIT " + ("ON" if creator_one_hit else "OFF")

func _request_creator_one_hit() -> void :


	if creator_mode: action.emit("creator_one_hit_toggle")

func select_quality(level: String) -> void :
	quality = level
	measured_play_fps = 0
	_update_quality_label()
	var graphics: = ConfigFile.new()
	graphics.set_value("video", "quality", level)
	graphics.save("user://graphics.cfg")
	action.emit("quality_" + quality)

func _update_quality_label() -> void :
	if is_instance_valid(quality_label):
		quality_label.text = "GRAPHICS  ·  " + quality.to_upper() + ("  ·  LAST PLAY %d FPS" % measured_play_fps if measured_play_fps > 0 else "")

func toggle_music() -> void :
	music_enabled = not music_enabled
	music_button.text = "BGM  ·  " + ("ON" if music_enabled else "OFF")
	action.emit("music")

func toggle_pause() -> void :
	if modal == "settings": close_overlay()
	else: open_overlay("settings")

func set_story_journal(enabled:bool,objective:String,lore:String,witness_count:int,oath:String,witness_goal:int=5)->void:
	if not is_instance_valid(story_journal_panel):return
	story_journal_enabled=enabled
	story_journal_panel.visible=enabled and not story_memories_open
	if not enabled:return
	var state:Dictionary={"goal":objective,"lore":lore,"witnesses":witness_count,"oath":oath,"witness_goal":witness_goal}
	if state==story_journal_state:return
	story_journal_state=state
	story_journal_objective.text=objective
	story_journal_lore.text=lore if not lore.is_empty() else "Your story remains in your hands."
	var vow:String="Unsworn" if oath.is_empty() else ("Protect the living" if oath=="protect" else "Expose the crown")
	story_journal_witnesses.text="Testimonies %d/%d\nOath: %s"%[mini(witness_count,witness_goal),witness_goal,vow]


func set_story_memories(entries:Array[Dictionary])->void:
	if not is_instance_valid(story_memory_button):return
	var available:bool=story_journal_enabled and not creator_mode and not entries.is_empty()
	if not available:
		story_memories_open=false
		story_memories.clear()
		story_memory_index=0
		story_memory_button.hide();story_memory_panel.hide()
		story_journal_panel.visible=story_journal_enabled
		return
	story_memory_button.show()
	if story_memories!=entries:
		story_memories=entries.duplicate(true)
		story_memory_index=clampi(story_memory_index,0,story_memories.size()-1)
		_refresh_story_memory()
	story_memory_panel.visible=story_memories_open
	story_journal_panel.visible=story_journal_enabled and not story_memories_open

func _refresh_story_memory()->void:
	if story_memories.is_empty():return
	var entry:Dictionary=story_memories[story_memory_index]
	story_memory_button.text="CURRENT QUEST" if story_memories_open else "MEMORIES · %d"%story_memories.size()
	story_memory_number.text="%d / %d RECOVERED"%[story_memory_index+1,story_memories.size()]
	story_memory_title.text=str(entry.title)
	story_memory_body.text=str(entry.body)
	story_memory_prev.disabled=story_memory_index==0
	story_memory_next.disabled=story_memory_index>=story_memories.size()-1

func _toggle_story_memories()->void:
	if modal!="map" or story_memories.is_empty():return
	story_memories_open=not story_memories_open
	if story_memories_open:story_memory_index=story_memories.size()-1
	story_memory_panel.visible=story_memories_open
	story_journal_panel.visible=story_journal_enabled and not story_memories_open
	_refresh_story_memory()

func _move_story_memory(direction:int)->void:
	if not story_memories_open:return
	story_memory_index=clampi(story_memory_index+direction,0,story_memories.size()-1)
	_refresh_story_memory()

func _memory_hit(b:Button,point:Vector2)->bool:
	return is_instance_valid(b) and not b.disabled and b.is_visible_in_tree() and Rect2(Vector2.ZERO,b.size).has_point(b.get_global_transform_with_canvas().affine_inverse()*point)

func _clear_memory_touch()->void:
	story_memory_touch_index=-1
	story_memory_touch_button=null
	story_memory_dragged=false

func _input(event:InputEvent)->void:
	# Only claim native touches that begin on the three archive controls.
	# Map panning and the existing waypoint/quest controls retain their input.
	if modal!="map" or not is_instance_valid(story_memory_button) or not story_memory_button.is_visible_in_tree():
		_clear_memory_touch();story_memory_emulated=false;return
	if event is InputEventScreenTouch:
		if event.canceled:
			if story_memory_touch_index==event.index:_clear_memory_touch();get_viewport().set_input_as_handled()
			return
		if event.pressed and story_memory_touch_index==-1:
			story_memory_emulated=false
			for b in [story_memory_button,story_memory_prev,story_memory_next]:
				if _memory_hit(b,event.position):
					story_memory_touch_index=event.index;story_memory_touch_button=b;story_memory_touch_start=event.position;story_memory_dragged=false;story_memory_emulated=true
					get_viewport().set_input_as_handled();break
		elif not event.pressed and event.index==story_memory_touch_index:
			var b:Button=story_memory_touch_button
			var activate:bool=not story_memory_dragged and story_memory_touch_start.distance_to(event.position)<=14.0 and _memory_hit(b,event.position)
			_clear_memory_touch();get_viewport().set_input_as_handled()
			if activate:b.pressed.emit()
	elif event is InputEventScreenDrag and event.index==story_memory_touch_index:
		if story_memory_touch_start.distance_to(event.position)>14.0:story_memory_dragged=true
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.device==InputEvent.DEVICE_ID_EMULATION:
		if story_memory_emulated or _memory_hit(story_memory_button,event.position) or _memory_hit(story_memory_prev,event.position) or _memory_hit(story_memory_next,event.position):
			get_viewport().set_input_as_handled()
			if not event.pressed:story_memory_emulated=false

func open_overlay(kind: String) -> void :
	if mode != "menu" and mode != "play": return
	if kind == "map" and mode == "menu": return
	modal = kind
	map_modal.visible = kind == "map"
	settings_modal.visible = kind == "settings"
	class_modal.visible = kind == "class"
	if is_instance_valid(merchant_modal):
		if kind == "merchant": merchant_modal.show()
		else: merchant_modal.clear()
	if kind == "class": preview_selected_class(selected_class)
	if kind == "map": _refresh_destination_buttons()
	if kind == "settings": _update_quality_label()
	set_power_menu(false)
	controls_layer.hide()
	set_aiming(false)
	set_arm_menu(false)
	joystick.reset()
	guard_held = false

func close_overlay() -> void :
	pending_start = false
	modal = ""
	if is_instance_valid(map_modal): map_modal.hide()
	story_memories_open=false
	_clear_memory_touch();story_memory_emulated=false
	if is_instance_valid(story_memory_panel):story_memory_panel.hide()
	if is_instance_valid(story_journal_panel):story_journal_panel.visible=story_journal_enabled
	if is_instance_valid(story_memory_button) and not story_memories.is_empty():_refresh_story_memory()
	if is_instance_valid(settings_modal): settings_modal.hide()
	if is_instance_valid(class_modal): class_modal.hide()
	if is_instance_valid(merchant_modal): merchant_modal.clear()
	if is_instance_valid(controls_layer):
		controls_layer.visible = mode == "play"
		set_context_controls(near_interaction, indoors_context)

func show_merchant(kind: String, name_: String, coins: int, level: int) -> bool:
	if mode != "play" or not is_instance_valid(merchant_modal): return false
	if not merchant_modal.configure(kind, name_, coins, level): return false
	open_overlay("merchant")
	return true

func set_merchant_status(coins: int, level: int, feedback: String = "") -> void :
	if modal == "merchant" and is_instance_valid(merchant_modal):
		merchant_modal.set_status(coins, level, feedback)

func overlay_open() -> bool:
	return not modal.is_empty()

func ui_blocks_input(position: Vector2) -> bool:
	if overlay_open(): return true
	if mode != "play": return true
	if is_instance_valid(action_menu_back) and action_menu_back.is_visible_in_tree() and action_menu_back.get_global_rect().has_point(position):return true
	for node in block_controls:
		if not is_instance_valid(node) or not node.is_visible_in_tree(): continue
		if node.has_method("local_hit"):
			if node.local_hit(position): return true
		elif node.get_global_rect().has_point(position): return true
	return false

func finish(dead: bool, choice: String = "",story_text:Dictionary={}) -> void :
	switch("ending")
	ending_title.text = "FALLEN IN ASH" if dead else ("THE FINAL CHOICE" if choice.is_empty() else ("FREEDOM IN ASH" if choice == "freedom" else "THE LORD OF NIGHT"))
	ending_body.text = "The eclipse remembers. Rise again." if dead else ("The Hollow Regent has fallen. Choose the fate of the kingdom." if choice.is_empty() else ("The watching sky is silent. Dawn belongs to the living." if choice == "freedom" else "The crown of darkness is yours. Another eclipse begins."))
	if not story_text.is_empty() and not dead:
		ending_title.text=str(story_text.get("title",ending_title.text))
		ending_body.text=str(story_text.get("body",ending_body.text))
	for n in ending_view.get_children():
		if n is Button and n.text!="RETURN TO TITLE":n.visible=not dead and choice.is_empty()
	if is_instance_valid(ending_covenant_button):ending_covenant_button.visible=not dead and choice.is_empty() and bool(story_text.get("covenant",false))
	if is_instance_valid(ending_witness_button):ending_witness_button.visible=not dead and choice.is_empty() and bool(story_text.get("seek_witnesses",false)) and not bool(story_text.get("covenant",false))
	if is_instance_valid(ending_explore_button):ending_explore_button.visible=not dead and choice.is_empty()
	if is_instance_valid(ending_return_button):ending_return_button.visible=dead or not choice.is_empty()

func _refresh_continue() -> void :
	if is_instance_valid(continue_button):
		continue_button.disabled = not CheckpointSlots.has_story()
	if is_instance_valid(chill_continue_button):chill_continue_button.disabled=not CheckpointSlots.has_chill()
	if is_instance_valid(survival_continue_button): survival_continue_button.disabled = not CheckpointSlots.has_survival()

func switch(m: String) -> void :
	mode = m
	if m == "menu": _refresh_continue()
	set_aiming(false)
	menu.visible = m == "menu"
	play.visible = m == "play"
	cinema.visible = m == "intro"
	ending_view.visible = m == "ending"
	close_overlay()
	if is_instance_valid(class_preview):
		if m=="menu":class_preview.resume_menu()
		else:class_preview.release_for_gameplay()
	set_arm_menu(false)
	set_power_menu(false)
	joystick.reset()
	guard_held = false

func cinematic(t: String, s: String, seconds: float) -> void :
	title.text = t
	sub.text = s
	progress.value = seconds / 75.0 * 100.0

func cancel_mobile_input()->void:
	# Never synthesize a charged attack release while focus is lost.
	if is_instance_valid(joystick):joystick.reset()
	guard_held=false;skill_three_press_ms=0
	for b in action_buttons.values():b.cancel()
	_sync_sprint_lock()
	set_aiming(false)
	action.emit("aim_cancel")

func move_axis() -> Vector2:
	if mode != "play" or overlay_open(): return Vector2.ZERO
	return joystick.axis

func sprint_active() -> bool:
	return mode == "play" and not overlay_open() and joystick.sprinting()

func set_skill_state(name: String, remaining_fraction: float) -> void :
	if action_buttons.has(name): action_buttons[name].set_cooldown(remaining_fraction)

func set_locked(value: bool) -> void :
	if action_buttons.has("lock"): action_buttons["lock"].set_selected(value)

func set_class(name: String) -> void :
	var key:=ClassProfiles.normalize(name)
	selected_class = key
	if selected_class not in ["mage", "elf"]: set_aiming(false)
	var display_name:String=str(ClassProfiles.get_profile(key).name).to_upper()
	if is_instance_valid(class_button): class_button.text = "CLASS  ·  " + display_name
	if is_instance_valid(class_label): class_label.text = "CLASS · " + display_name
	if action_buttons.has("strike"):
		action_buttons["strike"].caption = "AIM" if key in ["mage", "elf"] else "ATTACK"
		action_buttons["strike"].queue_redraw()
	if action_buttons.has("ultimate"):
		var words: Array = {"swordsman": ["GIANT", "SLASH"], "mage": ["ARCANE", "BLAST"], "elf": ["ARROW", "RAIN"], "dwarf": ["EARTH", "SLAM"]}[key]
		action_buttons["ultimate"].caption = words[0];action_buttons["ultimate"].secondary = words[1]
		action_buttons["ultimate"].queue_redraw()
func preview_selected_class(name: String) -> void :
	if pending_simple_knight:name="swordsman"
	if not ClassProfiles.ORDER.has(name): return
	preview_class = name
	var p: Dictionary = ClassProfiles.get_profile(name)
	if is_instance_valid(class_preview):
		var visual_key:String="fallen_knight" if name=="swordsman" and (pending_guided_story or pending_simple_knight) and ResourceLoader.exists("res://assets/actors/player_v22/fallen_knight.glb") else name
		class_preview.show_class(visual_key)
	if is_instance_valid(class_title):
		class_title.text = str(p.name)
		class_title.add_theme_color_override("font_color",Color(str(p.accent)))
		class_modal.get_node("HeroSubtitle").text = str(p.title)
		class_description.text = str(p.description)
		class_weapon.text = "⚔  " + str(p.weapon)
		class_ability.text = "ULTIMATE · " + str(p.ability) + " (30 MP)"
		class_counter.text = "1 / 1  ·  LIVE 3D" if pending_simple_knight else "%d / %d  ·  LIVE 3D" % [ClassProfiles.ORDER.find(name) + 1, ClassProfiles.ORDER.size()]
		if pending_simple_knight and pending_guided_story:
			class_title.text="The Nameless Knight"
			class_modal.get_node("HeroSubtitle").text="An exile with a name stolen by the moon"
			class_description.text="The crown burned your name. You return with an iron arm and a broken oath. Learn why the kingdom forgot you."
		elif pending_simple_knight and pending_chill:
			class_modal.get_node("HeroSubtitle").text="The forgotten realm, at your own pace"
		var values: = [float(p.hp), float(p.damage), float(p.agility), float(p.mana)]
		var maxima: = [120.0, 43.7, 1.18, 140.0]
		var keys: = ["HP", "DMG", "AGI", "MANA"]
		var colors: = [Color("#bb8274"), Color("#d1ab74"), Color("#a8b49a"), Color("#879bb7")]
		for i in range(4):
			var key: String = keys[i]
			class_stat_values[key].text = ("%.2f×" % values[i] if key == "AGI" else "%.1f" % values[i] if key == "DMG" else "%d" % int(values[i]))
			var filled: int = clampi(roundi(values[i] / maxima[i] * 10.0), 1, 10)
			for j in range(10):
				class_stat_cells[key][j].color = colors[i] if j < filled else Color("#373633")
		class_begin.text = "BEGIN AS " + str(p.name).to_upper() + "  ▶"
	for n in class_options:
		var opt:Button=class_options[n]
		opt.visible=not pending_simple_knight or n=="swordsman"
		opt.set_pressed_no_signal(n == name)
		var i:int=ClassProfiles.ORDER.find(n)
		place(opt,Vector2(373 if pending_simple_knight else 42+i*221,423),Vector2(213,53),.5,.5)
	class_left.visible=not pending_simple_knight
	class_right.visible=not pending_simple_knight
func choose_class(name: String) -> void :
	set_class(name)
	action.emit("class_" + selected_class)
	close_overlay()
func request_start(chill: bool, intro: bool, survival_mode: bool = false, guided_story:bool=false) -> void :
	if mode != "menu": return
	pending_start = true
	pending_chill = chill
	pending_intro = intro
	pending_survival = survival_mode
	pending_guided_story=guided_story and not chill and not survival_mode
	pending_simple_knight=pending_guided_story or (chill and not survival_mode)
	class_mode_label.text = ("THE NAMELESS KNIGHT" if pending_guided_story else "KNIGHT · CHILL") if pending_simple_knight else ("CHOOSE YOUR CLASS" + (" · SURVIVAL" if survival_mode else ""))
	open_overlay("class")

func confirm_class() -> void :
	begin_class()

func begin_class() -> void :
	if not pending_start or mode != "menu": return
	var chill: = pending_chill
	var intro: = pending_intro
	var outbreak: = pending_survival
	var guided:bool=pending_guided_story
	if pending_simple_knight:
		action.emit("simple_knight_story" if guided else "simple_knight_chill")
	else:action.emit("legacy_class_start")
	if guided:action.emit("story_guided_start")
	choose_class("swordsman" if pending_simple_knight else preview_class)
	if outbreak: action.emit("survival_start")
	else: start_game.emit(chill, intro)
func set_flasks(count: int) -> void :
	if action_buttons.has("flask"):
		var value:int=maxi(0,count)
		if cached_flask_count!=value:
			cached_flask_count=value;cached_flask_text="×%d"%value
		var button:Control=action_buttons["flask"]
		if button.secondary!=cached_flask_text:
			button.secondary=cached_flask_text;button.queue_redraw()
func set_tavern_prompt(near: bool) -> void :
	tavern_near = near
func _map_zoom_caption(value: bool) -> String:
	if is_instance_valid(full_map) and full_map.is_pocket_map: return "LOCAL REGION" if value else "DEMON REALM"
	return "LOCAL REGION" if value else "KINGDOM VIEW"
func toggle_map_zoom() -> void :
	full_map.set_overview( not full_map.overview)
	map_zoom_button.text = _map_zoom_caption(full_map.overview)
func _destination_key(name_: String) -> String:
	if not is_instance_valid(full_map) or not full_map.is_pocket_map: return name_
	var index: int = DESTINATIONS.find(name_)
	var pocket_names: Array[String] = ["Return Portal", "Demon Royal City", "Demon Army Plaza", "Demon King Arena", "", ""]
	return pocket_names[index] if index >= 0 and index < pocket_names.size() else name_
func _destination_pin(name_: String) -> Dictionary:
	if not is_instance_valid(full_map): return {}
	if full_map.is_pocket_map:
		var target: = _destination_key(name_)
		for pin in full_map.pins:
			if str(pin.get("name", "")) == target: return pin
		return {}
	for pin in full_map.pins:
		if name_ == "Royal Palace" and str(pin.get("poi", "")) == "royal": return pin
		if str(pin.get("name", "")).begins_with(name_ + " ·") and (name_ == "Thornwick" and str(pin.name) == "Thornwick · Sanctuary" or str(pin.get("poi", "")) in ["city", "village"]): return pin
	return {}

func _refresh_destination_buttons() -> void :
	if not is_instance_valid(full_map): return
	if is_instance_valid(map_title_label): map_title_label.text = "THE SILENT KINGDOM · INFECTED" if full_map.survival_map else ("DEMON REALM · VOLCANIC CITY" if full_map.is_pocket_map else "THE FORGOTTEN KINGDOM")
	if is_instance_valid(map_zoom_button): map_zoom_button.text = _map_zoom_caption(full_map.overview)
	for name_ in destination_buttons:
		var actual: = _destination_key(name_)
		var btn: Button = destination_buttons[name_]
		btn.text = actual.to_upper()
		btn.visible = not actual.is_empty()
		btn.disabled = _destination_pin(name_).is_empty()
		btn.set_pressed_no_signal(selected_destination == actual and waypoint_enabled)

func set_destination(name_: String) -> void :
	var pin: = _destination_pin(name_)
	if pin.is_empty(): return
	if full_map.is_pocket_map:
		full_map.select_pin(pin);return
	var point: Vector3 = full_map.waypoint_at_world(Vector2(float(pin.x), float(pin.z)))
	set_waypoint(point, name_)
	if creator_mode:
		var y: float = last_realm.height_at(float(pin.x), float(pin.z)) if is_instance_valid(last_realm) and last_realm.has_method("height_at") else point.y
		creator_warp_target = Vector3(float(pin.x), y, float(pin.z))

func set_waypoint(position: Vector3, destination: String = "") -> void :
	selected_destination = destination
	custom_waypoint = position
	creator_warp_target = position
	waypoint_enabled = true
	_refresh_creator_warp()
	waypoint_button.disabled = false
	waypoint_changed.emit(position, true)
	update_navigation()
func clear_waypoint() -> void :
	selected_destination = ""
	waypoint_enabled = false
	_refresh_creator_warp()
	if is_instance_valid(waypoint_button): waypoint_button.disabled = true
	waypoint_changed.emit(custom_waypoint, false)
	update_navigation()
func has_waypoint() -> bool: return waypoint_enabled
func get_waypoint() -> Vector3: return custom_waypoint
func update_navigation() -> void :
	if not is_instance_valid(mini_map) or not is_instance_valid(last_realm) or not last_nav.is_finite(): return
	var goal: Vector3 = custom_waypoint if waypoint_enabled else nav_goal
	mini_map.set_route(last_nav, goal, last_realm)
	full_map.mirror_network(mini_map)
	var d: float = mini_map.route_distance
	var unit: String = "%.2f km" % (d / 1000.0) if d >= 1000 else "%d m" % roundi(d)
	distance_text.text = "◆  %s  ·  %s" % [selected_destination.to_upper() if waypoint_enabled and not selected_destination.is_empty() else ("WAYPOINT" if waypoint_enabled else "OBJECTIVE"), unit]
	if is_instance_valid(map_destination_label):
		var destination: = selected_destination.to_upper() if not selected_destination.is_empty() else ("WAYPOINT" if waypoint_enabled else "OBJECTIVE")
		map_destination_label.text = destination + "  ·  " + unit.to_upper() + (" VIA ROAD" if mini_map.path_connected else " · NO ROAD ROUTE")
	_refresh_destination_buttons()
func set_survival_map(active:bool, objectives:Array[Dictionary])->void:
	if not is_instance_valid(mini_map) or not is_instance_valid(full_map):return
	mini_map.set_survival_objectives(active,objectives)
	full_map.set_survival_objectives(active,objectives)
	# A selected infected group remains a live GPS destination. A map tap
	# on the ordinary road or other landmark retains its usual fixed waypoint.
	if active and waypoint_enabled:
		for pin in objectives:
			if str(pin.name)!=selected_destination:continue
			if int(pin.remaining)==0:clear_waypoint()
			else:
				var point:Vector3=full_map._point_for_pin(pin)
				if custom_waypoint.distance_squared_to(point)>1.0:set_waypoint(point,selected_destination)
			break
	if is_instance_valid(map_title_label) and active:map_title_label.text="THE SILENT KINGDOM · INFECTED"

func set_navigation(hero: Vector3, goal: Vector3, realm: Node, heading: float = 0.0) -> void :
	if not is_instance_valid(mini_map): return
	if last_realm != realm or last_nav.distance_to(hero) > 0.2 or nav_goal.distance_to(goal) > 0.2 or mini_map.route.is_empty():
		last_nav = hero
		nav_goal = goal
		last_realm = realm
		update_navigation()
	mini_map.heading = heading
	full_map.heading = heading

func refresh(c, b, text: String) -> void :
	var zone = c.get("zone_title")
	chapter.text = str(zone) if zone is String and not str(zone).is_empty() else c.NAMES[c.act]
	if bool(c.get("survival")):
		chapter.text = chapter.text.replace(" · SAFE", " · INFECTED").replace(" · SANCTUARY", " · INFECTED")
	var goal_text:String=str(c.goal())
	# Keep the exact original formatting, without rebuilding the split and
	# join array sixty times per second for an unchanged objective.
	if goal_text!=cached_goal_input:
		cached_goal_input=goal_text
		var fragments:=goal_text.split(" · ",false)
		cached_goal_text=fragments[0]+" · "+fragments[1]+"\n"+" · ".join(fragments.slice(2)) if fragments.size()>=3 else goal_text
	if quest.text!=cached_goal_text:quest.text=cached_goal_text


	var max_hp = b.get("max_health")
	if max_hp != null: health.max_value = maxf(1.0, float(max_hp))
	health.value = b.health
	stamina.value = b.stamina
	var mp = b.get("mana")
	var max_mp = b.get("max_mana")
	if max_mp != null: mana.max_value = maxf(1.0, float(max_mp))
	if mp != null: mana.value = float(mp)
	if is_instance_valid(hp_value): hp_value.text = "%d/%d" % [roundi(b.health), roundi(b.max_health)]
	if is_instance_valid(sta_value): sta_value.text = "%d/100" % roundi(b.stamina)
	if is_instance_valid(mp_value): mp_value.text = "%d/%d" % [roundi(b.mana), roundi(b.max_mana)]
	if b.has_method("update_resources"):
		set_skill_state("ultimate", b.ultimate_cd / b.ULTIMATE_COOLDOWN)
		set_skill_state("flask", 1.0 - b.flask_recharge / b.FLASK_RECHARGE if b.flasks <= 0 else 0.0)
	var flask_count = b.get("flasks")
	if flask_count is int: set_flasks(flask_count)
	gold.text = "◈  %d" % b.coins
	prompt.text = ("TALK · Enter Tavern" if tavern_near and text.is_empty() else text)
	if bool(c.get("chill")):
		_hide_boss();_hide_target()
		return
	var enemy:Node3D;var target:Node3D
	if b.has_method("nearest_hud_pair"):
		var pair:Array=b.nearest_hud_pair(18.0,16.0);enemy=pair[0];target=pair[1]
	else:
		enemy=b.nearest_boss(16.0) if b.has_method("nearest_boss") else null
		target=b.nearest(18.0) if b.has_method("nearest") else null
	var parent:=b.get_parent() as Node
	if is_instance_valid(parent) and "lock_target" in parent:
		var locked:Node3D=parent.lock_target
		if is_instance_valid(locked) and locked.health>0 and b.is_active_enemy(locked):target=locked
	_update_target(b,target,enemy)
	if not is_instance_valid(enemy) or enemy.health <= 0:
		_hide_boss()
		return
	var percent: = clampf(float(enemy.health) / maxf(1.0, float(enemy.max_health)) * 100.0, 0.0, 100.0)
	if boss_target_id != enemy.get_instance_id():
		boss_target_id = enemy.get_instance_id()
		boss_health.value = percent
		boss_trail.value = percent
		boss_hold = 0.0
	elif percent < boss_health.value:
		boss_trail.value = maxf(boss_trail.value, boss_health.value)
		boss_hold = 0.42
	elif percent > boss_health.value:
		boss_trail.value = percent
	boss_health.value = percent
	boss.text = str(enemy.get_meta("roster_record", {}).get("name", enemy.kind)).to_upper()
	var phase = enemy.get_meta("boss_phase", 1)
	var subtitle = str(enemy.get_meta("boss_subtitle", ""))
	if phase is int or phase is float:
		boss_phase_label.text = "PHASE %s" % str(phase)
	else: boss_phase_label.text = str(phase).to_upper()
	if not subtitle.is_empty(): boss_phase_label.text += "  ·  " + subtitle
	for node in [boss_chrome, boss, boss_phase_label, boss_trail, boss_health]: node.show()

func _hide_boss() -> void :
	for node in [boss_chrome, boss, boss_phase_label, boss_trail, boss_health]:
		if is_instance_valid(node): node.hide()
	boss_target_id = 0
	boss_hold = 0.0

func _sync_sprint_lock() -> void :
	if not is_instance_valid(joystick) or not action_buttons.has("sprint_lock"): return
	var b = action_buttons["sprint_lock"]
	if b.selected != joystick.locked:
		b.set_selected(joystick.locked)
		b.secondary = "ON" if joystick.locked else "LOCK"
		b.queue_redraw()

func _process(delta: float) -> void :
	# Creator editing and catalogue overlays occupy the lower right. While
	# either panel is open, move/flight remains active and covered battle
	# actions are hidden instead of accidentally intercepting editor touches.
	var ce:=get_parent().get_node_or_null("CreatorEditor")
	var occupied:bool=is_instance_valid(ce) and ((is_instance_valid(ce.editor_panel) and ce.editor_panel.is_visible_in_tree()) or (is_instance_valid(ce.chooser) and ce.chooser.is_visible_in_tree()))
	if occupied!=creator_panel_open:
		creator_panel_open=occupied
		if occupied:arm_open=false;power_open=false;skill_three_press_ms=0;set_aiming(false)
		_sync_control_visibility()
	_sync_sprint_lock()
	if mode == "play" and modal.is_empty():
		measure_clock += delta
		if measure_clock >= 1.0:
			measure_clock = 0.0;measured_play_fps = roundi(Engine.get_frames_per_second())
	if not is_instance_valid(boss_trail) or not boss_trail.visible: return
	boss_hold = maxf(0.0, boss_hold - delta)
	if boss_hold <= 0.0:
		boss_trail.value = move_toward(boss_trail.value, boss_health.value, delta * 45.0)

func set_aiming(value: bool) -> void :
	aimed = value and selected_class in ["mage", "elf"] and mode == "play" and not overlay_open() and not rest_context
	if is_instance_valid(aim_crosshair): aim_crosshair.visible = aimed


func set_music_source(personal: bool) -> void :
	if is_instance_valid(source_button):
		source_button.text = "PERSONAL BGM" if personal else "ORIGINAL BGM"

func set_world_clock(hour: float, phase: String) -> void :
	if is_instance_valid(clock_label):
		var h: = int(floor(hour)) % 24
		var m: = int(floor((hour - floor(hour)) * 60.0))
		clock_label.text = "%s · %02d:%02d" % [phase, h, m]
