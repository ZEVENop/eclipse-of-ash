extends Control
## Merchant UI only. Game owns purchases, stock/effects/coins and access rules.
signal action_selected(action:String)
signal dismissed

const SHOPS:Dictionary={
	"potion":{"title":"APOTHECARY","subtitle":"Restoratives brewed from the valley's luminous fungi.","items":[
		["flask","HEALING FLASK","Replenish a healing flask.",20],
		["mana","MANA DRAUGHT","Restore your arcane reserves.",15]]},
	"tavern":{"title":"TAVERN","subtitle":"Warmth, shelter and word of the roads beyond.","items":[
		["rest","REST & RECOVER","Recover health and stamina.",10],
		["rumor","ASK FOR RUMOURS","Hear local news from the barkeeper.",0],
		["ale","TAVERN ALE","Recover health and stamina when drunk from BAG.",8],
		["mead","HONEY MEAD","Restore health and mana when drunk from BAG.",12]]},
	"forge":{"title":"BLACKSMITH","subtitle":"The forge repairs and tempers the iron of travellers.","items":[
		["weapon","TEMPER WEAPON","Upgrade your weapon's damage.",50],
		["armor","REINFORCE ARMOUR","Upgrade your armour's defence.",50],
		["craft_iron_sword","FORGE IRON BLADE","Requires 3 goblin iron.",0],
		["craft_bone_armor","FORGE BONE ARMOR","Requires 4 bones and 2 goblin iron.",0],
		["craft_dragon_sword","FORGE DRAGON BLADE","Requires 2 dragon claws and 1 heart.",0],
		["craft_dragon_armor","FORGE DRAGON SCALE ARMOR","Requires 2 dragon claws and 1 gem.",0],
		["craft_silver_armor","FORGE SILVER ARMOR","5 scavenged iron, 3 goblin iron, 1 rune stone.",0],
		["craft_gold_armor","FORGE GOLD ARMOR","2 golden gems, 3 coin pouches, 4 goblin iron.",0],
		["craft_crystal_armor","FORGE CRYSTAL ARMOR","4 mana crystals, 1 sapphire soul gem, 2 dragon scales.",0],
		["craft_crystal_sword","FORGE CRYSTAL SWORD","2 ruby gems, 1 sapphire gem, 3 mana crystals, 1 dragon fang.",0]]},
	"skills":{"title":"SKILL TRAINER","subtitle":"Lessons passed down through the old order.","items":[
		["train","COMBAT TRAINING","Improve your combat skills.",40],
		["rumor","ASK FOR GUIDANCE","Learn about your path and abilities.",0]]},
	"general":{"title":"GENERAL GOODS","subtitle":"Travel provisions, lanterns and useful supplies.","items":[
		["supply","TRAVEL SUPPLIES","Purchase provisions for the journey.",15],
		["sell","SELL RECOVERED LOOT","Exchange recovered spoils for coin.",0]]},
	"king":{"title":"ROYAL AUDIENCE","subtitle":"Speak before the ruler of these lands.","items":[
		["audience","REQUEST AUDIENCE","Hear the court's counsel.",0]]},
	"guard":{"title":"CITY GUARD","subtitle":"The watch protects the gates and surrounding streets.","items":[
		["report","ASK ABOUT THE CITY","Speak with the guard.",0]]}
}
var active_kind:=""
var current_coins:int=0
var current_level:int=1
var panel:Panel
var title:Label
var merchant_name:Label
var balances:Label
var description:Label
var feedback_label:Label
var rows:VBoxContainer
var action_buttons:Dictionary={}
var action_costs:Dictionary={}
var close_button:Button

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_STOP
	var shade:=ColorRect.new()
	shade.color=Color(0.008,0.006,0.022,0.76)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter=Control.MOUSE_FILTER_STOP
	panel=Panel.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left=-300
	panel.offset_right=300
	panel.offset_top=-226
	panel.offset_bottom=226
	panel.mouse_filter=Control.MOUSE_FILTER_STOP
	var frame:=StyleBoxFlat.new()
	frame.bg_color=Color("#171121")
	frame.border_color=Color("#987444")
	frame.set_border_width_all(1)
	frame.set_corner_radius_all(7)
	panel.add_theme_stylebox_override("panel",frame)
	title=_label(panel,"",Vector2(24,16),Vector2(552,32),23)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color",Color("#f0cf9e"))
	merchant_name=_label(panel,"",Vector2(24,49),Vector2(552,24),14)
	merchant_name.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	balances=_label(panel,"",Vector2(24,79),Vector2(552,22),13)
	balances.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	balances.add_theme_color_override("font_color",Color("#d8b46d"))
	description=_label(panel,"",Vector2(24,106),Vector2(552,28),13)
	description.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var scroll:=ScrollContainer.new()
	panel.add_child(scroll)
	scroll.position=Vector2(24,144)
	scroll.size=Vector2(552,211)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	rows=VBoxContainer.new()
	rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	rows.add_theme_constant_override("separation",8)
	feedback_label=_label(panel,"",Vector2(24,357),Vector2(552,35),12)
	feedback_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	feedback_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	feedback_label.add_theme_color_override("font_color",Color("#e1c186"))
	close_button=Button.new()
	close_button.text="LEAVE"
	close_button.focus_mode=Control.FOCUS_NONE
	panel.add_child(close_button)
	close_button.position=Vector2(219,403)
	close_button.size=Vector2(162,34)
	close_button.pressed.connect(func():dismissed.emit())
	hide()

