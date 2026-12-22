class_name IntroSequence
extends Node3D
## IntroSequence — skippable original Knightbound story cinematic.
##
## Camera glides through the existing world (kingdom vista, throne
## hall, meadow, dark fortress, back to the hub) while story panels
## tell how it came to be, using the player's chosen name. No
## external assets; the title theme keeps playing underneath.

signal finished

const SHOTS: Array = [
	{"pos": Vector3(9, 4.5, 160), "look": Vector3(0, 2.8, 136),
		"title": "THE CHILL KINGDOM",
		"body": "Emberford Village wakes under a bright sky, {name}. Roads, forests and old castles wait beyond its gates."},
	{"pos": Vector3(-10, 4.2, 158), "look": Vector3(0, 2.8, 134),
		"title": "FOUR HEROES",
		"body": "Knight, Mage, Elf and Dwarf each walk their own road — sword, staff, bow and axe ready for adventure."},
	{"pos": Vector3(7, 3.2, 154), "look": Vector3(0, 2.2, 138),
		"title": "A PRINCESS IN DANGER",
		"body": "Princess Elia is missing, monsters trouble the roads, and King Aldric needs a hero he can trust."},
	{"pos": Vector3(0, 4.4, 162), "look": Vector3(0, 3, 130),
		"title": "MISSION OR CHILL",
		"body": "Take quests and rescue the princess, {name} — or ride, rest by campfires and explore in Chill Mode."},
]
const SHOT_SECONDS: float = 4.0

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
	_build_stage()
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


## Animated in-engine staging: the four original procedural
## heroes walk in place on Emberford street, jointed limbs
## swinging, while the camera glides past.
func _build_stage() -> void:
	if _stage != null and is_instance_valid(_stage):
		return
	_stage = Node3D.new()
	_stage.name = "IntroStage"
	add_child(_stage)
	_demons.clear()
	for i in 4:
		var class_id: String = ClassManager.CLASS_ORDER[i]
		var holder := Node3D.new()
		holder.position = Vector3(-3.3 + float(i) * 2.2, 0, 140)
		holder.rotation.y = PI
		_stage.add_child(holder)
		var model := ClassVisuals.build_class_model(class_id, holder, {
			"weapon_tier": 1, "armor_tier": 1})
		var loco := Locomotion.new()
		loco.setup(model)
		_demons.append([holder, loco, float(i) * 0.37])
	_hero_fig = null


func _animate_stage(delta: float) -> void:
	for entry in _demons:
		var holder := entry[0] as Node3D
		var loco := entry[1] as Locomotion
		if holder != null and is_instance_valid(holder):
			loco.update(delta, 2.4, true)
			holder.position.y = absf(sin(_time * 4.4 + float(entry[2]) * 6.0)) * 0.03

func _process(delta: float) -> void:
	if not _playing:
		return
	_time += delta
	_animate_stage(delta)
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
		AudioManager.play_sfx("intro_whoosh", -11.0)
	# Glide from this shot toward the next; gentle sway on top.
	var from_pos: Vector3 = SHOTS[index]["pos"]
	var from_look: Vector3 = SHOTS[index]["look"]
	var next_index := mini(index + 1, SHOTS.size() - 1)
	var to_pos: Vector3 = SHOTS[next_index]["pos"]
	var to_look: Vector3 = SHOTS[next_index]["look"]
	var drift := clampf(eased * 0.55, 0.0, 0.55)
	var pos := from_pos.lerp(to_pos, drift)
	pos.y += sin(_time * 0.6) * 0.14
	_camera.global_position = pos
	_camera.look_at(from_look.lerp(to_look, drift), Vector3.UP)
	# Story panel fades in/out at shot edges.
	var fade := clampf(minf(shot_time / 0.7, (SHOT_SECONDS - shot_time) / 0.7),
		0.0, 1.0)
	_panel.modulate.a = fade
