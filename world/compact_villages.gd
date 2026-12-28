extends Node3D


const WORLD: String = "res://assets/world/"
const PLANS: Array = [
	{"name": "Embermere", "center": Vector2(46, 3020), "direction": Vector2(0.15, 1.0), "theme": 0, "palette": Color(0.96, 0.67, 0.37), "lamp": Color(1.0, 0.43, 0.1)}, 
	{"name": "Moonwillow", "center": Vector2(3020, 46), "direction": Vector2(1.0, -0.15), "theme": 1, "palette": Color(0.53, 0.85, 0.84), "lamp": Color(0.26, 0.86, 0.66)}, 
	{"name": "Gloamreach", "center": Vector2(-62, -3020), "direction": Vector2(-0.25, -1.0), "theme": 2, "palette": Color(0.62, 0.54, 0.9), "lamp": Color(0.62, 0.35, 1.0)}, 
	{"name": "Ironhollow", "center": Vector2(-3020, -62), "direction": Vector2(-1.0, 0.1), "theme": 3, "palette": Color(0.82, 0.67, 0.48), "lamp": Color(1.0, 0.65, 0.24)}, 
]
var realm: Node3D
var villages: Array[Dictionary] = []
var scenes: Dictionary = {}
var variants: Dictionary = {}
var route_cache: Dictionary = {}
var materials: Dictionary = {}
var lamps: Array[Dictionary] = []
var house_positions: Array[Dictionary] = []
var villagers: Array[Dictionary] = []
var street_paths: Array = []
var street_surface_records:Array[Dictionary]=[]
var merchant_records: Array[Dictionary] = []
var guard_records: Array[Dictionary] = []
var house_mesh_templates: Array = []
var settlement_counts: Dictionary = {}
var base_paths: Array = []
const GemLamp = preload("res://world/gem_lamp.gd")
const RigDriverScript = preload("res://combat/rig_driver.gd")
var _built: = false
var clock: float = 0.0
var lamp_check_clock: float = 0.0
var visible_gem_lamps: Array[Dictionary] = []

func build(owner: Node3D) -> void :
	if _built: return
	_built = true
	realm = owner
	_make_materials()
	base_paths = realm.map_paths()
	_cache_house_meshes()
	_build_thornwick_expansion()
	for plan in PLANS: _build_dense_settlement(plan)
	realm.district_paths.append_array(street_paths)
	set_process(true)

func safe_zone(p: Vector3) -> bool:
	for v in PLANS:
		var c: Vector2 = v.center
		if absf(p.x - c.x) <= _safe_extent(v) and absf(p.z - c.y) <= _safe_extent(v): return true
	return false

func zone_name(p: Vector3) -> String:
	for v in PLANS:
		var c: Vector2 = v.center
		if absf(p.x - c.x) <= _safe_extent(v) and absf(p.z - c.y) <= _safe_extent(v): return str(v.name)
	return ""

func map_pins() -> Array:
	var pins: Array = []
	for d in PLANS:
		var c: Vector2 = d.center
		pins.append({"name": str(d.name) + (" · Village" if int(d.theme) == 0 else " · City"), "x": c.x, "z": c.y, "poi": "village" if int(d.theme) == 0 else "city"})
	return pins

func access_points() -> Array:
	var arr: Array = []
	for d in PLANS:
		var c: Vector2 = d.center
		for offset in [-17.0, -7.5, 0.0, 7.5, 17.0]:
			var r: = _sample_street(d, offset)
			var p: Vector2 = r.p
			arr.append(Vector3(p.x, _ground(p.x, p.y), p.y))
	return arr

func _ground(x: float, z: float) -> float:
	return float(realm.height_at(x, z))

func _sample_street(plan: Dictionary, offset: float) -> Dictionary:


	var center: Vector2 = plan.center
	var tangent: Vector2 = plan.direction.normalized()
	var cached: Dictionary = route_cache.get(str(plan.name), {})
	var best_index: int = -1
	var best_path: = PackedVector2Array()
	var orientation: int = 1
	if cached.is_empty():
		var best_distance: float = 8.0
		if is_instance_valid(realm) and realm.has_method("map_paths"):
			for raw in base_paths:
				if raw.size() < 2: continue
				for i in range(raw.size()):
					var q: Vector2 = raw[i]
					var dist: float = q.distance_to(center)
					if dist < best_distance:
						best_distance = dist
						best_index = i
						best_path = raw
		if best_index >= 0:
			var path_tangent: Vector2 = (best_path[mini(best_index + 1, best_path.size() - 1)] - best_path[maxi(0, best_index - 1)]).normalized()
			orientation = 1 if path_tangent.dot(tangent) >= 0.0 else -1
		route_cache[str(plan.name)] = {"path": best_path, "index": best_index, "orientation": orientation}
	else:
		best_index = int(cached.index)
		best_path = cached.path
		orientation = int(cached.orientation)
	if best_index < 0: return {"p": center + tangent * offset, "tangent": tangent}
	var step: int = orientation if offset >= 0.0 else - orientation
	var distance: float = absf(offset)
	var j: int = best_index
	var q: Vector2 = best_path[j]
	while distance > 0.0001 and j + step >= 0 and j + step < best_path.size():
		var next: Vector2 = best_path[j + step]
		var leg: float = q.distance_to(next)
		if leg >= distance:
			q = q.lerp(next, distance / maxf(leg, 0.001))
			distance = 0.0
			break
		distance -= leg
		j += step
		q = next
	var t: Vector2 = (best_path[mini(j + 1, best_path.size() - 1)] - best_path[maxi(j - 1, 0)]).normalized() * orientation
	if t.length() < 0.1: t = tangent
	if distance > 0.0: q += t * signf(offset) * distance
	return {"p": q, "tangent": t}

func _normal(tangent: Vector2) -> Vector2:
	return Vector2( - tangent.y, tangent.x)

func _yaw_to(v: Vector2) -> float:

	return atan2( - v.x, - v.y)

func _packed(name: String) -> PackedScene:
	if not scenes.has(name):
		var p: = WORLD + name + ".glb"
		if not ResourceLoader.exists(p): return null
		var res: = load(p)
		if not res is PackedScene: return null
		scenes[name] = res
	return scenes[name]

