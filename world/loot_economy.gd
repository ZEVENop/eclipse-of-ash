extends Node3D


const DrinkPresentation = preload("res://core/potion_drink_v19.gd")
const RosterLoot = preload("res://world/monster_loot_tables.gd")
const GEAR_BONUS: Dictionary = {"silver_armor": 2, "gold_armor": 3, "crystal_armor": 4}
const ITEMS: = {
	"crystal_sword": {"name": "Crystal Sword", "price": 475}, 
	"silver_armor": {"name": "Silver Armor", "price": 125}, 
	"gold_armor": {"name": "Gold Armor", "price": 250}, 
	"crystal_armor": {"name": "Crystal Armor", "price": 320}, 
	"slime_gel": {"name": "Slime Gel", "price": 4}, 
	"water_core": {"name": "Water Core", "price": 14}, 
	"poison_core": {"name": "Poison Core", "price": 20}, 
	"fire_core": {"name": "Fire Core", "price": 22}, 
	"golden_gem": {"name": "Golden Gem", "price": 120}, 
	"slime_crown": {"name": "Royal Slime Crown", "price": 90}, 
	"rusty_dagger": {"name": "Rusty Dagger", "price": 14}, 
	"coin_pouch": {"name": "Coin Pouch", "price": 18}, 
	"skull": {"name": "Skull & Bones", "price": 13}, 
	"health_potion": {"name": "Crimson Health Potion", "price": 20}, 
	"rune_stone": {"name": "Glowing Rune Stone Tablet", "price": 30}, 
	"mana_crystal": {"name": "Emerald Mana Crystal", "price": 24}, 
	"void_orb": {"name": "Violet Shadow Essence Orb", "price": 45}, 
	"dragon_scales": {"name": "Obsidian Dragon Scales", "price": 95}, 
	"ruby_soul_gem": {"name": "Ruby Soul Gem", "price": 115}, 
	"sapphire_soul_gem": {"name": "Sapphire Soul Gem", "price": 115}, 
	"dragon_fang": {"name": "Ancient Dragon Fang", "price": 75}, 
	"demon_essence": {"name": "Demon Essence", "price": 36}, 
	"hellfire_core": {"name": "Hellfire Core", "price": 65}, 
	"obsidian_shard": {"name": "Obsidian Shard", "price": 40}, 
	"legendary_relic": {"name": "Legendary Relic", "price": 350}, 
	"demon_king_crown": {"name": "Demon King Crown", "price": 600}, 
	"demon_core": {"name": "Demon Core", "price": 110}, 
	"abyssal_shard": {"name": "Abyssal Shard", "price": 95}, 
	"eclipse_crown": {"name": "Eclipse Crown", "price": 600}, 
	"beast_fang": {"name": "Beast Fang", "price": 15}, 
	"venom_sac": {"name": "Venom Sac", "price": 24}, 
	"treant_core": {"name": "Treant Core", "price": 36}, 
	"gargoyle_stone": {"name": "Gargoyle Stone", "price": 35}, 
	"minotaur_horn": {"name": "Minotaur Horn", "price": 45}, 

	"goblin_scrap": {"name": "Goblin iron", "price": 5}, 
	"goblin_ear": {"name": "Goblin trophy", "price": 9}, 
	"bone": {"name": "Ancient bone", "price": 7}, 
	"scrap_metal": {"name": "Scavenged iron", "price": 5}, 
	"survivor_sword": {"name": "Survivor blade", "price": 38}, 
	"field_armor": {"name": "Field armor", "price": 44}, 
	"dragon_heart": {"name": "Dragon heart", "price": 160}, 
	"dragon_claw": {"name": "Dark-Iron Monster Claw", "price": 65}, 
	"dragon_gem": {"name": "Dragon gemstone", "price": 95}, 
	"dragon_sword": {"name": "Dragon blade", "price": 220}, 
	"dragon_armor": {"name": "Dragon scale armor", "price": 220}, 
	"iron_sword": {"name": "Forged iron blade", "price": 45}, 
	"bone_armor": {"name": "Bone-reinforced armor", "price": 52}, 
	"bandage": {"name": "Scavenged bandage", "price": 6}, 
	"ale": {"name": "Tavern ale", "price": 4}, 
	"mead": {"name": "Honey mead", "price": 7}
}
const RECIPES: = {
	"crystal_sword": {"ruby_soul_gem": 2, "sapphire_soul_gem": 1, "mana_crystal": 3, "dragon_fang": 1}, 
	"silver_armor": {"scrap_metal": 5, "goblin_scrap": 3, "rune_stone": 1}, 
	"gold_armor": {"golden_gem": 2, "coin_pouch": 3, "goblin_scrap": 4}, 
	"crystal_armor": {"mana_crystal": 4, "sapphire_soul_gem": 1, "dragon_scales": 2}, 
	"iron_sword": {"goblin_scrap": 3}, 
	"bone_armor": {"bone": 4, "goblin_scrap": 2}, 
	"dragon_sword": {"dragon_claw": 2, "dragon_heart": 1}, 
	"dragon_armor": {"dragon_claw": 2, "dragon_gem": 1}, 
	"survivor_sword": {"scrap_metal": 3}, 
	"field_armor": {"bone": 4, "scrap_metal": 2}
}
var game: Node3D
var drink_presentation:Node3D
var bag: Dictionary = {}
var drops: Array[Dictionary] = []
var selected: = ""
var equipped_armor: = ""
var equipped_weapon: = ""
var _weapon_visual: Node3D
var _weapon_fpp: Node3D
var _weapon_applied: = ""
var _weapon_originals: Array[Dictionary] = []
func damage_multiplier(kind: String) -> float:
	if kind != "dragon_fire": return 1.0
	return {"silver_armor": 0.94, "gold_armor": 0.9, "crystal_armor": 0.65}.get(equipped_armor, 1.0)
