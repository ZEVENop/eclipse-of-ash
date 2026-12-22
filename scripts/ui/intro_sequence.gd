class_name IntroSequence
extends Node3D
signal finished
const SHOTS := [
	{"title":"THE FALLEN SKY","body":"Under the watching sun, our captain promised us a kingdom."},
	{"title":"THE SACRIFICE","body":"He gave the eclipse our names. Wings opened where his banner fell."},
	{"title":"THE IRON SEVERANCE","body":"The beast held my left arm. My last shard of steel bought my freedom."},
	{"title":"ECLIPSE OF ASH","body":"Wake, {name}. An iron hand. A blade cast from the bells of Emberford."}
]
const SHOT_SECONDS: float = 4.0

var _was_disabled := false
var _art := Node2D.new()
var _camera: Camera3D
var _layer: CanvasLayer
var _title_label: Label
var _body_label: Label
var _panel: PanelContainer
var _dots_label: Label
var _time: float = 0.0
var _shot_index: int = -1
var _playing: bool = false
var _player_camera: Camera3D
var _stage: Node3D
var _demons: Array = []
var _hero_fig: Node3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_camera = Camera3D.new()
	_camera.name = "IntroCamera"
	_camera.far = 700.0
	_camera.fov = 62.0
	add_child(_camera)
	_build_ui()
	visible = false
	_layer.visible = false


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 32
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	_layer.add_child(_art)
	_art.draw.connect(_paint)
	# Letterbox bars for the cinematic feel.
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color(0, 0, 0, 0.88)
		bar.set_anchors_preset(
			Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		bar.offset_bottom = 64 if top else 0
		bar.offset_top = 0 if top else -64
		_layer.add_child(bar)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", MenuStyle.panel())
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.position = Vector2(-460, -268)
	_panel.size = Vector2(920, 168)
	_layer.add_child(_panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	_panel.add_child(vbox)
	_title_label = MenuStyle.make_label("", 34, MenuStyle.GOLD)
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_title_label)
	_body_label = MenuStyle.make_label("", 24)
	_body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_body_label)
	_dots_label = MenuStyle.make_label("", 22, Color(1, 1, 1, 0.65))
	_dots_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_dots_label.position = Vector2(-100, 76)
	_dots_label.size = Vector2(200, 34)
	_dots_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_layer.add_child(_dots_label)
	var skip := MenuStyle.make_button("Skip ▸▸", 22, 52)
	skip.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	skip.position = Vector2(-176, 76)
	skip.size = Vector2(152, 52)
	skip.pressed.connect(skip_intro)
	_layer.add_child(skip)


func play(player_camera: Camera3D) -> void:
	_play_shots(player_camera)


func _play_shots(player_camera: Camera3D) -> void:
	_was_disabled = get_viewport().disable_3d
	_player_camera = player_camera
	_time = 0.0
	_shot_index = -1
	_playing = true
	visible = true
	_layer.visible = true
	GameState.controls_locked = true
	_camera.make_current()
	var cycle := get_tree().get_first_node_in_group("day_night")
	if cycle != null and cycle.has_method("set_time_hours"):
		cycle.set_time_hours(10.0) # Graphics Light morning
	get_viewport().disable_3d = true
	AudioManager.play_sfx("intro_whoosh", -7.0)


func _unhandled_input(event: InputEvent) -> void:
	# Tap / click anywhere skips the cutscene.
	if _playing and ((event is InputEventScreenTouch and event.pressed)
			or (event is InputEventMouseButton and event.pressed)):
		skip_intro()


func skip_intro() -> void:
	if _playing:
		_finish()


func is_playing() -> bool:
	return _playing


func current_shot() -> int:
	return _shot_index


func _finish() -> void:
	_playing = false
	get_viewport().disable_3d = _was_disabled
	# Graphics Light: gameplay begins in bright clean morning.
	var cycle := get_tree().get_first_node_in_group("day_night")
	if cycle != null and cycle.has_method("set_time_hours"):
		cycle.set_time_hours(10.0)
	if _stage != null and is_instance_valid(_stage):
		_stage.queue_free()
	_stage = null
	_demons.clear()
	visible = false
	_layer.visible = false
	if _player_camera != null:
		_player_camera.make_current()
	finished.emit()


