extends Node3D
## VillageBuilder — v0.4.2 dense towns from the CC0 village GLB
## pack (res://assets/models/village_glb/).
##
## Capital +84 buildings, outer villages +50-56 each, plus
## Westwatch/Ember Pass hamlets. Buildings are MultiMesh per
## model type per village (few draw calls), visibility-ranged
## (LOD culling), village holders hidden beyond 420 m (chunk
## culling), and box collision shapes are only enabled when the
## player is within 75 m (near-only collision) — Low stays 30+.

const DIR := "res://assets/models/village_glb/"
const TYPES: Array = [
	["house__low-poly-medieval-house.glb", 7.5],
	["house__medieval-house.glb", 8.5],
	["house__medieval-timber-frame-house.glb", 8.0],
	["tavern__medieval-timber-tavern.glb", 9.5],
	["blacksmith__medieval-blacksmith-forge.glb", 7.0],
	["market__wooden-market-stall.glb", 4.2],
	["well__old-stone-wishing-well.glb", 3.2],
	["watchtower__low-poly-wooden-watchtower.glb", 11.0],
	["windmill__medieval-windmill.glb", 13.0],
]
# name, centre, added buildings, ring radius, seed
# v0.6.1 declutter: ring radius x1.8 (same house counts spread
# over ~3x the area) — wide streets, open squares, no walls.
const TOWNS: Array = [
	["Capital", Vector3(-8, 0, 4), 92, 119.0, 11],
	["Emberford", Vector3(0, 0, 150), 62, 101.0, 22],
	["Willowmere", Vector3(-27, 0, 82), 58, 90.0, 33],
	["Stonepeak", Vector3(-58, 0, 18), 58, 90.0, 44],
	["Mushroom Outpost", Vector3(48, 0, 88), 56, 86.0, 55],
	["Westwatch", Vector3(-1800, 0, 700), 42, 72.0, 66],
	["Ember Pass", Vector3(2300, 0, -850), 42, 72.0, 77],
]

var art: ArtBuilder
var building_counts: Dictionary = {}
var _holders: Array = [] # {root, centre}
var _colliders: Array = [] # {shape, pos}
var _timer: float = 0.0
var _meshes: Dictionary = {}


func setup(main: Node3D, art_builder: ArtBuilder) -> void:
	art = art_builder
	add_to_group("village_builder")
	for town in TOWNS:
		_build_town(town[0], town[1], town[2], town[3], town[4])
	print("VillageBuilder building counts: ", building_counts)


func _mesh_for(file: String) -> Mesh:
	if _meshes.has(file):
		return _meshes[file]
	if not ResourceLoader.exists(DIR + file):
		var house := ArrayMesh.new()
		var parts := [
			[BoxMesh.new(), Vector3(1.18,1.2,1.18),Vector3(0,-0.35,0),Color("66544a")],
			[PrismMesh.new(),Vector3(1.36,0.70,1.36),Vector3(0,0.60,0),Color("302b32")],
			[BoxMesh.new(),Vector3(0.27,0.63,0.04),Vector3(0,-0.635,0.59),Color("281d19")]]
		for side in [-1,1]:
			parts.append([BoxMesh.new(),Vector3(0.17,0.25,0.04),Vector3(side*0.38,-0.32,0.59),Color("cc853b")])
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in parts:
			var primitive: PrimitiveMesh = part[0]
			primitive.set("size",part[1])
			var arrays := primitive.get_mesh_arrays()
			for idx in arrays[Mesh.ARRAY_INDEX]:
				st.set_color(part[3])
				st.set_normal(arrays[Mesh.ARRAY_NORMAL][idx])
				st.add_vertex(arrays[Mesh.ARRAY_VERTEX][idx]+part[2])
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		st.set_material(mat)
		st.commit(house)
		_meshes[file] = house
		return house
	var scene := load(DIR + file) as PackedScene
	if scene == null:
		return null
	var inst := scene.instantiate()
	var found: Mesh = null
	var stack: Array = [inst]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D and found == null:
			found = (n as MeshInstance3D).mesh
	inst.free()
	_meshes[file] = found
	return found


