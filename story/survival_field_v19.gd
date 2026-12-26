extends RefCounted
## Finite, repeatable chunks of encounters across the overworld. A field kill
## never counts toward the five infected districts, and never respawns after
## defeat, including after travel or save/load. The battle owns the AI budget.
const DragonFlight = preload("res://story/survival_dragon_flight_v19.gd")
const Roster = preload("res://world/monster_roster_v13.gd")
const CELL: float = 28.0
const LOAD_RING: float = 42.0
const UNLOAD_RING: float = 59.0
const MAX_LOADED: int = 8

var survival: Node3D
var game: Node3D
var loaded: Dictionary = {}
var defeated: Dictionary = {}
var cells: Dictionary = {}

func build(owner: Node3D) -> void:
	survival = owner
	game = owner.game

static func flat_dist_sq(a: Vector3, b: Vector3) -> float:
	var dx: float = a.x - b.x
	var dz: float = a.z - b.z
	return dx * dx + dz * dz

func _cell_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))

func _field_id(cell: Vector2i, slot: int) -> String:
	return "field:%d:%d:%d" % [cell.x, cell.y, slot]

func _district_clearance(p: Vector3) -> bool:
	# Keep authored town/grave objectives distinct from ambient encounters.
	for d in survival.districts:
		if flat_dist_sq(p, d.center) < 23.0 * 23.0 or flat_dist_sq(p, d.grave) < 15.0 * 15.0: return false
		for target in d.positions:
			if flat_dist_sq(p, target.position) < 7.5 * 7.5: return false
	return true

func _walkable(p: Vector3) -> bool:
	if not p.is_finite() or not survival._open_position(p, 3.4) or not _district_clearance(p): return false
	# Avoid cliff edges, steep rock sides, rivers and collision footprints.
	for offset in [Vector2(1.1, 0), Vector2(-1.1, 0), Vector2(0, 1.1), Vector2(0, -1.1)]:
		var q: Vector3 = survival._ground(p.x + offset.x, p.z + offset.y)
		if not q.is_finite() or absf(q.y - p.y) > 0.8 or not game.realm.legal_position(q): return false
	return true

func _kind_for(cell: Vector2i, slot: int) -> String:
	var marker: int = posmod(cell.x * 29 + cell.y * 47, 8)
	# One common infected in each field cell, paired with a varied enemy.
	if slot == 2:
		match posmod(cell.x + cell.y, 4):
			0: return "obsidian_gargoyle"
			1: return "black_onyx_dragon"
			2: return "obsidian_gargoyle"
			_: return "frost_wyvern_ice_dragon"
	if slot == 0: return "crypt_zombie" if marker != 6 else "risen_skeleton_warrior"
	match marker:
		0, 1: return "risen_skeleton_warrior"
		2: return "bone_knight"
		3: return "skeleton_crossbowman"
		4: return "cursed_wraith_banshee"
		5: return "shadow_dire_wolf"
		6: return "crypt_zombie"
		_: return "necromancer"

func _cell_entries(cell: Vector2i) -> Array:
	if cells.has(cell): return cells[cell]
	var entries: Array = []
	var center := Vector2((float(cell.x) + 0.5) * CELL, (float(cell.y) + 0.5) * CELL)
	var rng := RandomNumberGenerator.new()
	rng.seed = int((cell.x + 4096) * 73856093) ^ int((cell.y + 4096) * 19349663)
	var base_angle: float = rng.randf_range(0.0, TAU)
	for slot in range(3):
		var id: String = _field_id(cell, slot)
		var angle: float = base_angle + float(slot) * TAU / 3.0
		# Every candidate remains within its original fixed tile. IDs cannot
		# change as the hero crosses the tile edge or moves vertically.
		for attempt in range(14):
			var a: float = angle + float(attempt) * 2.399963
			var radius: float = 6.0 + float(attempt % 4) * 1.8
			var xz := center + Vector2(cos(a), sin(a)) * radius
			var p: Vector3 = survival._ground(xz.x, xz.y)
			if slot == 2:
				if not p.is_finite() or absf(p.x) >= game.realm.world_extent() - 3.0 or absf(p.z) >= game.realm.world_extent() - 3.0 or not _district_clearance(p): continue
			elif not _walkable(p): continue
			var distinct := true
			for e in entries:
				if flat_dist_sq(e.position, p) < 4.0 * 4.0: distinct = false; break
			if not distinct: continue
			entries.append({"id": id, "position": p, "roster_id": _kind_for(cell, slot), "sky": slot == 2})
			break
	cells[cell] = entries
	return entries