func _model(parent: Node3D, name: String, p: Vector3, scale: Vector3, yaw: float, theme: int = -1) -> Node3D:
	var packed: = _packed(name)
	if packed == null: return null
	var n: Node3D = packed.instantiate()
	parent.add_child(n)
	n.position = p
	n.scale = scale
	n.rotation.y = yaw
	if theme >= 0: _theme_model(n, theme)
	return n

func _theme_model(n: Node3D, theme: int) -> void :


	var tint: Color = PLANS[theme].palette
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mesh: = m as MeshInstance3D
		if mesh.mesh == null: continue
		for i in range(mesh.mesh.get_surface_count()):
			var original: = mesh.get_active_material(i) as StandardMaterial3D
			if original == null: continue
			var key: String = original.resource_name.to_lower()
			if not key.contains("plaster") and not key.contains("slate") and not key.contains("terracotta") and not key.contains("oak") and not key.contains("cloth"): continue
			var id: = str(original.get_instance_id()) + "_" + str(theme)
			if not variants.has(id):
				var m2: = original.duplicate() as StandardMaterial3D
				m2.albedo_color = original.albedo_color.lerp(tint, 0.35 if key.contains("oak") else 0.54)
				variants[id] = m2
			mesh.set_surface_override_material(i, variants[id])

func _material(key: String, file: String, color: Color, rough: float = 0.86, metal: float = 0.0) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.resource_name = "Hamlet_" + key
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if ResourceLoader.exists(file): m.albedo_texture = load(file)
	materials[key] = m
	return m
func _make_materials() -> void :
	var cobble: = _material("stone", "res://assets/pbr/cobblestone_floor_04_diff.jpg", Color(0.78, 0.82, 0.88), 0.78)
	cobble.uv1_triplanar = true
	cobble.uv1_world_triplanar = true
	cobble.uv1_scale = Vector3.ONE * 0.54
	cobble.normal_enabled = true
	cobble.normal_texture = load("res://assets/pbr/cobblestone_floor_04_nor_gl.jpg")
	cobble.normal_scale = 0.65
	cobble.roughness_texture = load("res://assets/pbr/cobblestone_floor_04_rough.jpg")
	_material("foundation", WORLD + "house_Masonry.png", Color(0.7, 0.68, 0.64), 0.92)
	_material("wood", WORLD + "house_Oak.png", Color(0.71, 0.49, 0.3))
	_material("iron", WORLD + "house_Iron.png", Color(0.42, 0.43, 0.47), 0.6, 0.48)
	_material("gold", WORLD + "potion_shop_Copper.png", Color(0.88, 0.58, 0.19), 0.62, 0.38)
	for d in PLANS:
		var style: int = d.theme
		_material("cloth_%d" % style, WORLD + "tower_Cloth.png", d.palette, 0.96)
		var mat: = _material("glow_%d" % style, "", d.lamp, 0.52)
		mat.emission_enabled = true
		mat.emission = d.lamp
		mat.emission_energy_multiplier = 1.9

func _body_box(parent: Node3D, p: Vector3, dim: Vector3, yaw: float = 0.0) -> void :
	var body: = StaticBody3D.new()
	body.name = "HamletSolidWall"
	body.collision_layer = 3
	body.collision_mask = 0
	body.position = p
	body.rotation.y = yaw
	parent.add_child(body)
	var c: = CollisionShape3D.new()
	var sh: = BoxShape3D.new()
	sh.size = dim
	c.shape = sh
	body.add_child(c)

func _foundation(parent: Node3D, pos: Vector3, dim: Vector2, base: float, yaw: float) -> void :



	var low: float = base
	var b: = Basis(Vector3.UP, yaw)
	for x in [ - dim.x * 0.48, dim.x * 0.48]:
		for z in [ - dim.y * 0.48, dim.y * 0.48]:
			var q: = b * Vector3(x, 0, z) + pos
			low = minf(low, _ground(q.x, q.z))
	var h: float = maxf(0.15, base - low + 0.16)
	var m: = MeshInstance3D.new()
	var mesh: = BoxMesh.new()
	mesh.size = Vector3(dim.x, h, dim.y)
	m.mesh = mesh
	m.material_override = materials.foundation
	m.position = Vector3(pos.x, base - h * 0.5 - 0.025, pos.z)
	m.rotation.y = yaw
	parent.add_child(m)

func _place_building(root: Node3D, plan: Dictionary, slot: int, side: float) -> void :
	var road: = _sample_street(plan, [-10.5, 0.0, 10.5][slot])
	var p: Vector2 = road.p
	var t: Vector2 = road.tangent
	var n: = _normal(t)
	var theme: int = plan.theme

	var shop: bool = (slot == 1 and side > 0.0) or (slot == 2 and side < 0.0)
	var scale: float = 0.94 + 0.09 * sin(float(slot * 2 + theme) + side * 0.5)
	if shop: scale = 1.04 + 0.04 * sin(float(theme))
	var distance: float = 8.25 + 0.48 * cos(float(slot + theme))
	var where: = p + n * side * distance
	var yaw: = _yaw_to( - n * side) + 0.06 * sin(float(slot + theme))
	var origin: = Vector3(where.x, 0, where.y)
	var dimensions: = Vector2(4.25, 3.12) if shop else Vector2(5.2, 4.45)
	dimensions *= scale
	var b: = Basis(Vector3.UP, yaw)
	var y: float = _ground(origin.x, origin.z)
	for x in [ - dimensions.x * 0.47, dimensions.x * 0.47]:
		for z in [ - dimensions.y * 0.47, dimensions.y * 0.47]:
			var q: = origin + b * Vector3(x, 0, z)
			y = maxf(y, _ground(q.x, q.z))
	origin.y = y + 0.015
	var kind: = "potion_shop" if shop else "house"
	var asset: = _model(root, kind, origin, Vector3.ONE * scale, yaw, theme)
	if asset == null: return
	asset.name = str(plan.name) + "_" + kind + "_%d_%d" % [slot, int(side)]
	_foundation(root, origin, dimensions, origin.y, yaw)


	if shop:
		var rear: = origin + b * Vector3(0.0, 0.85, 0.38 * scale)
		_body_box(root, rear, Vector3(3.75, 1.65, 1.88) * scale, yaw)
	else:
		_body_box(root, origin + Vector3.UP * 2.32 * scale, Vector3(4.52, 4.64, 3.72) * scale, yaw)
		_body_box(root, origin + Vector3.UP * 4.57 * scale, Vector3(4.62, 1.52, 3.8) * scale, yaw)
	house_positions.append({"name": plan.name, "position": origin, "shop": shop, "yaw": yaw})
	if shop:
		var front: = where - n * side * 2.35 * scale
		_text(root, Vector3(front.x, _ground(front.x, front.y) + 2.8, front.y), _shop_title(theme, side), 0.0065, yaw + PI)
	else:
		var side_pos: = where + t * 2.8
		_model(root, "foliage", Vector3(side_pos.x, _ground(side_pos.x, side_pos.y), side_pos.y), Vector3.ONE * (0.8 + 0.22 * scale), yaw)

