extends Node3D
const Field = preload("res://story/survival_field_v19.gd")
const Roster = preload("res://world/monster_roster_v13.gd")


var field = Field.new()
var game: Node3D
var active: = false
var districts: Array[Dictionary] = []
var grave_roots: Array[Node3D] = []
var grave_materials: Dictionary = {}
var loaded: Dictionary = {}
var defeated: Dictionary = {}
var clock: = 0.0
var active_radius: = 95.0
const TOWN_ZOMBIES: = 8
const GRAVE_SKELETONS: = 4
const TARGET: = 12
func build(owner: Node3D) -> void :
	game = owner
	var points: Array = [{"name": "Thornwick", "x": game.realm.path_x(-15.0), "z": -15.0}]
	if is_instance_valid(game.villages):
		for pin in game.villages.map_pins():
			points.append({"name": str(pin.name).split(" · ")[0], "x": float(pin.x), "z": float(pin.z)})
	for point in points:
		var center: = _ground(float(point.x), float(point.z))
		var grave: = _find_grave(center, str(point.name))
		var entry: Dictionary = {"name": point.name, "center": center, "grave": grave, "positions": []}
		entry.positions = _spawn_points(entry)
		districts.append(entry)
		_make_grave(entry)
		game.realm.map_pins.append({"name": str(entry.name) + " · Graveyard", "x": grave.x, "z": grave.z, "poi": "graveyard"})

	field.build(self)

func _ground(x: float, z: float) -> Vector3: return Vector3(x, game.realm.height_at(x, z), z)
func _find_grave(center: Vector3, name_: String) -> Vector3:

	var radii: Array = [32.0, 40.0, 52.0, 65.0, 85.0] if name_ == "Thornwick" else [62.0, 72.0, 85.0, 100.0]
	for radius in radii:
		for k in range(12):
			var a: float = (k + 0.25) * TAU / 12.0
			var p: = _ground(center.x + cos(a) * radius, center.z + sin(a) * radius)
			if not game.realm.legal_position(p): continue
			var valid: = true
			for d in [Vector2(-4, -4), Vector2(4, -4), Vector2(4, 4), Vector2(-4, 4)]:
				var q: = _ground(p.x + d.x, p.z + d.y)
				if not _open_position(q, 3.3) or absf(q.y - p.y) > 2.0: valid = false;break
			if valid: return p
	return _ground(center.x + 30.0, center.z)

func _open_position(p: Vector3, clearance: float = 3.0) -> bool:
	if not game.realm.legal_position(p): return false
	if is_instance_valid(game.villages):
		for house in game.villages.house_positions:
			if Vector2(p.x, p.z).distance_to(Vector2(house.position.x, house.position.z)) < clearance: return false
	return true

func _spawn_points(entry: Dictionary) -> Array:
	var points: Array = []
	var center: Vector3 = entry.center

	for i in range(16):
		var r: float = 5.0 + float(i % 4) * 3.4
		var a: float = i * TAU / 8.0
		var p: = _ground(center.x + cos(a) * r, center.z + sin(a) * r)
		if not _open_position(p): continue
		points.append({"kind": "zombie", "position": p})
		if points.size() >= TOWN_ZOMBIES: break
	if points.size() < TOWN_ZOMBIES:
		for offset in range(-20, 22, 4):
			var q: = _ground(center.x, center.z + float(offset))
			if not _open_position(q): continue
			var distinct: = true
			for e in points:
				if q.distance_to(e.position) < 2.0: distinct = false;break
			if not distinct: continue
			points.append({"kind": "zombie", "position": q})
			if points.size() >= TOWN_ZOMBIES: break
	var grave: Vector3 = entry.grave
	for i in range(GRAVE_SKELETONS):
		var a: float = i * TAU / GRAVE_SKELETONS + 0.3
		var p: = _ground(grave.x + cos(a) * 2.4, grave.z + sin(a) * 2.4)
		points.append({"kind": "skeleton", "position": p})
	return points

func _material(key: String, col: Color) -> StandardMaterial3D:
	if grave_materials.has(key): return grave_materials[key]
	var m: = StandardMaterial3D.new();m.albedo_color = col;m.roughness = 0.94
	grave_materials[key] = m;return m