func _physical_position(p: Vector3) -> Vector3:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(p + Vector3.UP * 2.0, p - Vector3.UP * 2.0, game.GROUND_MASK)
	var hit: Dictionary = space.intersect_ray(ray)
	# Streamed terrain may still be loading on a Creator warp. Retry on next
	# tick instead of creating an enemy suspended over a missing physics tile.
	if hit.is_empty() or hit.normal.y < 0.62: return Vector3.INF
	var ground: Vector3 = hit.position
	if absf(ground.y - p.y) > 0.75: return Vector3.INF
	var probe := CapsuleShape3D.new()
	probe.radius = 0.35
	probe.height = 1.7
	var shape := PhysicsShapeQueryParameters3D.new()
	shape.shape = probe
	shape.transform = Transform3D(Basis.IDENTITY, ground + Vector3.UP * 0.93)
	shape.collision_mask = 1
	if not space.intersect_shape(shape, 1).is_empty(): return Vector3.INF
	return ground

func _spawn(entry: Dictionary) -> bool:
	var id: String = entry.id
	if loaded.has(id) or defeated.has(id): return false
	var is_sky: bool = bool(entry.sky)
	var p: Vector3 = entry.position if is_sky else _physical_position(entry.position)
	if not p.is_finite(): return false
	var roster_id: String = entry.roster_id
	var record: Dictionary = Roster.get_record(roster_id)
	if record.is_empty(): return false
	var kind: String = str(record.legacy_kind)
	if roster_id == "crypt_zombie":
		record.model = "res://assets/actors/survival_crypt_zombie.glb"
		kind = "zombie"
	elif roster_id == "risen_skeleton_warrior":
		kind = "skeleton"
	var hp: float = 42.0 if kind == "zombie" else (62.0 if kind == "skeleton" else float(record.hp))
	var s: float = 0.95 if kind == "zombie" else (0.88 if kind == "skeleton" else float(record.scale))
	var actor: Node3D = game.battle.spawn(kind, p.x, p.z, hp, s, p.y + (8.0 if is_sky else 0.0), roster_id, record)
	if not is_instance_valid(actor): return false
	if roster_id == "crypt_zombie": actor._pilot_goblin_cull_bounds("res://assets/actors/b03_16_crypt_zombie.glb", 0.95)
	actor.set_meta("survival_id", id)
	actor.set_meta("survival_field", true)
	actor.set_meta("survival_windup", -1.0)
	if is_sky:
		actor.set_meta("survival_sky", true)
		if str(record.role) == "dragon":
			var flight := DragonFlight.new()
			flight.setup_placed(game.realm, actor, float(abs(hash(id)) % 100) * 0.15, Callable(game.battle, "_safe"))
			actor.set_meta("flight", flight)
	# Other roles retain their authored bow, magic, flight and animal AI.
	actor.set_meta("survival_melee", str(record.role) in ["melee", "heavy"])
	actor.hide()
	loaded[id] = actor
	return true

func _retire(id: String, remember_death: bool = true) -> void:
	if not loaded.has(id): return
	var a: Node3D = loaded[id]
	if is_instance_valid(a):
		if remember_death and a.dead: defeated[id] = true
		game.battle.enemies.erase(a)
		game.battle.active_ai.erase(a.get_instance_id())
		a.hide()
		a.queue_free()
	loaded.erase(id)

func record_defeat(id: String) -> void:
	if id.begins_with("field:"): defeated[id] = true