func _shop_title(theme: int, side: float) -> String:
	var names: Array = [["EMBERS & ELIXIRS", "HEARTH SUPPLY"], ["MOONLIGHT TONICS", "WILLOW HERBS"], ["GLOAM APOTHECARY", "TWILIGHT GOODS"], ["IRONBOUND SUPPLY", "HOLLOW ELIXIRS"]]
	return names[theme][0 if side > 0.0 else 1]

func _text(parent: Node3D, p: Vector3, title: String, px: float, yaw: float) -> void :
	var l: = Label3D.new()
	l.text = title
	l.font_size = 39
	l.pixel_size = px
	l.modulate = Color(1.0, 0.79, 0.46)
	l.outline_size = 7
	l.outline_modulate = Color(0.075, 0.034, 0.023)
	l.position = p
	l.rotation.y = yaw
	parent.add_child(l)

func _box(parent: Node3D, p: Vector3, dim: Vector3, mat: String, yaw: float = 0.0) -> MeshInstance3D:
	var n: = MeshInstance3D.new()
	var m: = BoxMesh.new()
	m.size = dim
	n.mesh = m
	n.material_override = materials[mat]
	n.position = p
	n.rotation.y = yaw
	parent.add_child(n)
	return n

func _cyl(parent: Node3D, p: Vector3, bottom: float, top: float, h: float, mat: String) -> MeshInstance3D:
	var n: = MeshInstance3D.new()
	var m: = CylinderMesh.new()
	m.bottom_radius = bottom
	m.top_radius = top
	m.height = h
	m.radial_segments = 10
	m.rings = 1
	n.mesh = m
	n.material_override = materials[mat]
	n.position = p
	parent.add_child(n)
	return n

func _lantern(root: Node3D, p: Vector2, style: int, tangent: Vector2) -> void :
	var y: = _ground(p.x, p.y)
	var center: = Vector3(p.x, y, p.y)
	var yaw: = _yaw_to(tangent)
	_cyl(root, center + Vector3.UP * 0.1, 0.17, 0.15, 0.2, "foundation")
	_cyl(root, center + Vector3.UP * 1.38, 0.075, 0.055, 2.76, "iron")
	_box(root, center + Vector3.UP * 2.65, Vector3(0.46, 0.093, 0.12), "iron", yaw)
	var light_pos: = center + Vector3.UP * 2.82
	_cyl(root, light_pos - Vector3.UP * 0.36, 0.24, 0.19, 0.1, "iron")
	GemLamp.decorate(root, light_pos, 0.72, absi(int(p.x + p.y)))
	_cyl(root, light_pos + Vector3.UP * 0.43, 0.015, 0.29, 0.22, "iron")
	var l: = OmniLight3D.new()
	l.light_color = PLANS[style].lamp
	l.light_energy = 1.8
	l.omni_range = 8.0
	l.omni_attenuation = 1.45
	l.shadow_enabled = false
	l.position = light_pos
	l.distance_fade_enabled = true
	l.distance_fade_begin = 11.0
	l.distance_fade_length = 12.0
	root.add_child(l)
	l.visible = false
	lamps.append({"light": l, "center": light_pos, "phase": float(style) * 1.3 + p.x * 0.07})
	_body_box(root, center + Vector3.UP * 1.1, Vector3(0.18, 2.2, 0.18))

func _barrel(root: Node3D, p: Vector2, scale: float = 1.0) -> void :
	var pos: = Vector3(p.x, _ground(p.x, p.y), p.y)

	_cyl(root, pos + Vector3.UP * 0.18 * scale, 0.27 * scale, 0.36 * scale, 0.36 * scale, "wood")
	_cyl(root, pos + Vector3.UP * 0.51 * scale, 0.36 * scale, 0.31 * scale, 0.37 * scale, "wood")
	_cyl(root, pos + Vector3.UP * 0.72 * scale, 0.3 * scale, 0.27 * scale, 0.1 * scale, "wood")
	for h in [0.13, 0.37, 0.66]:
		_cyl(root, pos + Vector3.UP * float(h) * scale, 0.35 * scale, 0.35 * scale, 0.045 * scale, "iron")
	_body_box(root, pos + Vector3.UP * 0.36 * scale, Vector3(0.62, 0.72, 0.62) * scale)

func _sign(root: Node3D, plan: Dictionary, offset: float) -> void :
	var r: = _sample_street(plan, offset)
	var t: Vector2 = r.tangent
	var p: Vector2 = r.p + _normal(t) * 4.1
	var y: = _ground(p.x, p.y)
	var center: = Vector3(p.x, y, p.y)
	var yaw: = _yaw_to(t)
	_box(root, center + Vector3.UP * 1.1, Vector3(0.16, 2.2, 0.16), "wood")
	_box(root, center + Vector3.UP * 1.86, Vector3(2.82, 0.64, 0.16), "wood", yaw)
	for s in [-1.0, 1.0]:
		var face: = Basis(Vector3.UP, yaw) * Vector3(0, 0, s * 0.094)
		_text(root, center + Vector3.UP * 1.86 + face, str(plan.name).to_upper(), 0.007, yaw if s > 0 else yaw + PI)

	_body_box(root, center + Vector3.UP * 1.0, Vector3(0.18, 2.0, 0.18))