func refresh_equipped_weapon() -> void :
	if not is_instance_valid(game) or not is_instance_valid(game.hero) or not is_instance_valid(game.hero.visual): return
	var v: Node3D = game.hero.visual
	var fpp: Node3D = game.view_weapon
	if _weapon_visual == v and _weapon_fpp == fpp and _weapon_applied == equipped_weapon: return
	for o in _weapon_originals:
		if is_instance_valid(o.node):
			if o.surface < 0: o.node.material_override = o.material
			else: o.node.set_surface_override_material(o.surface, o.material)
	_weapon_originals.clear()
	_weapon_visual = v;_weapon_fpp = fpp;_weapon_applied = equipped_weapon
	if equipped_weapon != "crystal_sword": return
	var nodes: Array[Node] = v.find_children("*", "MeshInstance3D", true, false)
	if is_instance_valid(fpp): nodes.append_array(fpp.find_children("*", "MeshInstance3D", true, false))
	for n in nodes:
		var mesh: = n as MeshInstance3D
		if not is_instance_valid(mesh.mesh): continue
		var label: = str(mesh.name).to_lower()
		var in_fpp: bool = is_instance_valid(fpp) and fpp.is_ancestor_of(mesh)
		if not in_fpp and not ("sword" in label or "staff" in label or "hammer" in label or "longbow" in label): continue
		if mesh.material_override is BaseMaterial3D:
			var base: = mesh.material_override as BaseMaterial3D
			if in_fpp and base.metallic > 0.4:
				var m: = _crystal_weapon_material(base)
				_weapon_originals.append({"node": mesh, "surface": -1, "material": mesh.material_override})
				mesh.material_override = m
			continue
		for surface in range(mesh.mesh.get_surface_count()):
			var original: Material = mesh.get_active_material(surface)
			if not original is BaseMaterial3D: continue
			var mat_name: = str(original.resource_name).to_lower()
			if "steel" not in mat_name and "iron" not in mat_name and "bevel" not in mat_name and "crystal" not in mat_name and "metal" not in mat_name: continue
			_weapon_originals.append({"node": mesh, "surface": surface, "material": mesh.get_surface_override_material(surface)})
			mesh.set_surface_override_material(surface, _crystal_weapon_material(original))
func _crystal_weapon_material(source: BaseMaterial3D) -> BaseMaterial3D:
	var m: = source.duplicate() as BaseMaterial3D
	m.albedo_color = Color("#69d4f3");m.metallic = 0.28;m.roughness = 0.18
	m.emission_enabled = true;m.emission = Color("#3db9ec");m.emission_energy_multiplier = 0.58
	return m