func _batch(parent: Node3D, mesh: Mesh, mat: Material, transforms: Array[Transform3D]) -> void :
	var mm: = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh;mm.instance_count = transforms.size()
	for i in range(transforms.size()): mm.set_instance_transform(i, transforms[i])
	var node: = MultiMeshInstance3D.new();node.multimesh = mm;node.material_override = mat
	parent.add_child(node)

func _make_grave(d: Dictionary) -> void :
	var root: = Node3D.new()
	root.name = str(d.name) + "_Graveyard";add_child(root);root.position = d.grave
	grave_roots.append(root);root.hide()
	var slate: = _material("slate", Color("#5c6263"))
	var stone: = BoxMesh.new();stone.size = Vector3(0.56, 0.83, 0.18)
	var head: = SphereMesh.new();head.radius = 0.29;head.height = 0.58;head.radial_segments = 8;head.rings = 4
	var cr: = BoxMesh.new();cr.size = Vector3(0.56, 0.12, 0.16)
	var graves: Array[Transform3D] = []
	var heads: Array[Transform3D] = []
	var crosses: Array[Transform3D] = []
	var mounds: Array[Transform3D] = []
	for row in range(3):
		for col in range(4):
			var p: = Vector3(-3.0 + col * 2.0, 0, -3.1 + row * 2.9)
			p.y = game.realm.height_at(root.position.x + p.x, root.position.z + p.z) - root.position.y
			var rot: = Basis(Vector3.UP, 0.1 * sin(row * 1.3 + col))
			graves.append(Transform3D(rot, p + Vector3.UP * 0.42))
			if (row + col) % 3 == 0: crosses.append(Transform3D(rot, p + Vector3.UP * 0.9))
			else: heads.append(Transform3D(rot.scaled(Vector3(1, 0.43, 0.37)), p + Vector3.UP * 0.83))
			mounds.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.8, 0.19, 1.4)), p + Vector3(0, 0.08, 0.75)))
	_batch(root, stone, slate, graves);_batch(root, head, slate, heads);_batch(root, cr, slate, crosses)
	var soil: = SphereMesh.new();soil.radius = 0.6;soil.height = 1.2;soil.radial_segments = 8;soil.rings = 4
	_batch(root, soil, _material("soil", Color("#352d2e")), mounds)
	var post: = BoxMesh.new();post.size = Vector3(0.14, 1.25, 0.14)
	var fence: Array[Transform3D] = []
	for i in range(9):
		for side in [-1, 1]:
			fence.append(Transform3D(Basis.IDENTITY, Vector3(-4.1 + i * 1.02, 0.62, side * 4.5)))
	for i in range(7):
		for side in [-1, 1]:
			fence.append(Transform3D(Basis.IDENTITY, Vector3(side * 4.25, 0.62, -3.8 + i * 1.02)))
	_batch(root, post, _material("iron", Color("#242123")), fence)
	var sign: = Label3D.new();sign.text = str(d.name).to_upper() + " · OLD GRAVES"
	sign.pixel_size = 0.005;sign.font_size = 34;sign.outline_size = 8
	sign.position = Vector3(0, 1.9, 4.6);sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	root.add_child(sign)
	var lantern: = MeshInstance3D.new(); var orb: = SphereMesh.new();orb.radius = 0.16;orb.height = 0.32
	lantern.mesh = orb
	var glow: = _material("cold_light", Color("#87dab1"))
	glow.emission_enabled = true;glow.emission = Color("#56b398")
	lantern.material_override = glow;root.add_child(lantern);lantern.position = Vector3(-4.1, 1.6, 4.6)
	root.set_meta("district", str(d.name))

func activate() -> void :
	if active: return
	active = true
	game.campaign.survival = true
	game.campaign.chill = false
	game.battle.survival_mode = true
	game.battle.creator_allowed = game.creator_build
	game.battle.creator_one_hit = game.creator_build
	game.battle.flasks = 3
	game.battle.skills_unlocked = true
	game.campaign.riel = true
	for a in game.battle.enemies: a.queue_free()
	game.battle.enemies.clear()
	game.battle.spawned_bosses.clear()
	game.battle.wild_active.clear()
	if is_instance_valid(game.battle.faction_war):
		game.battle.faction_war.hide()
		game.battle.faction_war.process_mode = Node.PROCESS_MODE_DISABLED
	if is_instance_valid(game.companions): game.companions.dismiss()
	_remove_population()
	game.realm.day_night.set_hour(22.0)
	game.realm.day_night.set_cycle_seconds(1800.0)
	game.realm.day_night.set_cycle_enabled(true)
	game.battle.health = game.battle.max_health
	game.message = "THE LAST LIVING SOUL · Fight through five infected settlements."
	game.message_timer = 6.0

