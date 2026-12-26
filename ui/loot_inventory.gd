extends Control


signal dismissed
var economy: Node3D
var list: VBoxContainer
var title: Label
var description: Label
var feedback: Label
var guide_mode: = false
var guide_button: Button
var close_button: Button
var scroll: ScrollContainer
var bag_panel: Panel
var divider: HSeparator
var feedback_slot: Control
var footer: HBoxContainer
var focused_item: = ""
var icon_cache:Dictionary={}
const SERIF=preload("res://assets/maps/atlas_serif.ttf")
const GOLD: = Color("#e2c9a5")
const SOFT: = Color("#c1b7a8")
const ROW_BG: = Color("#292825")
const SURVIVAL_RECIPES: = ["survivor_sword", "field_armor"]

func bind(e: Node3D) -> void :
	economy = e
	name = "LootBagModal"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade: = ColorRect.new()
	shade.color = Color(.018,.017,.016,.88)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bag_panel = Panel.new()
	bag_panel.name = "ViewportBoundBag"
	var panel_style: = StyleBoxFlat.new()
	panel_style.bg_color = Color("#1a1918")
	panel_style.border_color = Color("#a88c62")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(4)
	panel_style.content_margin_left = 15
	panel_style.content_margin_right = 15
	panel_style.content_margin_top = 12
	panel_style.content_margin_bottom = 12
	bag_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(bag_panel)
	title = Label.new()
	title.name = "BagHeading"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size",24)
	title.add_theme_font_override("font",SERIF)
	title.add_theme_color_override("font_color", GOLD)
	bag_panel.add_child(title)
	description = Label.new()
	description.name = "BagModeDescription"
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	description.add_theme_font_size_override("font_size", 13)
	description.add_theme_color_override("font_color", SOFT)
	bag_panel.add_child(description)
	description.clip_text = true
	description.max_lines_visible = 2
	divider = HSeparator.new()
	bag_panel.add_child(divider)
	scroll = ScrollContainer.new()
	scroll.name = "BagListScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.custom_minimum_size = Vector2.ZERO
	bag_panel.add_child(scroll)
	list = VBoxContainer.new()
	list.name = "BagRows"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)


	feedback_slot = Control.new()
	feedback_slot.name = "BagFeedbackSlot"
	feedback_slot.custom_minimum_size = Vector2(0, 35)
	feedback_slot.clip_contents = true
	bag_panel.add_child(feedback_slot)
	feedback = Label.new()
	feedback.name = "BagFeedback"
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	feedback.clip_text = true
	feedback.max_lines_visible = 2
	feedback.add_theme_font_size_override("font_size", 13)
	feedback.add_theme_color_override("font_color", GOLD)
	feedback_slot.add_child(feedback)
	feedback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	footer = HBoxContainer.new()
	footer.name = "BagFixedFooter"
	footer.add_theme_constant_override("separation", 10)
	bag_panel.add_child(footer)
	guide_button = Button.new()
	guide_button.name = "BagItemGuide"
	guide_button.text = "ITEM GUIDE"
	guide_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	guide_button.custom_minimum_size = Vector2(0, 44)
	guide_button.focus_mode = Control.FOCUS_NONE
	guide_button.add_theme_font_size_override("font_size",15)
	_style_item_button(guide_button)
	guide_button.pressed.connect(_toggle_guide)
	footer.add_child(guide_button)
	close_button = Button.new()
	close_button.name = "CloseBag"
	close_button.text = "CLOSE BAG"
	close_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_button.custom_minimum_size = Vector2(0, 44)
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.add_theme_font_size_override("font_size",15)
	_style_item_button(close_button)
	close_button.pressed.connect(_dismiss_bag)
	footer.add_child(close_button)
	resized.connect(_fit_panel)
	get_viewport().size_changed.connect(_fit_panel)
	call_deferred("_fit_panel")

func _fit_panel() -> void :
	if not is_instance_valid(bag_panel): return



	var available: = size
	if available.x < 1.0 or available.y < 1.0: available = get_viewport_rect().size
	var w: = minf(850.0, available.x - 36.0)
	var h: = minf(510.0, available.y - 32.0)
	bag_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	bag_panel.position = (available - Vector2(w, h)) * 0.5
	bag_panel.size = Vector2(w, h)



	var inner: = w - 30.0
	title.position = Vector2(15, 9);title.size = Vector2(inner, 32)
	description.position = Vector2(15, 42);description.size = Vector2(inner, 33)
	divider.position = Vector2(15, 78);divider.size = Vector2(inner, 2)
	scroll.position = Vector2(15, 84);scroll.size = Vector2(inner, maxf(40, h - 200.0))
	feedback_slot.position = Vector2(15, h - 109.0);feedback_slot.size = Vector2(inner, 34)
	footer.position = Vector2(15, h - 68.0);footer.size = Vector2(inner, 54)

func _is_survival() -> bool:
	if not is_instance_valid(economy) or not is_instance_valid(economy.game): return false
	var mode = economy.game.get("survival")
	if is_instance_valid(mode) and bool(mode.active): return true
	return bool(economy.game.battle.get("survival_mode"))