var _armor_visual: Node3D
var _armor_applied: = ""
var _armor_originals: Array[Dictionary] = []
func refresh_equipped_armor() -> void :
	if not is_instance_valid(game) or not is_instance_valid(game.hero) or not is_instance_valid(game.hero.visual): return
	var visual: Node3D = game.hero.visual
	if visual == _armor_visual and _armor_applied == equipped_armor: return
	for entry in _armor_originals:
		if is_instance_valid(entry.node): entry.node.set_surface_override_material(entry.surface, entry.material)
	_armor_originals.clear()
	_armor_visual = visual;_armor_applied = equipped_armor
	if not GEAR_BONUS.has(equipped_armor): return
	var color: = Color("#cdd9e1") if equipped_armor == "silver_armor" else (Color("#dca033") if equipped_armor == "gold_armor" else Color("#67bce8"))
	for n in visual.find_children("*", "MeshInstance3D", true, false):
		var mesh: = n as MeshInstance3D
		if not is_instance_valid(mesh.mesh): continue
		var name_lower: = str(mesh.name).to_lower()
		if not ("body" in name_lower or "legs" in name_lower or "feet" in name_lower or "tempered" in name_lower or "cuirass" in name_lower or "pauldron" in name_lower or "shin" in name_lower): continue
		for surface in range(mesh.mesh.get_surface_count()):
			var original: Material = mesh.get_active_material(surface)
			if not original is BaseMaterial3D: original = mesh.mesh.surface_get_material(surface)
			if not original is BaseMaterial3D: continue
			var label: = str(original.resource_name).to_lower()
			if not ("metal" in label or "steel" in label or "plate" in label or "brass" in label or "iron" in label): continue
			if "dark chain" in label or "visor" in label: continue
			_armor_originals.append({"node": mesh, "surface": surface, "material": mesh.get_surface_override_material(surface)})
			var m: BaseMaterial3D = original.duplicate() as BaseMaterial3D
			m.albedo_color = color;m.metallic = 0.88 if equipped_armor != "crystal_armor" else 0.48;m.roughness = 0.28
			if equipped_armor == "crystal_armor":
				m.emission_enabled = true;m.emission = Color("#2c9fcf");m.emission_energy_multiplier = 0.22
			mesh.set_surface_override_material(surface, m)
func loot_sources(id: String) -> String:
	if id == "scrap_metal" and is_instance_valid(game) and game.battle.survival_mode: return "Survival drops: Crypt Zombie, Risen Skeleton Warrior."
	var names: Array[String] = []
	var roster = preload("res://world/monster_roster_v13.gd")
	for r in roster.all_records():
		if RosterLoot.TABLES.get(r.id, [0, {}])[1].has(id): names.append(str(r.name))
	var result: = ""
	if not names.is_empty(): result = "Drops: " + ", ".join(names) + "."
	if RECIPES.has(id):
		var ingredients: Array[String] = []
		for material in RECIPES[id]: ingredients.append("%d %s" % [RECIPES[id][material], name_of(material)])
		result += (" " if not result.is_empty() else "") + "Forge: " + ", ".join(ingredients) + "."
	if result.is_empty(): return "Merchant supplies or legacy encounters."
	return result

var ui_panel: Control
var bag_button: Button
var clock: = 0.0
const Models = preload("res://world/loot_models.gd")
var models: = Models.new()
const SCATTER_TIME: = 0.46

func configure(owner: Node3D) -> void :
	game = owner
	game.battle.economy = self
	drink_presentation=DrinkPresentation.new()
	add_child(drink_presentation)
	drink_presentation.configure(owner)

func attach_ui() -> void :
	if is_instance_valid(bag_button): return
	bag_button = game.ui.button(game.ui.play, "BAG", Vector2(721, 44), Vector2(72, 30), open_bag, 1.0, 0.0)
	game.ui.block_controls.append(bag_button)
	ui_panel = preload("res://ui/loot_inventory.gd").new()
	game.ui.root.add_child(ui_panel)
	ui_panel.bind(self)
	ui_panel.dismissed.connect( func(): game.ui.close_overlay();ui_panel.hide())
	ui_panel.hide()

func open_bag() -> void :
	if game.mode != "play" or game.ui.overlay_open(): return
	game.ui.open_overlay("loot")
	ui_panel.refresh()
	ui_panel.show()

func count(id: String) -> int: return maxi(0, int(bag.get(id, 0)))
func _add(id: String, n: int) -> void :
	if ITEMS.has(id) and n > 0: bag[id] = count(id) + n