func _banner(root: Node3D, plan: Dictionary, p: Vector2, t: Vector2) -> void :
	var y: = _ground(p.x, p.y)
	var pos: = Vector3(p.x, y, p.y)
	var yaw: = _yaw_to(t)
	var style: int = plan.theme
	_cyl(root, pos + Vector3.UP * 1.75, 0.06, 0.055, 3.5, "wood")
	_box(root, pos + Vector3.UP * 3.35, Vector3(0.95, 0.08, 0.09), "gold", yaw)
	_box(root, pos + Vector3.UP * 2.78, Vector3(0.78, 1.05, 0.045), "cloth_%d" % style, yaw)
	for s in [-1, 1]:
		var d: = Basis(Vector3.UP, yaw) * Vector3(float(s) * 0.35, 0, 0)
		_box(root, pos + Vector3.UP * 2.78 + d, Vector3(0.055, 1.02, 0.06), "gold", yaw)

func _plaza(root: Node3D, plan: Dictionary) -> void :


	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: = 48
	var paved_center:=PackedVector2Array()
	for k in range(rows+1):
		paved_center.append(_sample_street(plan,lerpf(-15.5,15.5,float(k)/rows)).p)
	_record_paving_surface(paved_center,4.1)
	for i in range(rows):
		var a: = _sample_street(plan, lerpf(-15.5, 15.5, float(i) / rows))
		var b: = _sample_street(plan, lerpf(-15.5, 15.5, float(i + 1) / rows))
		for j in range(5):
			var u0: float = lerpf(-4.1, 4.1, float(j) / 5.0)
			var u1: float = lerpf(-4.1, 4.1, float(j + 1) / 5.0)
			var p0: Vector2 = a.p + _normal(a.tangent) * u0
			var p1: Vector2 = a.p + _normal(a.tangent) * u1
			var p2: Vector2 = b.p + _normal(b.tangent) * u1
			var p3: Vector2 = b.p + _normal(b.tangent) * u0
			for v in [p0, p2, p1, p0, p3, p2]:
				st.set_uv(v * 0.32)
				st.add_vertex(Vector3(v.x, _ground(v.x, v.y) + 0.018, v.y))
	st.generate_normals()
	var mesh: = MeshInstance3D.new()
	mesh.name = "HamletSquarePaving"
	mesh.mesh = st.commit()
	mesh.material_override = materials.stone
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mesh)

func _make_villagers(root: Node3D, plan: Dictionary) -> void :
	var path: = "res://assets/actors/villager.glb"
	if not ResourceLoader.exists(path): return
	var packed: PackedScene = load(path)
	if packed == null: return
	var theme: int = plan.theme
	for i in range(3):
		var side: float = -1.0 if i == 0 else 1.0
		var offset: float = -7.5 if i == 0 else (7.5 if i == 1 else -1.5)
		var r: = _sample_street(plan, offset)
		var p: Vector2 = r.p + _normal(r.tangent) * side * (3.38 if i < 2 else 4.12)
		var citizen: Node3D = packed.instantiate()
		citizen.name = str(plan.name) + "_FriendlyVillager_%d" % i
		root.add_child(citizen)
		citizen.position = Vector3(p.x, _ground(p.x, p.y), p.y)
		citizen.scale = Vector3.ONE * (0.94 + 0.04 * float(i))
		citizen.rotation.y = _yaw_to(r.tangent if i < 2 else - _normal(r.tangent))


		for child in citizen.find_children("*", "MeshInstance3D", true, false):
			if child.name.contains("Potion bottle") or child.name.contains("Staff"): child.hide()
			if not child is MeshInstance3D or child.mesh == null: continue
			for j in range(child.mesh.get_surface_count()):
				var orig: = child.get_active_material(j) as StandardMaterial3D
				if orig == null: continue
				var nm: = orig.resource_name.to_lower()
				if nm.contains("wool") or nm.contains("cloth") or nm.contains("velvet") or nm.contains("villager_brown") or nm.contains("villager_lightblue") or nm.contains("villager_beige"):
					var colored: = orig.duplicate() as StandardMaterial3D
					var tint: Color = plan.palette
					tint = tint.lerp(Color(0.64, 0.85, 0.47) if i == 0 else (Color(0.84, 0.62, 0.51) if i == 1 else Color(0.66, 0.71, 0.94)), 0.45)
					colored.albedo_color = orig.albedo_color.lerp(tint, 0.55)
					child.set_surface_override_material(j, colored)
		var rig: = RigDriverScript.new().bind(citizen, "pedestrian")
		if rig.is_skeletal(): rig.locomotion(0.0)
		villagers.append({"node": citizen, "rig": rig, "plan": plan, "center": plan.center, "side": side, "phase": float(theme) * 1.64 + float(i) * 2.4, "idle": i == 2, "base_offset": offset})
		citizen.visible = false
		citizen.process_mode = Node.PROCESS_MODE_DISABLED

func _animate_villagers(camera_pos: Vector3) -> void :
	for d in villagers:
		var node: Node3D = d.node
		var center: Vector2 = d.center
		var near: bool = Vector2(camera_pos.x, camera_pos.z).distance_to(center) < 85.0
		node.visible = near
		node.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
		if not near: continue
		var idle: bool = d.idle
		var phase: float = d.phase
		var offset: float = float(d.base_offset) if idle else 10.2 * sin(clock * 0.105 + phase)
		var stride: float = 0.0 if idle else 1.071 * cos(clock * 0.105 + phase)


		var r: = _sample_street(d.plan, offset)
		var t: Vector2 = r.tangent
		var side: float = d.side
		var p: Vector2 = r.p + _normal(t) * side * (4.12 if idle else 3.38)
		node.position = Vector3(p.x, _ground(p.x, p.y) + 0.01, p.y)
		if idle:
			node.rotation.y = lerp_angle(node.rotation.y, _yaw_to( - _normal(t) * side), 0.06)
		elif absf(stride) > 0.09:
			node.rotation.y = lerp_angle(node.rotation.y, _yaw_to(t * signf(stride)), 0.13)
		var rig: RigDriver = d.rig
		if rig and rig.is_skeletal(): rig.locomotion(absf(stride), 1.12, 4.4)

