class_name CharacterSelect
extends CanvasLayer
## CharacterSelect — choose Knight / Mage / Elf / Dwarf after name
## entry. Rotating 3D preview (own SubViewport world), stat bars,
## starting weapon/abilities, big touch arrows + tap cards, drag
## to spin the model, Confirm / Back.

signal confirmed(class_id: String)
signal back_requested

const STAT_ROWS: Array = [
	["hp", "HP", Color(0.88, 0.3, 0.3)],
	["dmg", "DMG", Color(0.95, 0.6, 0.25)],
	["agi", "AGI", Color(0.4, 0.85, 0.45)],
	["mana", "MANA", Color(0.4, 0.6, 1.0)],
]

var selected_class: String = "knight"

var _hero_name: String = "Knight"
var _index: int = 0
var _holder: Node3D
const FRONT_YAW := PI + deg_to_rad(15.0) # models face -Z; holder PI faces camera
var _yaw: float = FRONT_YAW
var _drag_yaw: float = 0.0
var _dragging: bool = false
var _idle_time: float = 0.0
var _name_label: Label
var _subtitle_label: Label
var _desc_label: Label
var _weapon_label: Label
var _ability_label: Label
var _confirm_button: Button
var _card_buttons: Dictionary = {}
var _segments: Dictionary = {}


func _ready() -> void:
	layer = 31
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func open(hero_name: String) -> void:
	_hero_name = hero_name
	visible = true
	select_class(selected_class)


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


func select_class(class_id: String) -> void:
	if not ClassManager.is_valid_class(class_id):
		class_id = "knight"
	selected_class = class_id
	_index = ClassManager.CLASS_ORDER.find(class_id)
	_yaw = FRONT_YAW
	_drag_yaw = 0.0
	_idle_time = 0.0
	_refresh()


func cycle(direction: int) -> void:
	_index = wrapi(_index + direction, 0, ClassManager.CLASS_ORDER.size())
	selected_class = ClassManager.CLASS_ORDER[_index]
	_yaw = FRONT_YAW
	_drag_yaw = 0.0
	_idle_time = 0.0
	AudioManager.play_sfx("ui_hover", -8.0)
	_refresh()


func _process(delta: float) -> void:
	if not visible or _holder == null:
		return
	_idle_time += delta
	# Gentle sway only: NEVER spin to the back. The player must
	# always see the front (tabard/shield/sword), not a grey back.
	var sway := sin(_idle_time * 0.7) * deg_to_rad(11.0)
	_holder.rotation.y = FRONT_YAW + sway + _drag_yaw
	_holder.position.y = sin(_idle_time * 1.8) * 0.025


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_left"):
		cycle(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		cycle(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		_confirm()
		get_viewport().set_input_as_handled()


func _confirm() -> void:
	AudioManager.play_sfx("class_select", -5.0)
	confirmed.emit(selected_class)


# ------------------------------------------------------------------
# Layout
# ------------------------------------------------------------------

func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.08, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MenuStyle.panel())
	# Responsive full-rect panel (v0.5.4): Begin button was
	# pushed off phone screens by the fixed 1180x700 panel.
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 18
	panel.offset_top = 10
	panel.offset_right = -18
	panel.offset_bottom = -10
	add_child(panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)
	vbox.add_child(MenuStyle.make_title_label("Choose Your Class", 34))

	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(content)

	# Left: arrows + 3D preview.
	var preview_row := HBoxContainer.new()
	preview_row.add_theme_constant_override("separation", 8)
	content.add_child(preview_row)
	var prev_button := MenuStyle.make_button("◀", 34, 64)
	prev_button.custom_minimum_size = Vector2(64, 64)
	prev_button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	prev_button.pressed.connect(func() -> void: cycle(-1))
	preview_row.add_child(prev_button)
	preview_row.add_child(_build_preview())
	var next_button := MenuStyle.make_button("▶", 34, 64)
	next_button.custom_minimum_size = Vector2(64, 64)
	next_button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	next_button.pressed.connect(func() -> void: cycle(1))
	preview_row.add_child(next_button)

	# Right: name, description, stat bars, gear, confirm.
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(info)
	_name_label = MenuStyle.make_label("", 38, MenuStyle.GOLD)
	info.add_child(_name_label)
	_subtitle_label = MenuStyle.make_label("", 20,
		Color(1, 1, 1, 0.8))
	_subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(_subtitle_label)
	_desc_label = MenuStyle.make_label("", 19, MenuStyle.PARCHMENT)
	_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_label.custom_minimum_size = Vector2(0, 44)
	info.add_child(_desc_label)
	for row in STAT_ROWS:
		info.add_child(_build_stat_row(row[0], row[1], row[2]))
	_weapon_label = MenuStyle.make_label("", 20, MenuStyle.PARCHMENT)
	_weapon_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(_weapon_label)
	_ability_label = MenuStyle.make_label("", 20,
		Color(0.75, 0.9, 1.0))
	_ability_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(_ability_label)

	# Bottom: tap cards for every class.
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 12)
	vbox.add_child(cards)
	for class_id in ClassManager.CLASS_ORDER:
		var def := ClassManager.class_def(class_id)
		var card := MenuStyle.make_button(
			"%s  %s" % [def["icon"], def["name"]], 24, 48)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var captured := class_id
		card.pressed.connect(func() -> void: select_class(captured))
		cards.add_child(card)
		_card_buttons[class_id] = card

	# Bottom row: Back + big Confirm.
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	vbox.add_child(buttons)
	var back_button := MenuStyle.make_button("Back", 22, 50)
	back_button.custom_minimum_size = Vector2(170, 50)
	back_button.pressed.connect(func() -> void:
		close()
		back_requested.emit())
	buttons.add_child(back_button)
	_confirm_button = MenuStyle.make_button("Confirm  ▸", 27, 50)
	_confirm_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_button.pressed.connect(_confirm)
	buttons.add_child(_confirm_button)