func update(p: Vector3) -> void:
	var cell: Vector2i = _cell_of(p)
	# Discard old cell caches (unbounded travel doesn't allocate an unbounded
	# world); defeated IDs alone survive reloads.
	for old in cells.keys():
		if absi(old.x - cell.x) > 3 or absi(old.y - cell.y) > 3: cells.erase(old)
	var close_district_count: int = 0
	for group in survival.loaded.values():
		for a in group:
			if is_instance_valid(a) and not a.dead and flat_dist_sq(a.position, p) < 32.0 * 32.0: close_district_count += 1
	# Leave room for town objectives at the same time as ambient patrols.
	var allowed: int = maxi(2, MAX_LOADED - mini(6, close_district_count))
	var current_near: Array = []
	for id in loaded.keys():
		var a: Node3D = loaded[id]
		if not is_instance_valid(a):
			loaded.erase(id)
			continue
		var dist: float = flat_dist_sq(a.position, p)
		if a.dead:
			record_defeat(id)
			# Let authored death animation finish before releasing the corpse.
			if dist > UNLOAD_RING * UNLOAD_RING or not a.has_meta("survival_death_remaining"): _retire(id)
			continue
		if dist > UNLOAD_RING * UNLOAD_RING:
			_retire(id)
		else: current_near.append({"id": id, "distance": dist})
	current_near.sort_custom(func(a,b): return a.distance < b.distance)
	while current_near.size() > allowed:
		var far: Dictionary = current_near.pop_back()
		_retire(far.id)
	var options: Array = []
	for dx in range(-2, 3):
		for dz in range(-2, 3):
			var key: Vector2i = cell + Vector2i(dx, dz)
			var center: Vector3 = Vector3((float(key.x) + 0.5) * CELL, 0, (float(key.y) + 0.5) * CELL)
			if flat_dist_sq(center, p) > (LOAD_RING + CELL * 0.8) * (LOAD_RING + CELL * 0.8): continue
			for e in _cell_entries(key):
				if defeated.has(e.id) or loaded.has(e.id): continue
				var ds: float = flat_dist_sq(e.position, p)
				# No spawning directly inside the hero, and no distant mobs
				# outside the shared AI visibility budget if nearer exist.
				if ds < 5.0 * 5.0 or ds > LOAD_RING * LOAD_RING: continue
				options.append({"entry": e, "distance": ds})
	options.sort_custom(func(a,b): return a.distance < b.distance)
	# Reserve two of the eight ambient slots for distinct native sky enemies.
	var sky_types: Dictionary = {}
	for id in loaded:
		var a: Node3D = loaded[id]
		if is_instance_valid(a) and not a.dead and a.get_meta("survival_sky", false):
			sky_types["winged" if str(a.get_meta("roster_id", "")) == "obsidian_gargoyle" else "dragon"] = true
	for option in options:
		var entry: Dictionary = option.entry
		option.sky_type = ("winged" if entry.roster_id == "obsidian_gargoyle" else "dragon") if entry.sky else ""
	options.sort_custom(func(a,b):
		var rank_a: float = float(a.distance) - (2500.0 if str(a.sky_type) != "" and not sky_types.has(a.sky_type) else 0.0)
		var rank_b: float = float(b.distance) - (2500.0 if str(b.sky_type) != "" and not sky_types.has(b.sky_type) else 0.0)
		return rank_a < rank_b)
	var spawn_limit: int = 3
	# Bound Actor creation per update for mobile; on travel, replace a stale
	# distant group with nearer encounters without mass respawning.
	for option in options:
		if spawn_limit <= 0: break
		if option.sky_type != "" and sky_types.has(option.sky_type): continue
		if current_near.size() >= allowed:
			var far: Dictionary = current_near.back()
			if option.sky_type == "" and loaded[far.id].get_meta("survival_sky", false): continue
			if float(far.distance) < 35.0 * 35.0 or sqrt(float(option.distance)) + 10.0 >= sqrt(float(far.distance)): break
			current_near.pop_back()
			_retire(far.id)
		if loaded.size() >= MAX_LOADED: break
		if _spawn(option.entry):
			spawn_limit -= 1
			if option.sky_type != "": sky_types[option.sky_type] = true
			current_near.append({"id": option.entry.id, "distance": option.distance})
			current_near.sort_custom(func(a,b): return a.distance < b.distance)

func save_state() -> Dictionary:
	return defeated.duplicate(true)

func load_state(data) -> void:
	for id in loaded.keys(): _retire(id, false)
	defeated.clear()
	if data is Dictionary:
		for id in data:
			if str(id).begins_with("field:") and bool(data[id]): defeated[str(id)] = true
	cells.clear()