func _remove_population() -> void :
	for d in game.realm.villagers:
		if is_instance_valid(d.node):
			game.realm.scenery.erase(d.node)
			game.realm.landmarks.erase(d.node)
			d.node.hide();d.node.queue_free()
	game.realm.villagers.clear()
	if is_instance_valid(game.realm.alchemist): game.realm.alchemist.hide();game.realm.alchemist.queue_free()
	game.realm.alchemist = null
	if is_instance_valid(game.villages):
		for d in game.villages.villagers:
			if is_instance_valid(d.node): d.node.hide();d.node.queue_free()
		game.villages.villagers.clear()
	if is_instance_valid(game.settlement_life):
		game.settlement_life.hide()
		game.settlement_life.process_mode = Node.PROCESS_MODE_DISABLED
	if is_instance_valid(game.travelers):
		game.travelers.hide()
		game.travelers.process_mode = Node.PROCESS_MODE_DISABLED
	for npc in game.npc_actors:
		if is_instance_valid(npc): npc.hide();npc.queue_free()
	game.npc_actors.clear()
	if is_instance_valid(game.gnome): game.gnome.hide();game.gnome.queue_free()
	game.gnome = null
	for card in game.riel_cards:
		if is_instance_valid(card): card.hide();card.queue_free()
	game.riel_cards.clear()
	if is_instance_valid(game.palace):

		for actor in game.palace.find_children("*", "Node3D", true, false):
			if "kind" in actor and actor.kind in ["npc", "guard", "royal", "king", "companion"]:
				actor.hide();actor.process_mode = Node.PROCESS_MODE_DISABLED
		if "npcs" in game.palace: game.palace.npcs.clear()

func update_world(dt: float) -> void :
	if game.mode != "play": return
	clock += dt
	if clock < 0.35: return
	clock = 0.0
	var p: Vector3 = game.hero.position
	for i in range(districts.size()):
		var district: Dictionary = districts[i]
		grave_roots[i].visible = Field.flat_dist_sq(p, district.grave) < 100.0 * 100.0
		if not active: continue
		var near: bool = minf(Field.flat_dist_sq(p, district.center), Field.flat_dist_sq(p, district.grave)) < active_radius * active_radius
		if near and not loaded.has(i): _load_district(i)
		elif not near and loaded.has(i): _unload_district(i)
	if active:
		field.update(p)
		game.campaign.survival_kills = defeated.size()
		game.campaign.survival_target = total_infected()

func _load_district(i: int) -> void :
	var district: Dictionary = districts[i]
	var members: Array = []
	for j in range(district.positions.size()):
		var id: = "%d:%d" % [i, j]
		if defeated.has(id): continue
		var e: Dictionary = district.positions[j]


		var roster_id: = "crypt_zombie" if e.kind == "zombie" else "risen_skeleton_warrior"
		var p: Vector3 = e.position
		var record: Dictionary = Roster.get_record(roster_id)
		if e.kind == "zombie":


			record.model = "res://assets/actors/survival_crypt_zombie.glb"
		var actor: Node3D = game.battle.spawn(str(e.kind), p.x, p.z, 42.0 if e.kind == "zombie" else 62.0, 0.95 if e.kind == "zombie" else 0.88, p.y, roster_id, record)
		if not is_instance_valid(actor): continue
		if e.kind == "zombie": actor._pilot_goblin_cull_bounds("res://assets/actors/b03_16_crypt_zombie.glb", 0.95)
		actor.set_meta("survival_id", id)
		actor.set_meta("survival_windup", -1.0)
		actor.hide()
		members.append(actor)
	loaded[i] = members