func _build_stat_row(stat_id: String, label_text: String,
		color: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var label := MenuStyle.make_label(label_text, 19, color)
	label.custom_minimum_size = Vector2(86, 0)
	row.add_child(label)
	var segments: Array = []
	for i in 10:
		var segment := ColorRect.new()
		segment.custom_minimum_size = Vector2(28, 13)
		segment.color = Color(1, 1, 1, 0.14)
		row.add_child(segment)
		segments.append(segment)
	_segments[stat_id] = {"color": color, "rects": segments}
	return row


func _build_preview() -> SubViewportContainer:
	var container := SubViewportContainer.new()
	container.custom_minimum_size = Vector2(430, 360)
	container.stretch = true
	container.gui_input.connect(_on_preview_gui_input)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(430, 360)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(viewport)

	var root := Node3D.new()
	root.name = "PreviewRoot"
	viewport.add_child(root)
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.10, 0.09, 0.14)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(1.0, 0.92, 0.82)
	environment.ambient_light_energy = 0.95
	env.environment = environment
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 28, 0)
	sun.light_color = Color(1.0, 0.84, 0.62) # warm key light
	sun.light_energy = 1.7
	sun.shadow_enabled = false
	root.add_child(sun)
	var fill := OmniLight3D.new()
	fill.position = Vector3(-1.8, 2.0, 3.0)
	fill.light_color = Color(1.0, 0.88, 0.7)
	fill.light_energy = 1.3
	fill.omni_range = 8.0
	root.add_child(fill)
	# Stone pedestal with a gold ring.
	var pedestal := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.72
	disc.bottom_radius = 0.86
	disc.height = 0.16
	disc.radial_segments = 28
	disc.material = PixelMaterials.named("stone_brick",
		Vector3.ONE, Color(0.85, 0.85, 0.9))
	pedestal.mesh = disc
	pedestal.position = Vector3(0, -0.08, 0)
	root.add_child(pedestal)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.64
	torus.outer_radius = 0.74
	torus.rings = 36
	torus.ring_segments = 10
	torus.material = PixelMaterials.named("gold")
	ring.mesh = torus
	ring.rotation.x = 0.0
	ring.position = Vector3(0, 0.015, 0)
	root.add_child(ring)
	_holder = Node3D.new()
	_holder.name = "ModelHolder"
	root.add_child(_holder)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.08, 3.05)
	camera.fov = 40.0
	# Built before the container enters the tree: set the slight
	# downward pitch directly instead of look_at.
	camera.rotation_degrees = Vector3(-2.0, 0, 0)
	root.add_child(camera)
	return container


func _on_preview_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_dragging = (event as InputEventMouseButton).pressed
	elif event is InputEventMouseMotion and _dragging:
		_drag_yaw = clampf(_drag_yaw + (event as InputEventMouseMotion).relative.x * 0.012, -0.95, 0.95)
	# Touch arrives as emulated mouse; handling ScreenTouch/Drag
	# too would rotate the preview at double speed.


func _refresh() -> void:
	var def := ClassManager.class_def(selected_class)
	_name_label.text = "%s  %s" % [def["icon"], def["name"]]
	_subtitle_label.text = "%s the %s — %s" % [_hero_name,
		def["name"], def["epithet"]]
	_desc_label.text = String(def["desc"])
	_weapon_label.text = "⚔ %s · Attack: %s" % [
		def["weapon"], def["attack_name"]]
	_ability_label.text = "%s Ability (G / POW): %s — %s" % [
		def["ability_icon"], def["ability_name"], def["ability_desc"]]
	_confirm_button.text = "Begin as %s the %s  ▸" % [_hero_name,
		def["name"]]
	for stat_id in _segments:
		var entry: Dictionary = _segments[stat_id]
		var value := int(def["bars"][stat_id])
		var rects: Array = entry["rects"]
		for i in rects.size():
			(rects[i] as ColorRect).color = entry["color"] \
				if i < value else Color(1, 1, 1, 0.14)
	for class_id in _card_buttons:
		MenuStyle.set_button_active(_card_buttons[class_id],
			class_id == selected_class)
	# Rebuild the preview model (aspirational armour for the shot).
	if _holder != null:
		for child in _holder.get_children():
			_holder.remove_child(child)
			child.queue_free()
		# Uniform large framing (dwarf scaled up to match).
		var heights := {"knight": 1.82, "mage": 1.80, "elf": 1.82, "dwarf": 1.48}
		var frame_scale := clampf(1.82 / float(heights.get(selected_class, 1.82)), 1.0, 1.22)
		_holder.scale = Vector3.ONE * frame_scale
		ClassVisuals.build_class_model(selected_class, _holder, {
			"weapon_tier": 1,
			"armor_tier": 3 if selected_class == "knight" else 1,
		})