func _process(delta: float) -> void:
	if not _playing:
		return
	_time += delta
	_art.queue_redraw()
	var total := SHOT_SECONDS * SHOTS.size()
	if _time >= total:
		_finish()
		return
	var index := mini(int(_time / SHOT_SECONDS), SHOTS.size() - 1)
	var shot_time := fposmod(_time, SHOT_SECONDS)
	var t := clampf(shot_time / SHOT_SECONDS, 0.0, 1.0)
	var eased := t * t * (3.0 - 2.0 * t)
	if index != _shot_index:
		_shot_index = index
		_title_label.text = GameState.format_text(SHOTS[index]["title"])
		_body_label.text = GameState.format_text(SHOTS[index]["body"])
		var dots := ""
		for i in SHOTS.size():
			dots += "● " if i == index else "○ "
		_dots_label.text = dots
		AudioManager.play_sfx(["intro_whoosh","demon_roar","block_clang","power_slash"][index], -11.0)
	# Story panel fades in/out at shot edges.
	var fade := clampf(minf(shot_time / 0.7, (SHOT_SECONDS - shot_time) / 0.7),
		0.0, 1.0)
	_panel.modulate.a = fade

func _paint() -> void:
	var size := get_viewport().get_visible_rect().size
	_art.draw_set_transform(Vector2.ZERO,0,size/Vector2(1280,720))
	var t := fposmod(_time,SHOT_SECONDS)/SHOT_SECONDS
	var ink := Color("090913")
	var sky := Color("171629").lerp(Color("7c2829"),0.35+0.25*sin(_time))
	_art.draw_rect(Rect2(0,0,1280,720),sky)
	var sun := Vector2(620+80*t,226)
	for i in range(8,0,-1):
		_art.draw_circle(sun,119+i*18,Color(1,0.23,0.05,0.032))
	_art.draw_circle(sun,122,Color("df5428"))
	_art.draw_circle(sun+Vector2(-46+44*t,-9),112,ink)
	for layer in 2:
		for i in range(-1,10):
			var x := i*170.0-t*(40+layer*75)
			var y := 290+layer*76+sin(i*5.1)*54
			_art.draw_colored_polygon(PackedVector2Array([Vector2(x-180,540),Vector2(x-35,y),Vector2(x-44,y-58),Vector2(x,y+5),Vector2(x+45,y-65),Vector2(x+38,y),Vector2(x+175,540)]),Color("2a1b29") if layer==0 else ink)
			if layer==0:
				var h := 10.0*smoothstep(0.1,0.7,t)
				_art.draw_colored_polygon(PackedVector2Array([Vector2(x-27,y+35),Vector2(x,y+34-h),Vector2(x+27,y+35),Vector2(x,y+36+h)]),Color("e58948"))
				_art.draw_line(Vector2(x,y+35-h),Vector2(x,y+35+h),ink,5)
	if _shot_index>0:
		var o := Vector2(640,310+(1-t)*54 if _shot_index==3 else 310)
		_art.draw_circle(o,24,ink)
		for side in [-1,1]:
			var v := Vector2(side,1)
			_art.draw_line(o+Vector2(0,90),o+v*Vector2(38,184),ink,25)
			if _shot_index==1:
				_art.draw_colored_polygon(PackedVector2Array([o,o+v*Vector2(260,-174)*t,o+v*Vector2(198,-50)*t,o+v*Vector2(246,18)*t,o+v*Vector2(111,21)*t,o+Vector2(0,90)]),ink)
				for i in 3:
					_art.draw_line(Vector2(640+side*(110+i*118),436),Vector2(640+side*(205+i*118),459),ink,29)
		_art.draw_line(o,o+Vector2(0,110),ink,60)
		if _shot_index==2:
			var jaw := o+Vector2(-140-200*maxf(0,t-0.7),45)
			_art.draw_circle(jaw,62,ink)
			_art.draw_circle(jaw+Vector2(27,-20),6,Color.ORANGE_RED)
			_art.draw_line(o+Vector2(0,30),o+Vector2(-105 if t<0.7 else -40,45),ink,19)
			_art.draw_line(o+Vector2(35,65),o+Vector2(-75,25-86*absf(sin(t*10))),Color.SILVER,10)
			if absf(t-0.62)<0.03:
				_art.draw_rect(Rect2(0,0,1280,720),Color(0.85,0.12,0.06,0.38))
		if _shot_index==3:
			for i in 6:
				_art.draw_line(o+Vector2(-29+i*2,32+i*12),o+Vector2(-48+i*2,34+i*12),Color.SLATE_GRAY,10)
			_art.draw_line(o+Vector2(25,68),o+Vector2(143,-156),Color("899099"),33)
			for i in 92:
				var p := Vector2((i*137)%1280,fposmod(i*79+_time*560,720))
				_art.draw_line(p,p+Vector2(-6,23),Color(0.76,0.82,1,0.27),1.5)