func _take(id: String, n: int) -> bool:
	if n <= 0 or count(id) < n: return false
	bag[id] = count(id) - n
	if bag[id] == 0: bag.erase(id)
	return true
func name_of(id: String) -> String: return str(ITEMS.get(id, {}).get("name", id))

func reward_for(kind: String, level: int, survival_only: bool = false) -> Dictionary:
	kind = preload("res://world/monster_roster_v13.gd").canonical_id(kind)
	if RosterLoot.TABLES.has(kind):
		var canonical: Dictionary = RosterLoot.TABLES[kind][1].duplicate(true)


		if survival_only and kind in ["crypt_zombie", "risen_skeleton_warrior"]: canonical["scrap_metal"] = maxi(1, int(canonical.get("scrap_metal", 0)))
		return canonical
	var result: Dictionary = {}
	if kind.begins_with("dragon"):
		result = {"dragon_heart": 1, "dragon_claw": 3, "dragon_gem": 1}
		if kind == "dragon_frost": result["dragon_armor"] = 1
		else: result["dragon_sword"] = 1
	elif kind in ["scout", "warrior", "goblin3", "goblin4", "goblin_king"]:
		result = {"goblin_scrap": 2 if level >= 3 else 1, "goblin_ear": 1}
	elif kind == "shaman": result = {"scrap_metal": 1}
	elif kind == "troll": result = {"bone": 2, "scrap_metal": 1}
	elif kind == "fiendling": result = {"bone": 2}
	elif kind in ["iron_guardian", "winged_knight"]: result = {"scrap_metal": 3}
	elif kind in ["witch", "warlock"]: result = {"bone": 1, "scrap_metal": 1}
	elif kind in ["undead", "skeleton", "zombie", "elite", "necromancer"]:
		result = {"bandage": 1, "scrap_metal": 1} if kind == "zombie" else ({"bone": 2, "scrap_metal": 1} if kind == "skeleton" else {"bone": 1})
	return result

func _drop_floor(p: Vector3) -> float:
	if is_instance_valid(game.demon_realm) and game.demon_realm.contains(p): return game.demon_realm.height_at(p.x, p.z)
	return game.battle._floor(p)
func _drop_legal(p: Vector3) -> bool:
	if is_instance_valid(game.demon_realm) and game.demon_realm.contains(p): return game.demon_realm.legal_position(p)
	if is_instance_valid(game.castle) and game.castle.contains_point(p): return game.castle.legal_position(p)
	return game.realm.legal_position(p)
func register_defeat(actor: Node3D, coins: int) -> void :
	if not is_instance_valid(actor): return
	var p: Vector3 = actor.position
	var body_y: = p.y
	p.y = _drop_floor(p)
	var roster_id: = str(actor.get_meta("roster_id", ""))
	var contents: = reward_for(roster_id if not roster_id.is_empty() else actor.kind, int(actor.get_meta("level", 1)), game.battle.survival_mode and actor.has_meta("survival_id"))
	if RosterLoot.TABLES.has(roster_id): coins = int(RosterLoot.TABLES[roster_id][0])
	_create_drop(p, coins, contents, clampf(body_y - p.y, 0.0, 5.0))

func _create_drop(p: Vector3, coins: int, contents: Dictionary, fall_height: float = 0.0) -> void :
	if coins <= 0 and contents.is_empty(): return
	for d in drops:
		if d.node.position.distance_to(p) < 1.0 and d.items.size() + contents.size() <= 7:
			d.coins = int(d.coins) + coins
			for id in contents: d.items[id] = int(d.items.get(id, 0)) + int(contents[id])
			_scatter_models(d, fall_height)
			return
	var node: = Node3D.new()
	add_child(node);node.position = p + Vector3.UP * 0.24
	var entry: Dictionary = {"node": node, "coins": coins, "items": contents.duplicate(true), "pieces": [], "age": 0.0}
	_scatter_models(entry, fall_height)
	drops.append(entry)