func _batch_static_props(root: Node3D) -> void :




	var groups: Dictionary = {}
	var original: Array[MeshInstance3D] = []
	for child in root.get_children():
		if not child is MeshInstance3D: continue
		var n: = child as MeshInstance3D
		if not (n.mesh is BoxMesh or n.mesh is CylinderMesh): continue
		var mat: Material = n.get_active_material(0)
		if mat == null: continue
		var id: = mat.get_instance_id()
		if not groups.has(id):
			var st: = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_material(mat)
			groups[id] = st
		var batch: SurfaceTool = groups[id]
		batch.append_from(n.mesh, 0, n.transform)
		original.append(n)
	for n in original:
		root.remove_child(n)
		n.queue_free()
	for id in groups:
		var batch: SurfaceTool = groups[id]
		var m: = MeshInstance3D.new()
		m.name = "HamletStreetBatch"
		m.mesh = batch.commit()
		root.add_child(m)

func _build_hamlet(plan: Dictionary) -> void :
	var root: = Node3D.new()
	root.name = str(plan.name) + "_Hamlet"
	add_child(root)
	var c: Vector2 = plan.center
	var theme: int = plan.theme
	villages.append({"root": root, "center": Vector3(c.x, _ground(c.x, c.y), c.y), "name": plan.name})
	_plaza(root, plan)
	for i in range(3):
		for side in [-1.0, 1.0]: _place_building(root, plan, i, float(side))
	for off in [-14.5, -5.0, 5.0, 14.5]:
		var r: = _sample_street(plan, float(off))
		var side: float = -1.0 if off < 0.0 else 1.0
		var p: Vector2 = r.p + _normal(r.tangent) * side * 5.1
		_lantern(root, p, theme, r.tangent)
	_sign(root, plan, -15.9)
	_sign(root, plan, 15.9)
	for side in [-1.0, 1.0]:
		var r: = _sample_street(plan, -2.8 if side < 0.0 else 8.0)
		var p: Vector2 = r.p + _normal(r.tangent) * float(side) * 5.6
		_barrel(root, p, 1.15 if theme == 3 else 0.92)
		_barrel(root, p + r.tangent * 0.88, 0.78)
		_banner(root, plan, r.p + _normal(r.tangent) * float(side) * 6.0, r.tangent)


	for i in range(5):
		var r: = _sample_street(plan, -8.0 + float(i) * 4.0)
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var p: Vector2 = r.p + _normal(r.tangent) * side * (5.0 if theme == 1 else 12.8)
		var h: float = _ground(p.x, p.y)
		var siz: float = (1.9 + 0.24 * float(i % 3)) if theme == 1 else (0.68 + 0.32 * float(i % 3))
		_model(root, "mushroom" if theme == 1 or i % 2 == 0 else "foliage", Vector3(p.x, h, p.y), Vector3.ONE * siz, float(i) * 1.9)
	_batch_static_props(root)
	_make_villagers(root, plan)

	root.visible = false

func _process(dt: float) -> void :
	clock += dt
	var camera: = get_viewport().get_camera_3d()
	if camera == null: return
	for v in villages:
		var node: Node3D = v.root
		node.visible = camera.global_position.distance_to(v.center) < 155.0
	_animate_villagers(camera.global_position)
	lamp_check_clock += dt
	if lamp_check_clock >= 0.15:
		lamp_check_clock = 0.0
		var nearby: Array[Dictionary] = []
		for d in lamps:
			var ds: float = camera.global_position.distance_squared_to(d.center)
			if ds < 19.0 * 19.0: nearby.append({"entry": d, "ds": ds})
		nearby.sort_custom( func(a, b): return a.ds < b.ds)
		var cap: int = nearby.size()
		if OS.has_feature("mobile") or OS.has_feature("android"):
			if realm.quality == "low": cap = mini(2, cap)
			elif realm.quality == "medium": cap = mini(4, cap)
		visible_gem_lamps.clear()
		for i in range(cap): visible_gem_lamps.append(nearby[i].entry)
		for d in lamps:
			var l: OmniLight3D = d.light
			if l.visible != (d in visible_gem_lamps): l.visible = d in visible_gem_lamps
	for d in visible_gem_lamps:
		var l: OmniLight3D = d.light
		l.light_energy = 2.5 + 0.18 * sin(clock * 7.3 + float(d.phase))
		l.light_color = GemLamp.light_color(clock, float(d.phase))

func campfire_points() -> Array:
	var arr: Array = []
	for plan in PLANS:
		var r: = _sample_street(plan, -18.0)
		var p: Vector2 = r.p + _normal(r.tangent) * 4.5
		arr.append({"title": str(plan.name).to_upper() + " · BONFIRE", "position": Vector3(p.x, _ground(p.x, p.y), p.y)})
	return arr


func _safe_extent(plan: Dictionary) -> float:
	return 49.0 if int(plan.theme) == 0 else 68.0

func map_paths() -> Array: return street_paths.duplicate(true)
func merchant_points() -> Array: return merchant_records.duplicate(true)
func guard_routes() -> Array: return guard_records.duplicate(true)

func _cache_house_meshes() -> void :
	var packed: = _packed("house")
	if packed == null: return
	var inst: Node3D = packed.instantiate()
	add_child(inst)
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi: = m as MeshInstance3D
		if mi.mesh == null: continue
		house_mesh_templates.append({"mesh": mi.mesh, "xform": inst.global_transform.affine_inverse() * mi.global_transform})
	remove_child(inst);inst.free()