func _label(parent:Node,text_:String,pos:Vector2,sz:Vector2,fs:int)->Label:
	var l:=Label.new()
	parent.add_child(l)
	l.text=text_
	l.position=pos
	l.size=sz
	l.clip_text=true
	l.add_theme_font_size_override("font_size",fs)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l

func configure(kind:String,name_:String,coins:int,level:int)->bool:
	if not SHOPS.has(kind):return false
	active_kind=kind
	var shop:Dictionary=SHOPS[kind]
	title.text=shop.title
	merchant_name.text=name_
	description.text=shop.subtitle
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()
	action_buttons.clear()
	action_costs.clear()
	for item in shop.items:
		var id:String=item[0]
		var cost:int=item[3]
		var row:=HBoxContainer.new()
		row.custom_minimum_size=Vector2(528,56)
		row.add_theme_constant_override("separation",12)
		rows.add_child(row)
		var info:=VBoxContainer.new()
		info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var item_title:=Label.new()
		item_title.text=item[1]
		item_title.add_theme_font_size_override("font_size",15)
		item_title.add_theme_color_override("font_color",Color("#e8d5b3"))
		info.add_child(item_title)
		var desc:=Label.new()
		desc.text=item[2]
		desc.add_theme_font_size_override("font_size",12)
		desc.add_theme_color_override("font_color",Color("#b8abbc"))
		info.add_child(desc)
		var buy:=Button.new()
		buy.custom_minimum_size=Vector2(143,52)
		buy.focus_mode=Control.FOCUS_NONE
		buy.text=("BUY  ·  %d ◈"%cost) if cost>0 else "SPEAK"
		if id=="sell":buy.text="SELL SELECTED"
		if id.begins_with("craft_"):buy.text="CRAFT"
		row.add_child(buy)
		action_buttons[id]=buy
		action_costs[id]=cost
		buy.pressed.connect(func():
			if active_kind==kind and not buy.disabled:action_selected.emit("merchant_"+kind+"_"+id)
		)
	set_status(coins,level,"")
	return true

func set_status(coins:int,level:int,feedback:String="")->void:
	current_coins=maxi(0,coins)
	current_level=maxi(1,level)
	if is_instance_valid(balances):balances.text="◈ %d COINS      ·      LEVEL %d"%[current_coins,current_level]
	if is_instance_valid(feedback_label):feedback_label.text=feedback
	for id in action_buttons:
		action_buttons[id].disabled=current_coins<int(action_costs[id])

func clear()->void:
	active_kind=""
	hide()
	action_buttons.clear()
	action_costs.clear()
	for row in rows.get_children():
		rows.remove_child(row)
		row.queue_free()