func _dismiss_bag() -> void :
	guide_mode = false
	focused_item = ""
	scroll.scroll_vertical = 0
	dismissed.emit()

func _toggle_guide() -> void :
	guide_mode = not guide_mode
	focused_item = ""
	refresh("", false)

func _open_source(id: String) -> void :
	guide_mode = true
	focused_item = id
	refresh("", false)

func _clear_rows() -> void :
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()

func _label(value: String, font_size: int = 14, color: Color = Color("#e8dfcf")) -> Label:
	var node: = Label.new()
	node.text = value
	node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	return node

func item_icon(id:String)->Texture2D:
	if icon_cache.has(id):return icon_cache[id]
	var path:="res://assets/loot_icons/"+id+".png"
	if not ResourceLoader.exists(path, "Texture2D"):return null
	var texture:=load(path) as Texture2D
	if is_instance_valid(texture):icon_cache[id]=texture
	return texture

func _icon(row:HBoxContainer,id:String)->void:
	var frame:=PanelContainer.new()
	frame.name="Icon_"+id
	frame.custom_minimum_size=Vector2(54,54)
	frame.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var box:=StyleBoxFlat.new()
	box.bg_color=Color("#161716")
	box.border_color=Color("#725d45")
	box.set_border_width_all(1);box.set_corner_radius_all(3)
	box.content_margin_left=2;box.content_margin_right=2
	box.content_margin_top=2;box.content_margin_bottom=2
	frame.add_theme_stylebox_override("panel",box)
	row.add_child(frame)
	var icon:=TextureRect.new()
	icon.name="ItemImage"
	icon.texture=item_icon(id)
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	icon.custom_minimum_size=Vector2(48,48)
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_child(icon)

func _section(value: String) -> void :
	var heading: = _label(value, 15, GOLD)
	heading.custom_minimum_size.y = 23
	list.add_child(heading)

func _row(id: String, height: float = 44.0) -> HBoxContainer:
	var wrap: = PanelContainer.new()
	wrap.name = "Row_" + id
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style: = StyleBoxFlat.new()
	style.bg_color = ROW_BG
	style.set_corner_radius_all(4)
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	style.content_margin_left = 8
	style.content_margin_right = 8
	wrap.add_theme_stylebox_override("panel", style)
	list.add_child(wrap)
	var row: = HBoxContainer.new()
	row.name = "Actions_" + id
	row.custom_minimum_size.y = height
	row.add_theme_constant_override("separation", 8)
	wrap.add_child(row)
	return row

func _style_item_button(b:Button)->void:
	for state in ["normal","hover","pressed"]:
		var sb:=StyleBoxFlat.new()
		sb.bg_color=Color("#35322d") if state=="normal" else Color("#564735")
		sb.border_color=Color("#8c7a61") if state=="normal" else Color("#d0b68a")
		sb.set_border_width_all(1);sb.set_corner_radius_all(3)
		sb.content_margin_left=5;sb.content_margin_right=5
		sb.content_margin_top=4;sb.content_margin_bottom=4
		b.add_theme_stylebox_override(state,sb)
	b.add_theme_color_override("font_color",Color("#e5d8c3"))

func _row_button(row: HBoxContainer, id: String, caption: String, w: float, callback: Callable) -> Button:
	var b: = Button.new()
	b.name = id
	b.text = caption
	b.custom_minimum_size = Vector2(w, 38)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",13)
	_style_item_button(b)
	b.pressed.connect(callback)
	row.add_child(b)
	return b

func _spacer(row: HBoxContainer, w: float) -> void :
	var gap: = Control.new()
	gap.custom_minimum_size.x = w
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)

func _survival_drop_keys() -> Dictionary:


	var sources: Dictionary = {}
	for kind in ["zombie", "skeleton"]:
		var found: Dictionary = economy.reward_for(kind, 1, true)
		for id in found:
			if not sources.has(id): sources[id] = []
			sources[id].append("Infected zombies" if kind == "zombie" else "Risen skeletons")
	return sources

func _survival_source(id: String, sources: Dictionary) -> String:
	var lines: Array[String] = []
	if sources.has(id): lines.append("Drops: " + ", ".join(sources[id]) + ".")
	if id in SURVIVAL_RECIPES:
		var costs: Array[String] = []
		for material in economy.RECIPES[id]:
			costs.append("%d × %s" % [economy.RECIPES[id][material], economy.name_of(material)])
		lines.append("Field crafting: " + ", ".join(costs) + ".")
	if lines.is_empty():
		lines.append("Not in the current infected loot or field-crafting tables. Existing recovered supplies can still be used.")
	return "\n".join(lines)

func _guide_keys(survival: bool, sources: Dictionary) -> Array:
	if not survival: return economy.ITEMS.keys()
	var keys: Dictionary = {}
	for id in sources: keys[id] = true
	for id in SURVIVAL_RECIPES:
		keys[id] = true
		for mat in economy.RECIPES[id]: keys[mat] = true
	for id in economy.bag: keys[id] = true
	var result: Array = []
	for id in economy.ITEMS:
		if keys.has(id): result.append(id)
	return result