func _house_collision(root: Node3D, origin: Vector3, scale: float, yaw: float) -> void :
	var dim: = Vector2(5.2, 4.45) * scale
	_foundation(root, origin, dim, origin.y, yaw)
	_body_box(root, origin + Vector3.UP * 2.32 * scale, Vector3(4.52, 4.64, 3.72) * scale, yaw)
	_body_box(root, origin + Vector3.UP * 4.57 * scale, Vector3(4.62, 1.52, 3.8) * scale, yaw)

func _place_home(root: Node3D, plan: Dictionary, where: Vector2, yaw: float, scale: float, transforms: Array[Transform3D]) -> void :
	var origin: = Vector3(where.x, _ground(where.x, where.y) + 0.02, where.y)
	var b: = Basis(Vector3.UP, yaw)
	for x in [-2.35, 2.35]:
		for z in [-2.05, 2.05]:
			var q: = origin + b * Vector3(x * scale, 0, z * scale)
			origin.y = maxf(origin.y, _ground(q.x, q.z) + 0.02)
	transforms.append(Transform3D(b.scaled(Vector3.ONE * scale), origin))
	_house_collision(root, origin, scale, yaw)
	house_positions.append({"name": plan.name, "position": origin, "shop": false, "yaw": yaw})
	settlement_counts[str(plan.name)] = int(settlement_counts.get(str(plan.name), 0)) + 1

func _batch_houses(root: Node3D, plan: Dictionary, transforms: Array[Transform3D]) -> void :
	if transforms.is_empty(): return
	for part in house_mesh_templates:
		var mult: = MultiMesh.new();mult.transform_format = MultiMesh.TRANSFORM_3D
		mult.mesh = part.mesh;mult.instance_count = transforms.size()
		for i in range(transforms.size()): mult.set_instance_transform(i, transforms[i] * part.xform)
		var n: = MultiMeshInstance3D.new();n.name = str(plan.name) + "_ActualHomeBatch";n.multimesh = mult
		var orig: Material = mult.mesh.surface_get_material(0)
		if orig is StandardMaterial3D:
			var key: String = orig.resource_name.to_lower()
			if key.contains("plaster") or key.contains("slate") or key.contains("terracotta"):
				var id: String = str(orig.get_instance_id()) + "_" + str(plan.theme)
				if not variants.has(id):
					var copy: = orig.duplicate() as StandardMaterial3D
					copy.albedo_color = orig.albedo_color.lerp(plan.palette, 0.48);variants[id] = copy
				n.material_override = variants[id]
		root.add_child(n)

func _district_point(plan: Dictionary, along: float, lateral: float) -> Vector2:
	var s: = _sample_street(plan, along)
	return s.p + _normal(s.tangent) * lateral

func _record_paving_surface(points:PackedVector2Array,width:float)->void:
	if points.size()<2:return
	var bounds:=Rect2(points[0],Vector2.ZERO)
	for p in points:bounds=bounds.expand(p)
	street_surface_records.append({"points":points,"width":width,"bounds":bounds.grow(width)})

func contact_on_paving(p:Vector3)->bool:
	var pos:=Vector2(p.x,p.z)
	for rec in street_surface_records:
		if not rec.bounds.has_point(pos):continue
		var points:PackedVector2Array=rec.points
		var width:float=rec.width
		for i in range(points.size()-1):
			if pos.distance_squared_to(Geometry2D.get_closest_point_to_segment(pos,points[i],points[i+1]))<=width*width:return true
	return false

func _street_ribbon(root: Node3D, points: PackedVector2Array, width: float) -> void :
	if points.size() < 2: return
	_record_paving_surface(points,width)
	street_paths.append(points)
	var st: = SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(points.size() - 1):
		var a: Vector2 = points[i]; var b: Vector2 = points[i + 1]
		var d: Vector2 = (b - a).normalized()
		var n: = _normal(d) * width
		var subdiv: int = maxi(1, ceili(a.distance_to(b) / 0.65))
		for j in range(subdiv):
			var aa: = a.lerp(b, float(j) / subdiv); var bb: = a.lerp(b, float(j + 1) / subdiv)
			for k in range(8):
				var l: float = lerpf(-1.0, 1.0, float(k) / 8.0); var r: float = lerpf(-1.0, 1.0, float(k + 1) / 8.0)
				for p in [aa + n * l, bb + n * r, aa + n * r, aa + n * l, bb + n * l, bb + n * r]:
					st.set_uv(p * 0.31);st.add_vertex(Vector3(p.x, _ground(p.x, p.y) + 0.045, p.y))
	st.index();st.generate_normals()
	var mesh: = MeshInstance3D.new();mesh.name = "ConnectedDistrictCobblestones";mesh.mesh = st.commit();mesh.material_override = materials.stone


	if root.name == "Thornwick_NorthVillage" and is_instance_valid(realm.terrain_fill):
		mesh.material_override = realm.terrain_fill.plaza_stone_material
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;root.add_child(mesh)

func _avenue(plan: Dictionary, lateral: float, extent: float) -> PackedVector2Array:
	var pts: = PackedVector2Array()
	for i in range(ceili(extent * 2.0) + 1):
		pts.append(_district_point(plan, - extent + float(i), lateral))
	return pts

func _crossstreet(plan: Dictionary, along: float, extent: float) -> PackedVector2Array:
	var pts: = PackedVector2Array()
	for i in range(ceili(extent * 2.0) + 1):
		pts.append(_district_point(plan, along, - extent + float(i)))
	return pts

func _distance_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var q: = b - a
	if q.length_squared() < 1e-05: return p.distance_to(a)
	return p.distance_to(a + q * clampf((p - a).dot(q) / q.length_squared(), 0, 1))

func _clear_home(p: Vector2, placed: Array[Vector2], roads: Array) -> bool:
	for existing in placed:
		if existing.distance_to(p) < 6.85: return false
	for poly in roads:
		for i in range(poly.size() - 1):
			if absf(poly[i].x - p.x) > 12.0 or absf(poly[i].y - p.y) > 12.0: continue
			if _distance_segment(p, poly[i], poly[i + 1]) < 6.0: return false
	return true