func _scatter_models(d: Dictionary, fall_height: float) -> void :
	for previous in d.pieces:
		if is_instance_valid(previous.node): previous.node.free()
	d.pieces = [];d.age = 0.0
	var tokens: Array = []
	if int(d.coins) > 0: tokens.append({"id": "coin", "label": "+%d coins" % d.coins})
	for id in d.items:
		var quantity: int = int(d.items[id])

		var visible_count: int = 1
		for j in range(visible_count):
			tokens.append({"id": id, "label": name_of(str(id)) + (" ×%d" % quantity if quantity > 1 else "") if j == 0 else ""})
	var angle_offset: = fposmod(d.node.position.x * 0.37 + d.node.position.z * 0.21, TAU)
	for i in range(tokens.size()):
		var token: Dictionary = tokens[i]
		var piece: Node3D = models.create("gold_hoard" if token.id == "coin" and int(d.coins) >= 200 else str(token.id));d.node.add_child(piece)
		var angle: = angle_offset + float(i) * TAU / maxi(tokens.size(), 1)
		var r: float = 0.85 if tokens.size() > 3 else 0.47
		var offset: = Vector3(cos(angle) * r, 0, sin(angle) * r)
		var world: Vector3 = d.node.position + offset
		if not _drop_legal(world): offset *= 0.45;world = d.node.position + offset
		if not _drop_legal(world): offset = Vector3.ZERO;world = d.node.position
		offset.y = _drop_floor(world) - d.node.position.y + 0.025
		piece.rotation.y = angle + 0.4
		var label: = Label3D.new()
		if not str(token.label).is_empty():
			label.text = str(token.label);label.font_size = 22;label.pixel_size = 0.0035
			label.outline_size = 7;label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.position.y = 0.82 if token.id == "dragon_heart" else 0.46
			label.modulate = Color("#e7d7b4") if token.id != "coin" else Color("#eac66a")
			piece.add_child(label)
		else: label.free();label = null
		piece.position = Vector3(0, fall_height, 0)
		d.pieces.append({"node": piece, "target": offset, "label": label, "start_y": fall_height, "id": token.id})

func update_nearby(dt: float) -> void :
	if is_instance_valid(ui_panel) and ui_panel.visible and game.ui.modal != "loot": ui_panel.hide()
	if game.mode != "play": return
	refresh_equipped_armor()
	refresh_equipped_weapon()
	clock += dt
	for i in range(drops.size() - 1, -1, -1):
		var d: Dictionary = drops[i]
		var distance: float = game.hero.position.distance_squared_to(d.node.position)
		d.node.visible = distance < 35.0 * 35.0
		d.age = minf(float(d.age) + dt, SCATTER_TIME)
		if d.node.visible:
			var t: float = clampf(float(d.age) / SCATTER_TIME, 0.0, 1.0)
			for part in d.pieces:
				var target: Vector3 = part.target
				var height: float = sin(t * PI) * 0.48 + maxf(0.0, 1.0 - t) * float(part.start_y)
				part.node.position = Vector3(target.x * t, target.y + height, target.z * t)
				if is_instance_valid(part.label): part.label.visible = distance < 4.5 * 4.5 and t >= 0.95
		if distance < 1.65 * 1.65 and float(d.age) >= SCATTER_TIME:
			game.battle.coins += int(d.coins)
			var words: Array[String] = []
			if int(d.coins) > 0: words.append("+%d coin" % d.coins)
			for id in d.items:
				var n: int = int(d.items[id])
				_add(str(id), n)
				words.append("%s ×%d" % [name_of(str(id)), n])
			game.battle.feedback = "RECOVERED · " + ", ".join(words)
			game.battle.feedback_time = 3.5
			game.sound.cue("coin", d.node.position)
			d.node.queue_free()
			drops.remove_at(i)
	if is_instance_valid(bag_button): bag_button.text = "BAG · %d" % bag.size()

func craft(id: String) -> String:
	if not RECIPES.has(id): return "Unknown recipe."
	var materials: Dictionary = RECIPES[id]
	for mat in materials:
		if count(mat) < int(materials[mat]): return "Need %d × %s." % [materials[mat], name_of(mat)]
	for mat in materials: _take(mat, int(materials[mat]))
	_add(id, 1)
	return "Crafted %s. Open BAG to equip." % name_of(id)

