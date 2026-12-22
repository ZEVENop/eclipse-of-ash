extends CanvasLayer
signal action(name:String)
signal start_game(chill:bool, intro:bool)
signal skip_intro
signal ending(choice:String)
var root:Control
var menu:Control
var play:Control
var cinema:Control
var ending_view:Control
var title:Label
var sub:Label
var progress:ProgressBar
var chapter:Label
var quest:Label
var health:ProgressBar
var stamina:ProgressBar
var gold:Label
var prompt:Label
var boss:Label
var boss_health:ProgressBar
var ending_title:Label
var ending_body:Label
var directions:Dictionary={}
var guard_held:=false
var mode:="menu"
var ui_theme:Theme
var font_color:=Color("#e9dcc0")
var violet:=Color("#141325")
var bronze:=Color("#b99764")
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
	var pressed:=flat.duplicate()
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
	switch("menu")
func container() -> Control:
	var c:=Control.new()
	root.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return c
func panel(parent:Node, color:Color, pos:Vector2, sz:Vector2) -> ColorRect:
	var r:=ColorRect.new()
	parent.add_child(r)
	r.position=pos
	r.size=sz
	r.color=color
	r.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return r
func label(parent:Node,value:String,pos:Vector2,sz:Vector2,font_size:int=16,align:int=HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l:=Label.new()
	parent.add_child(l)
	l.position=pos
	l.size=sz
	l.text=value
	l.horizontal_alignment=align
	l.add_theme_font_size_override("font_size",font_size)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l
func button(parent:Node,value:String,pos:Vector2,sz:Vector2,method:Callable) -> Button:
	var b:=Button.new()
	parent.add_child(b)
	b.position=pos
	b.size=sz
	b.text=value
	b.focus_mode=Control.FOCUS_NONE
	b.pressed.connect(method)
	return b
func bar(parent:Node, pos:Vector2,sz:Vector2,col:Color) -> ProgressBar:
	var p:=ProgressBar.new()
	parent.add_child(p)
	p.position=pos
	p.size=sz
	p.show_percentage=false
	p.add_theme_font_size_override("font_size",1)
	p.value=100
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var bg:=StyleBoxFlat.new()
	bg.bg_color=Color(0.04,0.02,0.08,0.7)
	bg.border_color=Color("#78634c")
	bg.set_border_width_all(1)
	var fill:=StyleBoxFlat.new()
	fill.bg_color=col
	p.add_theme_stylebox_override("background",bg)
	p.add_theme_stylebox_override("fill",fill)
	return p
func make_menu() -> void:
	menu=container()
	panel(menu,Color(0.012,0.012,0.035,0.55),Vector2(0,0),Vector2(960,540))
	label(menu,"A  S U R R E A L  D A R K  F A N T A S Y",Vector2(0,77),Vector2(960,30),17,HORIZONTAL_ALIGNMENT_CENTER)
	var big:=label(menu,"E C L I P S E   O F   A S H",Vector2(0,115),Vector2(960,90),48,HORIZONTAL_ALIGNMENT_CENTER)
	big.add_theme_color_override("font_color",Color("#f1d5a4"))
	label(menu,"Beneath the Watching Sun, nothing dies cleanly.",Vector2(0,210),Vector2(960,35),19,HORIZONTAL_ALIGNMENT_CENTER)
	button(menu,"NEW GAME  ·  THE BETRAYAL",Vector2(330,265),Vector2(300,47),func():start_game.emit(false,true))
	button(menu,"MISSION  ·  ENTER THORNWICK",Vector2(330,321),Vector2(300,43),func():start_game.emit(false,false))
	button(menu,"CHILL  ·  WALK THE FORGOTTEN REALM",Vector2(330,372),Vector2(300,43),func():start_game.emit(true,false))
	label(menu,"RETRO REBUILD   ·   GODOT 4 / BLENDER",Vector2(0,486),Vector2(960,28),14,HORIZONTAL_ALIGNMENT_CENTER)
func make_play() -> void:
	play=container()
	panel(play,Color(0.012,0.01,0.035,0.64),Vector2(10,10),Vector2(420,102))
	chapter=label(play,"",Vector2(23,15),Vector2(398,25),18)
	chapter.add_theme_color_override("font_color",Color("#f0ca90"))
	quest=label(play,"",Vector2(23,43),Vector2(400,25),13)
	label(play,"VITALITY",Vector2(23,73),Vector2(85,20),11)
	health=bar(play,Vector2(110,78),Vector2(150,8),Color("#c94450"))
	label(play,"STAMINA",Vector2(23,92),Vector2(85,20),11)
	stamina=bar(play,Vector2(110,96),Vector2(150,7),Color("#9bbf7b"))
	gold=label(play,"◈ 0",Vector2(779,16),Vector2(110,30),20,HORIZONTAL_ALIGNMENT_RIGHT)
	button(play,"♪",Vector2(907,12),Vector2(42,39),func():action.emit("sound"))
	boss=label(play,"",Vector2(250,126),Vector2(460,23),14,HORIZONTAL_ALIGNMENT_CENTER)
	boss_health=bar(play,Vector2(300,152),Vector2(360,8),Color("#b55d90"))
	prompt=label(play,"",Vector2(108,336),Vector2(744,45),17,HORIZONTAL_ALIGNMENT_CENTER)
	for k in ["up","left","down","right"]:
		var p:Vector2={"up":Vector2(70,365),"left":Vector2(17,423),"down":Vector2(70,423),"right":Vector2(123,423)}[k]
		var b:=button(play,{"up":"▲","left":"◀","down":"▼","right":"▶"}[k],p,Vector2(49,53),func():pass)
		b.add_theme_font_size_override("font_size",22)
		b.button_down.connect(func():directions[k]=true)
		b.button_up.connect(func():directions[k]=false)
	for a in ["bolt","cannon","guard","strike","roll","mount","talk","view","sheathe"]:
		var p:Vector2={"bolt":Vector2(753,350),"cannon":Vector2(819,350),"guard":Vector2(885,350),"strike":Vector2(819,397),"roll":Vector2(753,397),"mount":Vector2(753,447),"talk":Vector2(819,447),"view":Vector2(885,447),"sheathe":Vector2(685,447)}[a]
		var size_:Vector2=Vector2(125,44) if a=="strike" else Vector2(64,42)
		var b:=button(play,a.to_upper(),p,size_,func():action.emit(a))
		b.add_theme_font_size_override("font_size",11)
		if a=="guard":
			b.button_down.connect(func():guard_held=true)
			b.button_up.connect(func():guard_held=false)
	label(play,"WASD · SPACE strike · Q bolt · E cannon · Shift roll · M mount · F interact · V view",Vector2(185,510),Vector2(615,20),10,HORIZONTAL_ALIGNMENT_CENTER)
func make_cinema() -> void:
	cinema=container()
	panel(cinema,Color(0.006,0.004,0.015,1),Vector2(0,0),Vector2(960,58))
	panel(cinema,Color(0.006,0.004,0.015,1),Vector2(0,450),Vector2(960,90))
	title=label(cinema,"",Vector2(190,14),Vector2(580,30),25,HORIZONTAL_ALIGNMENT_CENTER)
	sub=label(cinema,"",Vector2(35,465),Vector2(890,48),19,HORIZONTAL_ALIGNMENT_CENTER)
	sub.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	progress=bar(cinema,Vector2(90,528),Vector2(780,3),bronze)
	button(cinema,"SKIP INTRO",Vector2(810,11),Vector2(135,36),func():skip_intro.emit())
func make_ending() -> void:
	ending_view=container()
	panel(ending_view,Color(0.012,0.01,0.03,0.78),Vector2(0,0),Vector2(960,540))
	ending_title=label(ending_view,"",Vector2(0,118),Vector2(960,56),34,HORIZONTAL_ALIGNMENT_CENTER)
	ending_body=label(ending_view,"",Vector2(130,186),Vector2(700,65),20,HORIZONTAL_ALIGNMENT_CENTER)
	ending_body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	button(ending_view,"SHATTER THE WATCHING SUN",Vector2(330,270),Vector2(300,48),func():ending.emit("freedom"))
	button(ending_view,"CLAIM THE IRON THRONE",Vector2(330,330),Vector2(300,48),func():ending.emit("throne"))
	button(ending_view,"RETURN TO TITLE",Vector2(330,413),Vector2(300,48),func():get_tree().reload_current_scene())
func finish(dead:bool, choice:String="") -> void:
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
func cinematic(t:String,s:String,seconds:float) -> void:
	title.text=t
	sub.text=s
	progress.value=seconds/75.0*100.0
func move_axis() -> Vector2:
	return Vector2(float(directions.get("right",false))-float(directions.get("left",false)),float(directions.get("down",false))-float(directions.get("up",false)))
func refresh(c,b, text:String) -> void:
	chapter.text=c.NAMES[c.act]
	quest.text=c.goal()
	health.value=b.health
	stamina.value=b.stamina
	gold.text="◈  %d" % b.coins
	prompt.text=text
	var enemy=b.nearest(7)
	boss.visible=enemy!=null and enemy.kind!="ashborn"
	boss_health.visible=boss.visible
	if boss.visible:
		boss.text={"fiend":"THE UMBRAL HELIAC","warden":"ASTRAL WARDEN","regent":"THE HOLLOW REGENT"}.get(enemy.kind,"")
		boss_health.value=enemy.health/enemy.max_health*100.0