func _guard_path(plan: Dictionary, name: String, points: PackedVector2Array) -> void :
	var path: Array[Vector3] = []
	for i in range(0, points.size(), 4):
		var p: Vector2 = points[i];path.append(Vector3(p.x, _ground(p.x, p.y), p.y))
	if path.size() > 1: guard_records.append({"name": str(plan.name) + " " + name, "points": path})

func _district_market(root: Node3D, plan: Dictionary, along: float, lateral: float, kind: String) -> void :
	var p: = _district_point(plan, along, lateral)
	var st: = _sample_street(plan, along)
	var n: = _normal(st.tangent)
	var yaw: = _yaw_to( - n * signf(lateral))
	var origin: = Vector3(p.x, _ground(p.x, p.y) + 0.025, p.y)
	var model: = _model(root, "potion_shop", origin, Vector3.ONE * 0.93, yaw, int(plan.theme))
	if model == null: return
	model.name = str(plan.name) + "_" + kind + "_MerchantStall"
	_foundation(root, origin, Vector2(4.3, 3.15) * 0.93, origin.y, yaw)
	_body_box(root, origin + Basis(Vector3.UP, yaw) * Vector3(0, 0.78, 0.35), Vector3(3.4, 1.56, 1.7), yaw)
	var front: = p - n * signf(lateral) * 2.55
	var title: String = kind.to_upper() + " · " + str(plan.name).to_upper()
	_text(root, Vector3(front.x, _ground(front.x, front.y) + 2.55, front.y), title, 0.006, yaw + PI)
	merchant_records.append({"type": kind, "name": title, "position": Vector3(front.x, _ground(front.x, front.y), front.y), "settlement": plan.name})
	var lamp_pos: = Vector3(front.x, _ground(front.x, front.y) + 2.3, front.y)
	var lamp: = OmniLight3D.new();lamp.position = lamp_pos;lamp.light_color = PLANS[int(plan.theme)].lamp;lamp.light_energy = 2.2;lamp.omni_range = 7.0;lamp.shadow_enabled = false;root.add_child(lamp)
	lamp.visible = false
	lamps.append({"light": lamp, "center": lamp_pos, "phase": float(plan.theme) * 1.5 + along})

func _landmark_clear(p: Vector2, placed: Array[Vector2], roads: Array, radius: float) -> bool:
	for h in placed:
		if h.distance_to(p) < radius + 4.0: return false
	for poly in roads:
		for j in range(poly.size() - 1):
			if absf(poly[j].x - p.x) > 20.0 or absf(poly[j].y - p.y) > 20.0: continue
			if _distance_segment(p, poly[j], poly[j + 1]) < radius + 3.2: return false
	return true

func _signature_district(root: Node3D, plan: Dictionary, placed: Array[Vector2], roads: Array) -> void :


	var theme: int = plan.theme
	var count: int = 1 if theme == 0 else 2
	var made: int = 0
	var anchors: Array[Vector2] = []
	for lateral in ([35.5, -35.5] if theme == 0 else [57.5, -57.5, 63.0, -63.0]):
		for off in [0.0, 18.0, -18.0, 31.0, -31.0]:
			if made >= count: break
			var p: = _district_point(plan, float(off), float(lateral))
			var radius: float = 3.8 if theme == 0 else 5.0
			if not _landmark_clear(p, placed + anchors, roads, radius): continue
			var siz: float = 1.42 if theme == 0 else (1.74 + 0.18 * float(made))
			var y: float = _ground(p.x, p.y)
			var pos: = Vector3(p.x, y, p.y)
			var tower: = _model(root, "tower", pos, Vector3.ONE * siz, float(theme) * 0.73, theme)
			if tower == null: continue
			tower.name = str(plan.name) + ["_WatchBell", "_Moonspire", "_TwilightSpire", "_IronWatch"][theme] + "_%d" % made
			_foundation(root, pos, Vector2(4.6, 4.6) * siz, y, float(theme) * 0.73)
			_body_box(root, pos + Vector3.UP * 3.9 * siz, Vector3(3.55, 7.8, 3.55) * siz, float(theme) * 0.73)
			_body_box(root, pos + Vector3.UP * 8.5 * siz, Vector3(4.4, 3.0, 4.4) * siz, float(theme) * 0.73)
			anchors.append(p);made += 1
			var nearby: = p + Vector2(4.6, 0.0)
			if _landmark_clear(nearby, placed, roads, 1.2):
				_model(root, "mushroom", Vector3(nearby.x, _ground(nearby.x, nearby.y), nearby.y), Vector3.ONE * (2.1 if theme == 1 else 1.15), 0.3)

	for i in range(0, placed.size(), 2):
		var h: Vector2 = placed[i]
		var q: = h + Vector2(cos(float(i) * 2.399), sin(float(i) * 2.399)) * 3.45
		var clear: bool = true
		for poly in roads:
			for j in range(poly.size() - 1):
				if absf(poly[j].x - q.x) > 10 or absf(poly[j].y - q.y) > 10: continue
				if _distance_segment(q, poly[j], poly[j + 1]) < 3.3: clear = false;break
			if not clear: break
		if not clear: continue
		var p: = Vector3(q.x, _ground(q.x, q.y), q.y)
		var mushroom: bool = (theme == 1 or i % 4 == 0)
		_model(root, "mushroom" if mushroom else "foliage", p, Vector3.ONE * (1.2 + 0.35 * sin(float(i))) if theme == 1 else Vector3.ONE * (0.76 + 0.16 * sin(float(i))), float(i) * 0.85)

	if theme == 1:
		for side in [-1.0, 1.0]:
			var p: = _district_point(plan, 23.0, side * 55.0)
			if _landmark_clear(p, placed + anchors, roads, 3.2):
				_model(root, "mushroom", Vector3(p.x, _ground(p.x, p.y), p.y), Vector3.ONE * 2.7, float(side) * 0.7)