func _build_town(town_name: String, centre: Vector3, count: int,
		radius: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919
	var holder := Node3D.new()
	holder.name = "Town_" + town_name.replace(" ", "")
	add_child(holder)
	_holders.append({"root": holder, "centre": centre})
	var by_type: Dictionary = {}
	var placed := 0
	var tries := 0
	var placed_pos: Array = []
	while placed < count and tries < count * 300:
		tries += 1
		# Streets: concentric rings + radial lanes; buildings sit
		# in blocks between streets, facing the nearest street.
		var ring := rng.randi_range(1, 4)
		var r := radius * (0.34 + 0.2 * ring) \
			+ rng.randf_range(-3.0, 3.0)
		var angle := rng.randf() * TAU
		# Keep radial street lanes (every 45 deg) clear.
		var lane := fposmod(angle, PI / 4.0)
		if lane < 0.17 or lane > PI / 4.0 - 0.17: # wide radial streets
			continue
		var pos := centre + Vector3(cos(angle) * r, 0, sin(angle) * r)
		# Keep the main north-south road + core clear.
		if absf(pos.x) < 12.0 and pos.z > -90.0 and pos.z < 190.0:
			continue
		if pos.distance_to(centre) < radius * 0.42: # wide open square
			continue
		# Never crowd another town's square or a placed neighbour.
		var crowded := false
		for other in TOWNS:
			if other[1] != centre and pos.distance_to(other[1]) < 30.0:
				crowded = true
				break
		if not crowded:
			for pp in placed_pos:
				if pos.distance_squared_to(pp) < 144.0: # 12 m apart
					crowded = true
					break
		if crowded:
			continue
		var type_idx := rng.randi() % 6
		if placed % 17 == 16:
			type_idx = 6 # well
		elif placed % 23 == 22:
			type_idx = 7 # watchtower
		elif placed == count - 1:
			type_idx = 8 # windmill on the edge
		var file: String = TYPES[type_idx][0]
		var target_h: float = TYPES[type_idx][1]
		var k := target_h / 1.9 * rng.randf_range(0.9, 1.12)
		var yaw := -angle + PI * 0.5 + rng.randf_range(-0.15, 0.15)
		var xf := Transform3D(
			Basis(Vector3.UP, yaw).scaled(Vector3.ONE * k),
			pos - centre + Vector3(0, k * 0.95, 0))
		if not by_type.has(file):
			by_type[file] = []
		by_type[file].append(xf)
		_add_collider(holder, pos, k * 1.9, yaw)
		placed_pos.append(pos)
		placed += 1
	# v0.4.6: quadrant-split MultiMeshes (19k-tri GLB houses):
	# frustum + visibility culling drops off-screen quadrants
	# instead of drawing the whole town every frame.
	for file in by_type:
		var mesh := _mesh_for(file)
		if mesh == null:
			continue
		# v0.4.8: 24 m cells (was 4 quadrants with ~70 m AABBs that
		# defeated frustum/visibility culling — whole town drawn).
		var quadrants: Dictionary = {}
		for xf in by_type[file]:
			var o: Vector3 = (xf as Transform3D).origin
			var q := Vector2i(floori(o.x / 24.0), floori(o.z / 24.0))
			if not quadrants.has(q):
				quadrants[q] = []
			quadrants[q].append(xf)
		for q in quadrants:
			var xforms: Array = quadrants[q]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = xforms.size()
			for i in xforms.size():
				mm.set_instance_transform(i, xforms[i])
			var mmi := MultiMeshInstance3D.new()
			mmi.name = "Buildings_" + file.get_basename()
			mmi.multimesh = mm
			mmi.cast_shadow = \
				GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.lod_bias = 0.25
			var qpos := centre + Vector3(
				(float(q.x) + 0.5) * 24.0, 0,
				(float(q.y) + 0.5) * 24.0)
			mmi.position = qpos
			# Instances are centre-relative; shift into quadrant.
			for i in xforms.size():
				var xf: Transform3D = xforms[i]
				xf.origin -= qpos - centre
				mm.set_instance_transform(i, xf)
			mmi.custom_aabb = AABB(
				Vector3(-20, -2, -20), Vector3(40, 30, 40))
			mmi.visibility_range_end = 40.0
			mmi.add_to_group("town_buildings")
			mmi.visibility_range_end_margin = 6.0
			holder.add_child(mmi)
	# Market square + farm fields + perimeter wall segments.
	for i in 5:
		var a := TAU * float(i) / 5.0 + 0.4
		var stall_pos := centre + Vector3(cos(a), 0, sin(a)) \
			* radius * 0.46
		# v0.5.9: Emberford ring stalls landed at |x|~5 in the
		# High Street corridor, walling off the vista. Keep the
		# street clear; side stalls (|x| >= 9) stay.
		if town_name == "Emberford" and absf(stall_pos.x) < 14.0:
			continue
		var mesh := _mesh_for(TYPES[5][0])
		if mesh != null:
			var mmi := MeshInstance3D.new()
			mmi.name = "MarketStall"
			mmi.mesh = mesh
			mmi.scale = Vector3.ONE * (4.2 / 1.9)
			mmi.position = stall_pos + Vector3(0, 2.1, 0)
			mmi.rotation.y = -a
			mmi.visibility_range_end = 35.0
			mmi.add_to_group("town_stalls")
			holder.add_child(mmi)
			_add_collider(holder, stall_pos, 4.2, -a)
			placed += 1
	for i in 6:
		var a := TAU * float(i) / 6.0 + 0.2
		var field_pos := centre + Vector3(cos(a), 0, sin(a)) \
			* (radius + 16.0)
		art._box(holder, "FarmField",
			field_pos + Vector3(0, 0.06, 0),
			Vector3(18, 0.12, 12),
			art._mat("grass", Vector3(8, 6, 1),
				Color(0.85, 0.75, 0.4) if i % 2 == 0
				else Color(0.45, 0.62, 0.3)),
			false, Vector3(0, a, 0), false)
	# v0.6.1: TownWall perimeter DELETED (all villages) — open
	# exits marked with lantern posts + signposts instead.
	for i in 4:
		var a := TAU * float(i) / 4.0 + PI / 4.0
		var exit_pos := centre + Vector3(cos(a), 0, sin(a)) * (radius * 0.95)
		if absf(exit_pos.x) < 8.0 and exit_pos.z > -90.0 and exit_pos.z < 190.0:
			exit_pos.x = signf(exit_pos.x + 0.01) * 9.0
		art._box(holder, "ExitSignpost", exit_pos + Vector3(0, 1.1, 0),
			Vector3(0.18, 2.2, 0.18), art._mat("wood", Vector3.ONE), true,
			Vector3.ZERO, false)
		art._box(holder, "ExitSignBoard", exit_pos + Vector3(0, 1.9, 0),
			Vector3(1.6, 0.4, 0.08), art._mat("wood", Vector3.ONE), false,
			Vector3(0, -a, 0), false)
		art._box(holder, "ExitLantern", exit_pos + Vector3(1.4, 2.3, 0),
			Vector3(0.34, 0.44, 0.34),
			art._mat("window_glow", Vector3.ONE, Color.WHITE, 0.8), false,
			Vector3.ZERO, false)
	if town_name == "Emberford":
		placed += _build_high_street(holder)
	building_counts[town_name] = placed


## v0.5.9 Emberford High Street vista (reference loading art):
## authored house rows facing the north road so spawn frames a
## real street — half-timbered houses, giant purple mushrooms,
## warm lanterns, wet puddles — instead of an empty field with
## the ring houses 30 m away. Corridor stays 8-10 m+ clear:
## houses at |x| >= 10.5, props at |x| >= 5.2, puddles flat.
## All inside the Emberford holder (chunk-hidden with the town),
## emissive-only lanterns (existing omni pools light the street),
## near-only colliders via _add_collider. ~40 extra draw calls
## only while the town holder is visible.
func _build_high_street(holder: Node3D) -> int:
	var added := 0
	# Wet cobble street slab (reference): one draw call, ground
	# slab exempt from perf caps, top at y=0.04 flush with road.
	art._box(holder, "HighStreetCobble", Vector3(0, 0.02, 150),
		Vector3(13.0, 0.04, 66), art._mat("cobble", Vector3(4, 26, 1)),
		false, Vector3.ZERO, false)
	var house_types := [2, 1, 0, 3, 2, 0, 1, 2] # timber/medieval/low/tavern
	# Rows dodge the authored NPC spots (Borin 11.2/148.6,
	# Sella -9.6/147, Tomas -10.8/156) and their core houses.
	var rows := [
		[-15.0, 122.0], [15.5, 130.5], [-16.0, 138.0],
		[15.0, 162.0], [-15.5, 170.5], [16.0, 178.0],
	]
	for i in rows.size():
		var pos := Vector3(rows[i][0], 0, rows[i][1])
		var type_idx: int = house_types[i]
		var mesh := _mesh_for(TYPES[type_idx][0])
		if mesh == null:
			continue
		var target_h: float = TYPES[type_idx][1]
		var mmi := MeshInstance3D.new()
		mmi.name = "HighStreetHouse"
		mmi.mesh = mesh
		mmi.scale = Vector3.ONE * (target_h / 1.9)
		mmi.position = pos + Vector3(0, target_h * 0.5, 0)
		# Face the road: west row faces east, east row faces west.
		mmi.rotation.y = PI * 0.5 if pos.x < 0.0 else -PI * 0.5
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 62.0
		mmi.visibility_range_end_margin = 8.0
		mmi.add_to_group("town_buildings")
		holder.add_child(mmi)
		_add_collider(holder, pos, target_h, mmi.rotation.y)
		added += 1
	# Giant purple mushrooms framing the street (reference art).
	var cap_mat := art._flat(Color(0.64, 0.36, 0.74), 0.75)
	var stem_mat := art._flat(Color(0.84, 0.76, 0.68), 0.15)
	var spot_mat := art._flat(Color(0.92, 0.88, 0.95), 0.2)
	for spec in [[-7.6, 137.0, 4.4], [7.8, 145.0, 3.6],
			[-7.8, 160.0, 3.9], [7.6, 168.0, 4.7],
			[-6.9, 150.5, 2.6], [7.0, 133.0, 2.4]]:
		var base := Vector3(spec[0], 0, spec[1])
		var h: float = spec[2]
		art._cyl(holder, "GiantMushroomStem",
			base + Vector3(0, h * 0.32, 0), h * 0.18, h * 0.64,
			stem_mat, h * 0.12, Vector3.ZERO, 10, true, false)
		art._sphere(holder, "GiantMushroomCap",
			base + Vector3(0, h * 0.72, 0), h * 0.30, cap_mat,
			Vector3(1, 0.52, 1), false)
		for j in 4:
			var a := float(j) * 1.7 + h
			art._sphere(holder, "MushroomSpot",
				base + Vector3(cos(a) * h * 0.2, h * 0.86,
					sin(a) * h * 0.2), h * 0.045, spot_mat,
				Vector3(1, 0.4, 1), false)
	# Warm lantern posts along both verges (emissive only).
	var post_mat := art._mat("dark_wood")
	var lamp_mat := art._mat("window_glow", Vector3.ONE,
		Color(1.0, 0.72, 0.38), 1.6)
	for i in 6:
		var side := -1.0 if i % 2 == 0 else 1.0
		var pos := Vector3(side * 5.4, 0, 132.0 + float(i) * 8.4)
		art._cyl(holder, "StreetLanternPost",
			pos + Vector3(0, 1.55, 0), 0.07, 3.1, post_mat,
			-1.0, Vector3.ZERO, 8, true, false)
		art._box(holder, "StreetLanternArm",
			pos + Vector3(-side * 0.35, 3.05, 0),
			Vector3(0.8, 0.08, 0.08), post_mat, false,
			Vector3.ZERO, false)
		art._box(holder, "StreetLantern",
			pos + Vector3(-side * 0.68, 2.78, 0),
			Vector3(0.3, 0.42, 0.3), lamp_mat, false,
			Vector3.ZERO, false)
		art._cyl(holder, "StreetLanternCap",
			pos + Vector3(-side * 0.68, 3.06, 0), 0.3, 0.16,
			post_mat, 0.05, Vector3.ZERO, 8, false, false)
	# Wet puddles catching lantern/moon light on the cobbles.
	var puddle_mat := StandardMaterial3D.new()
	puddle_mat.albedo_color = Color(0.25, 0.31, 0.43)
	puddle_mat.metallic = 0.35
	puddle_mat.roughness = 0.16
	puddle_mat.emission_enabled = true
	puddle_mat.emission = Color(0.16, 0.20, 0.34)
	puddle_mat.emission_energy_multiplier = 0.18
	for spec in [[-1.8, 140.0, 1.7], [2.2, 149.0, 1.3],
			[-2.4, 158.0, 2.0], [1.6, 166.0, 1.5],
			[0.4, 134.0, 1.1]]:
		var puddle := art._cyl(holder, "WetPuddle",
			Vector3(spec[0], 0.055, spec[1]), spec[2], 0.03,
			puddle_mat, -1.0, Vector3.ZERO, 18, false, false)
		puddle.scale = Vector3(1, 1, 0.72)
	# Barrels + crates at the verges (never in the corridor).
	for spec in [[-6.6, 141.5], [6.7, 154.0], [-6.7, 164.5]]:
		art._cyl(holder, "StreetBarrel",
			Vector3(spec[0], 0.45, spec[1]), 0.36, 0.9,
			art._mat("wood_planks"), 0.32, Vector3.ZERO, 10,
			true, false)
		art._box(holder, "StreetCrate",
			Vector3(spec[0] + 0.85, 0.35, spec[1] + 0.4),
			Vector3(0.7, 0.7, 0.7), art._mat("wood_planks"),
			true, Vector3(0, 0.4, 0), false)
	return added


func _add_collider(holder: Node3D, pos: Vector3,
		target_h: float, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.name = "BuildingCollider"
	body.collision_layer = 1
	body.collision_mask = 1
	body.position = pos
	body.rotation.y = yaw
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	var w := target_h * 0.62
	box.size = Vector3(w, target_h, w)
	shape.shape = box
	shape.position = Vector3(0, target_h * 0.5, 0)
	shape.disabled = false # solid even before first proximity update
	body.add_child(shape)
	holder.add_child(body)
	_colliders.append({"shape": shape, "pos": pos})


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.8
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var p := player.global_position
	for entry in _holders:
		var near: bool = p.distance_to(entry["centre"]) < [78.0, 90.0, 120.0, 150.0][Settings.effective_tier()]
		(entry["root"] as Node3D).visible = near
	for entry in _colliders:
		var shape := entry["shape"] as CollisionShape3D
		if shape == null or not is_instance_valid(shape):
			continue
		var should_enable: bool = p.distance_squared_to(entry["pos"]) < 5625.0 # 75 m
		if shape.disabled == should_enable:
			shape.disabled = not should_enable