func use_item(id: String) -> String:
	if count(id) <= 0: return "No " + name_of(id) + " in the bag."
	if id == "crystal_sword":
		if equipped_weapon == id: return "Already wielding Crystal Sword."
		equipped_weapon = id
		game.battle.weapon_level += 4
		refresh_equipped_weapon()
	elif id in ["iron_sword", "dragon_sword", "survivor_sword"]:
		var boost: = 3 if id == "dragon_sword" else 1
		game.battle.weapon_level += boost
	elif GEAR_BONUS.has(id):
		if equipped_armor == id: return "Already wearing " + name_of(id) + "."
		if GEAR_BONUS.has(equipped_armor):
			game.battle.armor_level = maxi(0, game.battle.armor_level - int(GEAR_BONUS[equipped_armor]))
			_add(equipped_armor, 1)
		equipped_armor = id
		game.battle.armor_level += int(GEAR_BONUS[id])
		refresh_equipped_armor()
	elif id in ["bone_armor", "dragon_armor", "field_armor"]:
		var boost: = 3 if id == "dragon_armor" else 1
		game.battle.armor_level += boost
	elif id in ["bandage", "health_potion"]:
		game.battle.health = minf(game.battle.max_health, game.battle.health + (60.0 if id == "health_potion" else 30.0))
	elif id == "ale":
		game.battle.stamina = 100.0
		game.battle.health = minf(game.battle.max_health, game.battle.health + 20.0)
	elif id == "mead":
		game.battle.mana = game.battle.max_mana
		game.battle.health = minf(game.battle.max_health, game.battle.health + 35.0)
	else: return "Use this material at the forge, or select it to sell."
	_take(id, 1)
	if id in DrinkPresentation.DRINK_IDS:
		if is_instance_valid(ui_panel) and ui_panel.visible:
			ui_panel.hide();game.ui.close_overlay()
		play_drink(id)
	return "%s %s." % [name_of(id), "equipped" if id.ends_with("sword") or id.ends_with("armor") else "consumed"]

func play_drink(id:String)->bool:
	if not is_instance_valid(drink_presentation):return false
	var ok:bool=drink_presentation.play(id)
	if ok:
		game.battle.feedback="DRINKING · "+name_of(id)
		game.battle.feedback_time=2.05
	return ok

func sell(id: String) -> String:
	if not ITEMS.has(id) or not _take(id, 1): return "Select an owned item in BAG first."
	var value: int = int(ITEMS[id].price)
	game.battle.coins += value
	return "Sold %s for %d coins." % [name_of(id), value]

func merchant_action(action_name: String) -> String:
	if action_name.begins_with("merchant_forge_craft_"):
		return craft(action_name.trim_prefix("merchant_forge_craft_"))
	if action_name == "merchant_general_sell":
		return sell(selected) if not selected.is_empty() else "Open BAG, select the item you want to sell, then return."
	if action_name in ["merchant_tavern_ale", "merchant_tavern_mead"]:
		var id: String = action_name.trim_prefix("merchant_tavern_")
		var price: int = 8 if id == "ale" else 12
		if game.battle.coins < price: return "Not enough gold."
		game.battle.coins -= price
		_add(id, 1)
		return "%s purchased. Drink it from BAG." % name_of(id)
	return ""

func save_state() -> Dictionary:
	var world_drops: Array = []
	for entry in drops:
		var p: Vector3 = entry.node.position - Vector3.UP * 0.24
		world_drops.append({"x": p.x, "y": p.y, "z": p.z, "coins": entry.coins, "items": entry.items})
	return {"bag": bag.duplicate(true), "selected": selected, "equipped_armor": equipped_armor, "equipped_weapon": equipped_weapon, "drops": world_drops}

func load_state(data: Dictionary) -> void :
	for d in drops: d.node.queue_free()
	drops.clear()
	bag.clear()
	var saved_bag = data.get("bag", {})
	if saved_bag is Dictionary:
		for id in saved_bag:
			if ITEMS.has(id): _add(id, clampi(int(saved_bag[id]), 0, 100000))
	selected = str(data.get("selected", ""))
	equipped_armor = str(data.get("equipped_armor", ""))
	if not GEAR_BONUS.has(equipped_armor): equipped_armor = ""
	equipped_weapon = str(data.get("equipped_weapon", ""))
	if equipped_weapon != "crystal_sword": equipped_weapon = ""
	refresh_equipped_armor()
	refresh_equipped_weapon()
	var saved_drops = data.get("drops", [])
	if saved_drops is Array:
		for d in saved_drops:
			if d is Dictionary and d.has("x") and d.has("y") and d.has("z") and d.get("items") is Dictionary:
				_create_drop(Vector3(float(d.x), float(d.y), float(d.z)), maxi(0, int(d.get("coins", 0))), d.items)