func _build_dense_settlement(plan: Dictionary) -> void :
	var root: = Node3D.new();root.name = str(plan.name) + ("_Village" if int(plan.theme) == 0 else "_City");add_child(root)
	var city: bool = int(plan.theme) > 0
	var c: Vector2 = plan.center
	villages.append({"root": root, "center": Vector3(c.x, _ground(c.x, c.y), c.y), "name": plan.name})


	var along_extent: float = 49.0 if city else 36.0
	var side_extent: float = 46.5 if city else 31.0
	var lanes: Array = [0.0, -16.5, 16.5, -31.5, 31.5, -46.5, 46.5] if city else [0.0, -16.0, 16.0, -31.0, 31.0]
	var crosses: Array = [-40.0, -13.5, 13.5, 40.0] if city else [-30.0, 0.0, 30.0]
	var local_roads: Array = []
	for lane in lanes:
		var path: = _avenue(plan, float(lane), along_extent)
		_street_ribbon(root, path, 3.1 if lane == 0.0 else 2.55)
		local_roads.append(path)
	for cross in crosses:
		var path: = _crossstreet(plan, float(cross), side_extent)
		_street_ribbon(root, path, 2.65)
		local_roads.append(path)


	var placed: Array[Vector2] = []
	var transforms: Array[Transform3D] = []
	var rows: Array = [-39.0, -24.0, -8.8, 8.8, 24.0, 39.0] if city else [-23.5, -8.8, 8.8, 23.5]
	var slots: Array = [-33.0, -26.0, -19.0, -7.5, 0.0, 7.5, 19.0, 26.0, 33.0] if city else [-24.0, -16.5, -8.5, 8.5, 16.5, 24.0]
	var limit: int = 54 if city else 24
	var all_roads: Array = local_roads.duplicate()


	for poly in base_paths:
		for j in range(poly.size() - 1):
			if poly[j].distance_to(c) < 120.0 or poly[j + 1].distance_to(c) < 120.0:
				all_roads.append(PackedVector2Array([poly[j], poly[j + 1]]))
	for row in rows:
		for slot in slots:
			var pos: = _district_point(plan, float(slot), float(row))
			if not _clear_home(pos, placed, all_roads): continue
			var r: = _sample_street(plan, float(slot)); var toward: Vector2 = - _normal(r.tangent) * signf(float(row))
			_place_home(root, plan, pos, _yaw_to(toward), 0.92 + 0.09 * sin(float(slot) * 0.39 + float(row)), transforms);placed.append(pos)

	for row in rows:
		for slot in [-47.0, 47.0, -53.0, 53.0, -59.0, 59.0]:
			if transforms.size() >= limit: break
			var pos: = _district_point(plan, float(slot), float(row))
			if not _clear_home(pos, placed, all_roads): continue
			var r: = _sample_street(plan, float(slot)); var toward: Vector2 = - _normal(r.tangent) * signf(float(row))
			_place_home(root, plan, pos, _yaw_to(toward), 0.94, transforms);placed.append(pos)
	if transforms.size() < limit:
		for row in [-55.0, 55.0]:
			for slot in [-7.5, 7.5, -23.0, 23.0, 0.0, -30.0, 30.0]:
				if transforms.size() >= limit: break
				var pos: = _district_point(plan, float(slot), float(row))
				if not _clear_home(pos, placed, all_roads): continue
				var r: = _sample_street(plan, float(slot)); var toward: Vector2 = - _normal(r.tangent) * signf(float(row))
				_place_home(root, plan, pos, _yaw_to(toward), 0.94, transforms);placed.append(pos)
	_batch_houses(root, plan, transforms)
	_signature_district(root, plan, placed, all_roads)

	var kinds: Array = ["potion", "general"] if not city else ["potion", "tavern", "forge", "skills", "general"]
	for i in range(kinds.size()):
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var off: float = - along_extent + 4.0 + float(i) * 4.3

		var lat: float = side * (side_extent + 5.4)
		_district_market(root, plan, off, lat, str(kinds[i]))

	for off in crosses:
		for side in [-1.0, 1.0]:
			var r: = _sample_street(plan, float(off) + 3.8)
			_lantern(root, r.p + _normal(r.tangent) * side * 5.2, int(plan.theme), r.tangent)
	_guard_path(plan, "Main Watch", _avenue(plan, 0.0, along_extent - 2.0))
	if city: _guard_path(plan, "District Watch", _avenue(plan, 16.5, along_extent - 2.0))
	_sign(root, plan, - along_extent)
	_sign(root, plan, along_extent)
	_batch_static_props(root);_make_villagers(root, plan);root.visible = false

func _build_thornwick_expansion() -> void :
	var plan: Dictionary = {"name": "Thornwick", "theme": 0, "palette": Color(0.84, 0.68, 0.49), "center": Vector2(0, 30)}
	var root: = Node3D.new();root.name = "Thornwick_NorthVillage";add_child(root)
	villages.append({"root": root, "center": Vector3(0, _ground(0, 30), 30), "name": "Thornwick"})

	var transforms: Array[Transform3D] = []
	settlement_counts["Thornwick"] = 11
	for j in range(6):
		var z: float = 13.5 + float(j) * 8.6
		for side in [-1.0, 1.0]:
			var pos: = Vector2(realm.path_x(z) + side * 9.0, z)
			_place_home(root, plan, pos, _yaw_to(Vector2( - side, 0)), 0.95 + 0.05 * sin(z + side), transforms)
	var z: float = 65.1
	_place_home(root, plan, Vector2(realm.path_x(z) + 9.0, z), _yaw_to(Vector2(-1, 0)), 0.95, transforms)
	_batch_houses(root, plan, transforms)
	for side in [-1.0, 1.0]:
		var road: = PackedVector2Array()
		for i in range(61):
			var zz: float = 9.0 + float(i)
			road.append(Vector2(realm.path_x(zz) + side * 16.5, zz))
		_street_ribbon(root, road, 2.35)
	for zz in [9.0, 61.0]:
		var road: = PackedVector2Array()
		for i in range(34): road.append(Vector2(realm.path_x(zz) - 16.5 + float(i), zz))
		_street_ribbon(root, road, 2.4)
	var patrol: = PackedVector2Array()
	for i in range(51):
		var zz: float = 9.0 + float(i);patrol.append(Vector2(realm.path_x(zz), zz))
	_guard_path(plan, "North Watch", patrol)
	_batch_static_props(root);root.visible = false