func _guide_list(survival: bool) -> void :
	var sources: = _survival_drop_keys() if survival else {}
	var ids: Array = [focused_item] if not focused_item.is_empty() else _guide_keys(survival, sources)
	for id in ids:
		if not economy.ITEMS.has(id): continue
		var row: = _row("Guide_" + str(id), 50.0)
		_icon(row,str(id))
		var text: String = economy.name_of(id)
		if not survival: text += " · %d coins" % economy.ITEMS[id].price
		text += "\n" + (_survival_source(id, sources) if survival else economy.loot_sources(id))
		row.add_child(_label(text, 14))

func _field_crafting() -> void :
	_section("FIELD CRAFTING · No blacksmith survived")
	for recipe in SURVIVAL_RECIPES:
		var item_id: String = recipe
		var costs: Array[String] = []
		for material in economy.RECIPES[item_id]:
			costs.append("%s %d/%d" % [economy.name_of(material), economy.count(material), economy.RECIPES[item_id][material]])
		var row: = _row("Craft_" + item_id, 50.0)
		_icon(row,item_id)
		row.add_child(_label(economy.name_of(item_id) + "\n" + "  ·  ".join(costs), 14))
		_row_button(row, "Craft_" + item_id, "CRAFT", 100.0, func(): refresh(economy.craft(item_id)))

func _bag_rows(survival: bool) -> void :


	if survival: _field_crafting()
	_section("RECOVERED ITEMS")
	if economy.bag.is_empty():
		var empty: = _label("No spoils yet. Defeat enemies and approach the glowing drops.", 14, SOFT)
		empty.custom_minimum_size.y = 43
		list.add_child(empty)
	for id in economy.bag.keys():
		var item_id: = str(id)
		if not economy.ITEMS.has(item_id) or economy.count(item_id) <= 0: continue
		var row: = _row(item_id, 50.0)
		_icon(row,item_id)
		var caption: = "%s ×%d" % [economy.name_of(item_id), economy.count(item_id)]
		if not survival: caption += "  ·  %d coins" % economy.ITEMS[item_id].price
		row.add_child(_label(caption, 14))


		var actionable: = item_id.ends_with("sword") or item_id.ends_with("armor") or item_id in ["ale", "mead", "bandage", "health_potion"]
		if actionable:
			var use_text: = "DRINK" if item_id in ["ale", "mead", "health_potion"] else ("HEAL" if item_id == "bandage" else "EQUIP")
			_row_button(row, "Use_" + item_id, use_text, 82.0, func(): refresh(economy.use_item(item_id)))
		else: _spacer(row, 82.0)
		_row_button(row, "Source_" + item_id, "SOURCE", 82.0, func(): _open_source(item_id))
		if not survival:
			var select_text: = "SELECTED" if economy.selected == item_id else "SELECT FOR SALE"
			var select: = _row_button(row, "SellSelect_" + item_id, select_text, 136.0, func():
				economy.selected = item_id
				refresh("Selected %s. Sell one at a general merchant." % economy.name_of(item_id))
			)
			if economy.selected == item_id: select.add_theme_color_override("font_color", GOLD)

func refresh(note: String = "", preserve_scroll: bool = true) -> void :
	if not is_instance_valid(economy): return
	var previous_scroll: = scroll.scroll_vertical if preserve_scroll else 0
	var survival: = _is_survival()
	title.text = "SURVIVAL BAG · %d COINS" % economy.game.battle.coins if survival else "RECOVERED SPOILS · %d COINS" % economy.game.battle.coins
	description.text = "Scavenge, heal, equip and field-craft. No merchants or blacksmiths survived." if survival else "Equip gear, use supplies, or select a trophy to sell at a general merchant."
	feedback.text = note
	if note.is_empty():
		var equipment: Array[String] = []
		if not economy.equipped_armor.is_empty(): equipment.append("Wearing: " + economy.name_of(economy.equipped_armor))
		if not economy.equipped_weapon.is_empty(): equipment.append("Wielding: " + economy.name_of(economy.equipped_weapon))
		feedback.text = " · ".join(equipment) if not equipment.is_empty() else ("Tap SOURCE for loot locations or recipes." if survival else "Tap SOURCE for loot locations, recipes and supplies.")
	_clear_rows()
	guide_button.text = "RETURN TO BAG" if guide_mode else "ITEM GUIDE"
	if guide_mode:
		title.text = "ITEM GUIDE · WHERE TO FIND SPOILS" if focused_item.is_empty() else "ITEM SOURCE"
		if survival: description.text = "Available infected drops, field recipes and recovered items."
		_guide_list(survival)
	else: _bag_rows(survival)
	call_deferred("_restore_scroll", previous_scroll)
	call_deferred("_fit_panel")

func _restore_scroll(value: int) -> void :
	if is_instance_valid(scroll): scroll.scroll_vertical = value