func _unload_district(i: int) -> void :
	for actor in loaded[i]:
		if not is_instance_valid(actor): continue
		if actor.dead: defeated[str(actor.get_meta("survival_id"))] = true
		game.battle.enemies.erase(actor);actor.queue_free()
	loaded.erase(i)

func on_defeat(a: Node3D) -> void :
	if active and a.has_meta("survival_id"):
		var id: String = str(a.get_meta("survival_id"))
		if id.begins_with("field:"):
			field.record_defeat(id)
			return
		defeated[id] = true
		game.campaign.survival_kills = defeated.size()
		game.campaign.survival_target = total_infected()
		if defeated.size() >= total_infected():
			game.battle.feedback = "THE LAST DAWN · All infected districts reclaimed."
			game.battle.feedback_time = 8.0

func total_infected() -> int:
	var n: = 0
	for d in districts: n += d.positions.size()
	return n

func _live_objective_position(i: int, j: int, live: Dictionary) -> Vector3:
	var id := "%d:%d" % [i, j]
	if defeated.has(id): return Vector3.INF
	if live.has(id): return live[id]
	return districts[i].positions[j].position

func _live_objectives() -> Dictionary:
	# District enemies can patrol or chase well away from their home anchor.
	# Only active district members are tracked; ambient field kills stay separate.
	var result: Dictionary = {}
	for members in loaded.values():
		for actor in members:
			if not is_instance_valid(actor): continue
			var id := str(actor.get_meta("survival_id", ""))
			if id.is_empty(): continue
			result[id] = Vector3.INF if actor.dead else actor.position
	return result

func target_position() -> Vector3:
	var best := Vector3.INF
	var distance := INF
	var live := _live_objectives()
	for i in range(districts.size()):
		var d: Dictionary = districts[i]
		for j in range(d.positions.size()):
			var p := _live_objective_position(i, j, live)
			if not p.is_finite(): continue
			var dist := Field.flat_dist_sq(game.hero.position, p)
			if dist < distance: distance = dist; best = p
	return game.hero.position if not best.is_finite() else best

func map_encounter_pins() -> Array[Dictionary]:
	# Ten authored objectives, not campaign bosses removed in Survival.
	# GPS for each group goes to an actual surviving infected (or its known
	# home when streamed out), never a cleared corpse or a synthetic new foe.
	var pins: Array[Dictionary] = []
	var live := _live_objectives()
	for i in range(districts.size()):
		var d: Dictionary = districts[i]
		for kind in ["zombie", "skeleton"]:
			var origin: Vector3 = d.center if kind == "zombie" else d.grave
			var best := Vector3.INF
			var distance := INF
			var remaining := 0
			var total := 0
			for j in range(d.positions.size()):
				if d.positions[j].kind != kind: continue
				total += 1
				var p := _live_objective_position(i, j, live)
				if not p.is_finite(): continue
				remaining += 1
				var dist := Field.flat_dist_sq(origin, p)
				if dist < distance: distance = dist; best = p
			if total == 0: continue
			var mark := best if best.is_finite() else origin
			var name_: String = str(d.name) + (" Infected" if kind == "zombie" else " Graves")
			pins.append({"name": name_, "x": mark.x, "z": mark.z, "poi": "monster" if kind == "zombie" else "graveyard", "survival_objective": true, "remaining": remaining, "total": total})
	return pins

func zone_name(p: Vector3) -> String:
	for d in districts:
		if Field.flat_dist_sq(p, d.grave) < 16.0 * 16.0: return str(d.name).to_upper() + " · HAUNTED GRAVEYARD"
		if Field.flat_dist_sq(p, d.center) < 70.0 * 70.0: return str(d.name).to_upper() + " · INFECTED"
	return "THE SILENT KINGDOM · SURVIVAL"

func save_state() -> Dictionary: return {"defeated": defeated.duplicate(true), "field_defeated": field.save_state()}
func load_state(data: Dictionary) -> void :
	var restored = data.get("defeated", {})
	if restored is Dictionary: defeated = restored.duplicate(true)
	for i in loaded.keys(): _unload_district(int(i))
	field.load_state(data.get("field_defeated", {}))
	game.campaign.survival_kills = defeated.size()
	game.campaign.survival_target = total_infected()
