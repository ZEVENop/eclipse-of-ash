extends Node3D

var library: Dictionary = {}
var landmarks: Array[Node3D] = []
var lights: Array[OmniLight3D] = []
var scenery: Array[Node3D] = []
var obstacles: Array[Vector3] = []
var sun: Node3D
var moon: Node3D


var landmark_faces: Array[Dictionary] = []
var landmark_mouths: Array[Node3D] = []
var visible_lamps: Array[OmniLight3D] = []
var cull_clock: float = 1.0
var effect_clock: float = 1.0
var ambient_tick:float=0.0
var central_villager_life=preload("res://world/central_villager_life_v69.gd").new()
var face_tick:float=0.0
var cull_camera: = Vector3.INF
var mobile_scene: bool = false
var perf_clock: float = 0.0
var perf_slow: int = 0
var perf_fast: int = 0
var perf_shadow_reduced: = false
# Default gameplay uses a stable 60fps target first, lowering 3D resolution
# (not UI/touch geometry) and dynamic shadows before a sustained 30fps fallback.
const PERF_SCALES:Array[float]=[0.90,0.80,0.70,0.60,0.60]
var perf_tier:int=1
var perf_30_hold:bool=false
var moon_constellation: Node3D
var alchemist: Node3D
const StoryNPC=preload("res://world/npc_presentation_v22.gd")
const StoryActor=preload("res://combat/actor.gd")
var storm_light: DirectionalLight3D
var rng: = RandomNumberGenerator.new()
var atmosphere: Environment
var demon_realm: Node3D
var time: = 0.0
var quality: = "medium"
var moon_light: DirectionalLight3D
const DayNightCycle = preload("res://world/day_night.gd")
var day_night: Node
var villagers: Array[Dictionary] = []
var street_props: Array[Node3D] = []
var puddles: Array[MeshInstance3D] = []
var grounded_materials: Dictionary = {}
var settlement_day_grade:RefCounted
var guided_ashlar_enabled:=false
var guided_ashlar_originals:Dictionary={}
var story_gate_detail:Node3D
var motes: MultiMeshInstance3D
var mote_offsets: Array[Vector3] = []
var mote_phase: Array[float] = []
var detail_materials: Dictionary = {}
var normal_map: ImageTexture
var surface_amendments: Dictionary = {}
const GemLamp = preload("res://world/gem_lamp.gd")
var retro_world: Node3D
var road_visual_rows: Array[Node3D] = []
var road_visual_stats: Dictionary = {}
var scenery_batch_stats: Dictionary = {}
var scenery_batches: Array[Dictionary] = []
var nearby_building_batches:Node3D
var simple_building_batch_requested:=false
var mossvale_giant_records:Array[Dictionary]=[]
var mossvale_giant_detail:RefCounted
var face_tree_draw_batches: Node3D
var mature_face_bark:RefCounted
var terrain_mesh: MeshInstance3D
var terrain_fill: Node3D
var ascent_boundaries: StaticBody3D
var gate_nodes: Array[Node3D] = []
var tower_nodes: Array[Node3D] = []
var shop_node: Node3D
var central_footings: Node3D
var keep_node: Node3D
const OriginalTerrain = preload("res://world/original_terrain.gd")
const CavernGeometry = preload("res://world/cavern_geometry.gd")
const ORIGINAL_NORTH_LIMIT: float = 398.0
const MAP_HALF: float = 400.0


const MOON_LAKE_LEVEL: float = -0.7
const MOON_LAKE_BASINS: Array[Vector4] = [Vector4(-68, 132, 43, 32), Vector4(-103, 166, 12, 10), Vector4(-48, 172, 11, 9), Vector4(-93, 151, 13, 13), Vector4(-54, 159, 10, 12)]
const MOON_LAKE_DEPTHS: Array[float] = [4.8, 2.3, 2.2, 1.6, 1.5]
const MOON_LAKE_REST: = Vector2(-18, 137)
const HELIAC_RIVER_LEVEL: float = -5.42
const HELIAC_NORTH: float = -34.0
const HELIAC_SOUTH: float = -92.0
const HELIAC_HALF: float = 3.05
const BYPASS_HALF: float = 3.2
var bridge_water_v14: Node3D
var bypass_route_points: Array[Vector3] = []
const BYPASS_INDEX_CELL:float=16.0
var bypass_index:Dictionary={}
var bypass_index_count:int=-1

const LORD_ARENA_PADS: Array[Vector2] = [Vector2(-210, -128), Vector2(218, -118), Vector2(95, -285)]
const HAMLET_PADS: Array[Vector2] = [Vector2(46, 3020), Vector2(3020, 46), Vector2(-62, -3020), Vector2(-3020, -62)]
const CITY_PAD_CORE: Array[float] = [48.0, 67.0, 67.0, 67.0]
const NEW_PALACE_PAD: = Vector2(-2910, -60)
var expanse: Node3D
const NEW_FORTRESS_PAD: = Vector2(285, 145)
const LAIR_PADS: Array[Vector2] = [Vector2(-247, 122), Vector2(-142, -116), Vector2(125, 174), Vector2(260, 185)]
var district_paths: Array = []
var direction_signs: Array[Node3D] = []
var obstacle_grid: Dictionary = {}
var castle_footprint: Rect2 = Rect2(Vector2(0.372725, -244.88), Vector2(16.8, 36.54))
var castle_floor_y: float = 17.55
var bypass_controls: Array[Vector3] = []
var cavern_fill: Node3D
var ripple_shader: Shader
var kingdom: Node3D
var map_pins: = [
	{"name": "Thornwick · Sanctuary", "z": -10.0}, 
	{"name": "Heliac Bridge", "z": -68.0}, 
	{"name": "Outer Forest", "z": -84.0}, 
	{"name": "Deep Forest", "z": -101.0}, 
	{"name": "Cave Entrance", "z": -120.0}, 
	{"name": "Inner Cave", "z": -141.0}, 
	{"name": "Obsidian Castle", "z": -191.0}, 
	{"name": "The Embered Flagon", "z": -5.5, "x": -2.0, "poi": "tavern"}, 
	{"name": "RIEL", "z": -7.5, "x": -3.2, "poi": "riel"}, 
	{"name": "Alchemist", "z": -13.0, "x": 3.1, "poi": "shop"}, 
	{"name": "Blacksmith", "z": -24.0, "x": -3.2, "poi": "forge"}, 
	{"name": "Shrine", "z": -34.0, "x": 3.8, "poi": "shrine"}, 
	{"name": "Eye Mountain", "z": -86.0, "x": 10.0, "poi": "mountain"}, 
]


func path_x(z: float) -> float:
	if z > -46.0: return sin(z * 0.065) * 1.6
	var valley: float = sin((z + 46.0) * 0.07) * 3.0
	var climb: float = sin((z + 106.0) * 0.105) * 7.0 + sin((z + 106.0) * 0.048) * 3.0

	if z > -102.0: return valley
	if z > -110.0: return lerpf(valley, climb, smoothstep(102.0, 110.0, - z))
	return climb

func road_y(z: float) -> float:
	var valley: float = 0.3 + sin(z * 0.06) * 0.28
	var climb: float = 0.55 + minf(17.0, ( - z - 105.0) * 0.174)
	if z > -102.0: return valley
	if z > -109.0: return lerpf(valley, climb, smoothstep(102.0, 109.0, - z))
	return climb

func tangent_factor(z: float) -> float:
	var dx: float = (path_x(z + 0.45) - path_x(z - 0.45)) / 0.9
	return sqrt(1.0 + dx * dx)

func road_yaw(z: float) -> float:
	return atan2(path_x(z - 1.0) - path_x(z + 1.0), -2.0) + PI

func plaza_factor(z: float) -> float:

	return (1.0 - smoothstep(2.0, 9.0, z)) * (1.0 - smoothstep(29.0, 38.0, - z))

func plaza_pavement_half(z: float) -> float:
	return 2.72 + 4.08 * plaza_factor(z)

func narrow_ascent_factor(z: float) -> float:
	var depth: float = - z
	return smoothstep(152.0, 160.0, depth) * (1.0 - smoothstep(185.0, 192.0, depth))

func ascent_shelf_half(z: float) -> float:
	var depth: float = - z
	var factor: float = tangent_factor(z)
	var court: float = smoothstep(185.0, 193.0, depth) * (1.0 - smoothstep(201.0, 209.8, depth))
	var broad: float = maxf(4.7 * factor + 3.4 * factor * court, cave_shelf_width(z))
	var target: float = lerpf(broad, 3.6 * factor, narrow_ascent_factor(z))
	if depth < 112.0: return lerpf(2.75, target, smoothstep(104.0, 112.0, depth))
	if depth > 202.0: return lerpf(target, 2.75, smoothstep(202.0, 210.0, depth))
	return target

func pavement_half(z: float) -> float:
	if z > -40.0: return plaza_pavement_half(z)
	if z <= -112.0:
		var narrow: float = narrow_ascent_factor(z)
		var margin: float = lerpf(0.33, 0.17, narrow)
		return clampf(ascent_shelf_half(z) / tangent_factor(z) - margin, lerpf(4.36, 3.35, narrow), 6.8)
	if z <= -104.0: return lerpf(2.72, 4.36, smoothstep(104.0, 112.0, - z))
	return 2.72

func _cliff_weight(z: float) -> float:

	if z < -112.0 or (z < -48.0 and z > -74.0): return 1.0
	if z < -106.0: return smoothstep(0.0, 6.0, - z - 106.0)
	if z < -74.0 and z > -79.0: return 1.0 - smoothstep(0.0, 5.0, - z - 74.0)
	if z < -44.0 and z >= -48.0: return smoothstep(0.0, 4.0, - z - 44.0)
	return 0.0

func cave_shelf_width(z: float) -> float:

	var depth: float = - z
	var envelope: float = smoothstep(113.0, 118.0, depth) * (1.0 - smoothstep(150.0, 154.0, depth))
	return 2.75 + envelope * (4.35 + 0.45 * sin((depth - 118.0) * 0.42))

func _local_height(x: float, z: float) -> float:
	var d: float = absf(x - path_x(z))
	var y: float = road_y(z)
	var core: float = 2.75
	if narrow_ascent_factor(z) > 0.0: core = minf(core, ascent_shelf_half(z))
	if d < core: return y
	var plaza: float = plaza_factor(z)
	var open_ground: float = 2.75 + 5.7 * plaza
	if plaza > 0.0 and d < open_ground: return y
	var f: float = smoothstep(open_ground, maxf(open_ground + 3.2, 8.0), d)

	var inherited: float = y + f * (0.3 + sin(x * 0.34 + z * 0.23) * 0.67 + cos(x * 0.21 - z * 0.31) * 0.56)
	var cave_width: float = ascent_shelf_half(z) if z < -104.0 else 2.75
	if z <= -112.0 and z >= -202.0 and d < cave_width: return y
	var cliff_d: float = maxf(0.0, d - (cave_width - 2.75))
	var exposed: float = smoothstep(151.0, 158.0, - z) * (1.0 - smoothstep(193.0, 202.0, - z))
	var side_phase: float = 1.0 if x > path_x(z) else -1.0
	var sloping_width: float = 8.0 + exposed * (1.8 * sin(z * 0.19 + side_phase * 1.7) + 1.0 * sin(z * 0.47 - side_phase))
	sloping_width = lerpf(sloping_width, 4.65 + 0.34 * sin(z * 0.37 + side_phase), narrow_ascent_factor(z))
	var cliff_f: float = smoothstep(2.75, sloping_width, cliff_d)
	var shelf_wave: float = 0.12 * sin(x * 0.35 + z * 0.29) * smoothstep(cave_width, cave_width + 1.0, d) * smoothstep(2.75, 4.6, cave_width)
	var cliff: float = y + shelf_wave - cliff_f * (7.0 + minf(cliff_d, 22.0) * 0.68)


	var storm_depth: float = smoothstep(151.0, 159.0, - z) * (1.0 - smoothstep(191.0, 201.0, - z))
	var shoulder: float = maxf(0.0, d - cave_width)
	var abyss: float = smoothstep(1.25, 10.5 + 2.3 * sin(z * 0.21 + side_phase * 1.64), shoulder) * (1.0 - smoothstep(25.0, 45.0, shoulder))
	var strata: float = 3.0 * sin(z * 0.34 + x * 0.23) + 1.65 * sin(z * 0.68 - x * 0.36) + 1.2 * cos(x * 0.81 + z * 0.19)
	cliff -= storm_depth * abyss * (20.0 + strata)


	var strata_mask: float = smoothstep(1.0, 4.2, shoulder) * (1.0 - smoothstep(23.0, 39.0, shoulder))
	cliff += storm_depth * strata_mask * (1.45 * sin(shoulder * 1.17 + z * 0.25 + side_phase) + 0.85 * cos(z * 0.67 + shoulder * 0.88))
	var steep: float = _cliff_weight(z)
	var first: float = lerpf(inherited, cliff, steep)
	if d < 10.75 or z <= -202.0: return first

	var meadow: float = 1.6 + 2.1 * sin(x * 0.085 + z * 0.059) + 1.9 * cos(z * 0.046 - x * 0.068) + 0.52 * sin(x * 0.21 + z * 0.16)
	var grass_h: float = first + smoothstep(10.75, 30.0, d) * meadow
	var ravine_bank: float = cliff + smoothstep(22.0, 50.0, d) * (4.8 + 3.3 * sin(x * 0.094 + z * 0.048) + 2.4 * cos(z * 0.084 - x * 0.059))
	var broad: float = lerpf(grass_h, ravine_bank, steep)

	var side_center: float = path_x(z) + (30.5 + 2.0 * sin(z * 0.11)) * (1.0 if z > -49.0 else -1.0)
	var stream_f: float = exp( - pow(absf(x - side_center) / 3.6, 2.0))
	broad -= stream_f * 1.16 * (1.0 - steep)

	var ridge: float = 0.6 * (1.0 - absf(sin(z * 0.061 + d * 0.041))) + 0.27 * (1.0 - absf(sin(d * 0.12 - z * 0.083))) + 0.13 * absf(sin(z * 0.25 + d * 0.19))
	var mountain_f: float = smoothstep(44.0, 84.0, d) * (1.0 - 0.64 * smoothstep(142.0, 190.0, d))
	var distant: float = mountain_f * (6.5 + pow(ridge, 1.4) * 28.0 + 3.5 * sin(x * 0.043 - z * 0.03))

	var seam_f: float = 1.0 - smoothstep(188.0, 202.0, - z)
	return lerpf(first, broad + distant, seam_f)

func _outer_height(x: float, z: float) -> float:

	var rolling: float = 3.6 + 3.7 * sin(x * 0.014 + z * 0.013) + 2.9 * cos(z * 0.018 - x * 0.011) + 1.55 * sin(x * 0.038 + z * 0.027)
	var channel_x: float = 147.0 + 25.0 * sin(z * 0.011)
	rolling -= 1.8 * exp( - pow(absf(x - channel_x) / 10.5, 2.0))

	var edge: float = smoothstep(320.0, 480.0, maxf(absf(x), absf(z)))
	var ridge: float = 0.61 * (1.0 - absf(sin(x * 0.031 + z * 0.023))) + 0.39 * absf(sin(x * 0.078 - z * 0.053))
	return rolling + edge * (5.0 + 26.0 * pow(ridge, 1.36))

func configure_castle_footprint(rect: Rect2, floor_y: float) -> void :
	castle_footprint = rect
	castle_floor_y = floor_y

func _prepare_castle_bypass() -> void :


	bypass_controls = [Vector3(path_x(-203.4), road_y(-203.4), -203.4), Vector3(13.0, 17.56, -203.4), Vector3(20.5, 17.35, -204.2), Vector3(25.5, 16.4, -212.5), Vector3(29.5, 14.35, -224.0), Vector3(32.0, 11.8, -241.0), Vector3(37.0, 8.8, -255.0), Vector3(41.5, 7.4, -260.0), Vector3(42.5, 6.95, -265.5), Vector3(39.5, 6.65, -270.5), Vector3(33.0, 6.5, -273.0), Vector3(25.0, 6.35, -272.0), Vector3(15.0, 6.25, -268.5), Vector3(8.0, 6.15, -265.5), Vector3(-8.0, 6.05, -266.0), Vector3(-22.0, 6.1, -268.5), Vector3(-35.0, 6.15, -268.0), Vector3(-52.0, 6.15, -273.0), Vector3(-66.0, 5.6, -286.0), Vector3(-82.0, _outer_height(-82.0, -298.0) + 0.08, -298.0)]
	bypass_route_points.clear()


	for i in range(bypass_controls.size() - 1):
		var a: Vector3 = bypass_controls[maxi(0, i - 1)]
		var b: Vector3 = bypass_controls[i]
		var c: Vector3 = bypass_controls[i + 1]
		var d: Vector3 = bypass_controls[mini(i + 2, bypass_controls.size() - 1)]
		var count: int = maxi(2, ceili(Vector2(c.x - b.x, c.z - b.z).length() / 1.2))
		for j in range(count):
			var u: float = float(j) / count
			var pos: Vector3 = 0.5 * ((2.0 * b) + ( - a + c) * u + (2.0 * a - 5.0 * b + 4.0 * c - d) * u * u + ( - a + 3.0 * b - 3.0 * c + d) * u * u * u)
			bypass_route_points.append(pos)
	bypass_route_points.append(bypass_controls[-1])
	_reindex_bypass()

func _reindex_bypass()->void:
	bypass_index.clear()
	for i in range(bypass_route_points.size()-1):
		var a:Vector3=bypass_route_points[i]
		var lo:=Vector2i(floori((a.x-12.)/BYPASS_INDEX_CELL),floori((a.z-12.)/BYPASS_INDEX_CELL))
		var hi:=Vector2i(floori((a.x+12.)/BYPASS_INDEX_CELL),floori((a.z+12.)/BYPASS_INDEX_CELL))
		for x in range(lo.x,hi.x+1):
			for z in range(lo.y,hi.y+1):
				var cell:=Vector2i(x,z)
				if not bypass_index.has(cell):bypass_index[cell]=PackedInt32Array()
				var entries:PackedInt32Array=bypass_index[cell]
				entries.append(i);bypass_index[cell]=entries
	bypass_index_count=bypass_route_points.size()

func _bypass_sample(x: float, z: float) -> Vector2:
	if z > -198.0 or z < -308.0 or x < -89.0 or x > 56.0: return Vector2(INF, NAN)
	var at: = Vector2(x, z)
	var closest: float = INF
	var target: float = NAN

	# Selection is a superset of the original anchor gate (same order).
	if bypass_index_count!=bypass_route_points.size():_reindex_bypass()
	var cell:=Vector2i(floori(x/BYPASS_INDEX_CELL),floori(z/BYPASS_INDEX_CELL))
	for i in bypass_index.get(cell,PackedInt32Array()):
		var a: Vector3 = bypass_route_points[i]; var b: Vector3 = bypass_route_points[i + 1]
		if absf(a.x - x) > 12.0 or absf(a.z - z) > 12.0: continue
		var origin: = Vector2(a.x, a.z); var delta: = Vector2(b.x - a.x, b.z - a.z)
		var u: float = clampf((at - origin).dot(delta) / maxf(0.001, delta.length_squared()), 0.0, 1.0)
		var dist: float = at.distance_to(origin + delta * u)
		if dist < closest: closest = dist;target = lerpf(a.y, b.y, u)
	return Vector2(closest, target)

func _bypass_grade(x: float, z: float, base: float) -> float:


	if z < -208.3 and z > -248.0 and x < 18.7: return base
	var hit: = _bypass_sample(x, z)
	if hit.x > BYPASS_HALF + 4.0 or not is_finite(hit.y): return base
	var fade: float = 1.0 - smoothstep(BYPASS_HALF + 0.25, BYPASS_HALF + 3.8, hit.x)


	if z > -248.0: fade *= smoothstep(9.0, 13.0, x)
	return lerpf(base, minf(base, hit.y - 0.18), fade)

func castle_bypass_route() -> Array[Vector3]:
	return bypass_route_points.duplicate()

func bridge_surface_at(x: float, z: float) -> float:
	if z <= HELIAC_NORTH and z >= HELIAC_SOUTH and absf(x - path_x(z)) < HELIAC_HALF * tangent_factor(z) + 0.12:
		return road_y(z) + 0.022
	if z <= -198.0 and z >= -308.0 and x >= -89.0 and x <= 56.0:
		var hit: = _bypass_sample(x, z)
		if hit.x < BYPASS_HALF + 0.11 and is_finite(hit.y): return hit.y + 0.022
	return NAN

func ravine_center(x: float) -> float:
	return -61.0 + 5.5 * sin(x * 0.03) + 2.8 * sin(x * 0.067)

func ravine_half_width(x: float) -> float:
	var taper: float = 1.0 - smoothstep(137.0, 178.0, absf(x))
	return (0.8 + (13.4 + 2.5 * sin(x * 0.049) + 2.0 * cos(x * 0.067)) * taper)

func ravine_ratio(x: float, z: float) -> float:
	if absf(x) > 182.0: return INF
	return absf(z - ravine_center(x)) / maxf(0.8, ravine_half_width(x))

func _ravine_grade(x: float, z: float, base: float) -> float:
	if absf(x) > 182.0 or z > -20.0 or z < -103.0: return base
	var r: float = ravine_ratio(x, z)
	var inner_depth: float = 3.7 + 1.0 * sin(x * 0.041)
	var bank_y: float = HELIAC_RIVER_LEVEL - inner_depth * (1.0 - smoothstep(0.18, 1.0, r)) + 4.2 * smoothstep(0.93, 1.3, r)
	var ends: float = 1.0 - smoothstep(151.0, 181.0, absf(x))
	var blend: float = (1.0 - smoothstep(1.45, 1.89, r)) * ends
	var result: float = lerpf(base, bank_y, blend)


	if absf(x - 45.0) < 12.0:
		var shore: float = ravine_center(x) + ravine_half_width(x)
		var dz: float = z - shore
		if dz > -8.0 and dz < 19.0:
			var beach: float = HELIAC_RIVER_LEVEL + dz * 0.44
			var shore_weight: float = (1.0 - smoothstep(5.0, 12.0, absf(x - 45.0))) * smoothstep(-8.0, -5.0, dz) * (1.0 - smoothstep(15.0, 19.0, dz))
			result = lerpf(result, beach, shore_weight)


	return result

func water_bed_at(x: float, z: float) -> float:
	if is_instance_valid(terrain_fill) and is_instance_valid(terrain_mesh) and absf(x) <= 400.0 and absf(z) <= 400.0:
		return terrain_fill.mesh_height(x, z) + 0.04
	return original_height(x, z)

func ravine_water_contains(x: float, z: float) -> bool:
	# Conservative analytical envelope: center -61 ±8.3, max half-width
	# 18.7, and ratio <=1.43 imply -96.041 <= z <= -25.959. The
	# extra margin prevents boundary rounding from changing wet terrain.
	if z < -97.0 or z > -25.0:return false
	return ravine_ratio(x, z) <= 1.43 and water_bed_at(x, z) < HELIAC_RIVER_LEVEL - 0.035

func water_surface_at(x: float, z: float) -> float:
	if is_instance_valid(demon_realm) and demon_realm.active: return NAN
	if ravine_water_contains(x, z): return HELIAC_RIVER_LEVEL
	if x > -139.0 and x < -7.0 and z > 84.0 and z < 195.0 and lake_outline_distance(x, z) < 1.035 and water_bed_at(x, z) < MOON_LAKE_LEVEL - 0.035: return MOON_LAKE_LEVEL
	return NAN

func water_depth_at(x: float, z: float) -> float:
	var surface: float = water_surface_at(x, z)
	return maxf(0.0, surface - water_bed_at(x, z)) if is_finite(surface) else 0.0

func can_swim_at(x: float, z: float) -> bool:
	return water_depth_at(x, z) > 0.35


func original_height(x: float, z: float) -> float:
	var local: float = _local_height(x, z)
	var d: float = absf(x - path_x(z))
	var side_blend: float = smoothstep(58.0, 116.0, d)
	var end_blend: float = maxf(smoothstep(94.0, 155.0, z), smoothstep(202.0, 264.0, - z))
	var y: float = lerpf(local, _outer_height(x, z), maxf(side_blend, end_blend))

	var point: = Vector2(x, z)
	if z < -202.0:
		var dx: float = maxf(maxf(castle_footprint.position.x - x, x - castle_footprint.end.x), 0.0)
		var dz: float = maxf(maxf(castle_footprint.position.y - z, z - castle_footprint.end.y), 0.0)
		var distance: float = Vector2(dx, dz).length()
		var influence: float = (1.0 - smoothstep(0.0, 8.0, distance)) * smoothstep(202.0, 207.0, - z)
		y = lerpf(y, castle_floor_y - 0.2, influence)
	if z < -208.5 and z > -267.0:
		var side_gap: float = maxf(x - castle_footprint.end.x, castle_footprint.position.x - x)
		var rear_gap: float = maxf(castle_footprint.position.y - z, 0.0)
		var cut: float = maxf(smoothstep(0.8, 5.0, side_gap), smoothstep(0.4, 5.0, rear_gap))
		var range_cut: float = (1.0 - smoothstep(27.0, 48.0, absf(x - 8.772725))) * (1.0 - smoothstep(259.0, 267.0, - z))
		y -= cut * range_cut * 28.0
	if false and z < -244.88 and z > -264.2 and absf(x - 8.772725) < 2.7:
		var progress: float = clampf(( - z - 244.88) / 19.32, 0.0, 1.0)
		var end_height: float = _outer_height(8.772725, -264.2)
		var ramp_floor: float = lerpf(22.55, end_height, progress)
		y = minf(y, ramp_floor - 0.28 * (1.0 - progress))
	if is_instance_valid(terrain_fill): y = terrain_fill.adjust_outer_height(x, z, y)

	for i in range(HAMLET_PADS.size()):
		var center: Vector2 = HAMLET_PADS[i]
		var distance: float = maxf(absf(x - center.x), absf(z - center.y))
		var core: float = CITY_PAD_CORE[i]
		if distance < core + 12.0:
			var weight: float = 1.0 - smoothstep(core, core + 12.0, distance)
			y = lerpf(y, _outer_height(center.x, center.y), weight)
	for center in [NEW_PALACE_PAD, NEW_FORTRESS_PAD]:
		var distance: float = maxf(absf(x - center.x), absf(z - center.y))
		var core: float = 38.0 if center == NEW_PALACE_PAD else 26.0
		var edge: float = 46.0 if center == NEW_PALACE_PAD else 37.0
		if distance < edge:
			y = lerpf(y, _outer_height(center.x, center.y), 1.0 - smoothstep(core, edge, distance))
	for center in LAIR_PADS:
		var distance: float = point.distance_to(center)
		if distance < 58.0: y = lerpf(y, _outer_height(center.x, center.y), 1.0 - smoothstep(49.0, 58.0, distance))
	var fight_center: = Vector2(-172, 95)
	var fight_distance: float = point.distance_to(fight_center)
	if fight_distance < 23.0: y = lerpf(y, _outer_height(fight_center.x, fight_center.y), 1.0 - smoothstep(17.0, 23.0, fight_distance))
	if z >= 8.0 and z <= 70.0 and absf(x - path_x(z)) < 32.0:
		var town: float = smoothstep(8.0, 13.0, z) * (1.0 - smoothstep(58.0, 70.0, z)) * (1.0 - smoothstep(23.0, 32.0, absf(x - path_x(z))))
		y = lerpf(y, road_y(z), town)
	for center in LORD_ARENA_PADS:
		var distance: float = point.distance_to(center)
		if distance < 22.0:
			y = lerpf(y, _outer_height(center.x, center.y), 1.0 - smoothstep(13.0, 22.0, distance))


	if x > -139.0 and x < -7.0 and z > 84.0 and z < 195.0:
		var road_distance: float = terrain_fill.lake_road_distance(x, z) if is_instance_valid(terrain_fill) and terrain_fill.has_method("lake_road_distance") else INF
		var lake_weight: float = smoothstep(4.0, 8.0, road_distance)
		for i in range(MOON_LAKE_BASINS.size()):
			var r: float = lake_basin_radius(x, z, MOON_LAKE_BASINS[i])
			if r > 1.32: continue
			var bowl: float = MOON_LAKE_LEVEL - MOON_LAKE_DEPTHS[i] * (1.0 - smoothstep(0.22, 1.0, r)) + 2.8 * smoothstep(1.0, 1.23, r)
			var blend: float = (1.0 - smoothstep(1.02, 1.32, r)) * lake_weight
			if r <= 1.02: y = minf(y, lerpf(y, bowl, blend))
			elif y > MOON_LAKE_LEVEL: y = lerpf(y, maxf(1.55, minf(y, bowl)), blend * 0.7)

		var rest_dist: = Vector2(x, z).distance_to(MOON_LAKE_REST)
		if rest_dist < 8.0: y = lerpf(y, 2.65, 1.0 - smoothstep(3.6, 8.0, rest_dist))


		if x > -45.0 and x < -17.0 and absf(z - 132.0) < 7.0:


			var beach: float = lerpf(-2.8, -1.8, clampf((x + 40.0) / 12.0, 0.0, 1.0))
			if x > -28.0: beach = lerpf(-1.8, 3.05, clampf((x + 28.0) / 11.0, 0.0, 1.0))
			var bank_blend: float = (1.0 - smoothstep(4.2, 7.0, absf(z - 132.0))) * smoothstep(-45.0, -40.0, x) * (1.0 - smoothstep(-19.0, -17.0, x))
			y = lerpf(y, beach, bank_blend)


	y = _ravine_grade(x, z, y)



	if z >= -39.0 and z <= -25.0 or z <= -85.0 and z >= -99.0:
		var landing_weight: float = 1.0 - smoothstep(HELIAC_HALF * tangent_factor(z) + 0.3, HELIAC_HALF * tangent_factor(z) + 4.0, d)
		var an: float = smoothstep(-39.0, -34.0, z) * (1.0 - smoothstep(-29.0, -25.0, z))
		var so: float = (1.0 - smoothstep(-92.0, -85.0, z)) * smoothstep(-99.0, -95.0, z)
		y = lerpf(y, road_y(z), landing_weight * maxf(an, so))
	y = _bypass_grade(x, z, y)
	if is_instance_valid(terrain_fill):y=terrain_fill.finalize_west_road_grade(x,z,y)
	return y

func lake_basin_radius(x: float, z: float, basin: Vector4) -> float:
	var q: = Vector2((x - basin.x) / basin.z, (z - basin.y) / basin.w)
	var a: = atan2(q.y, q.x)
	var shape: float = 1.0 + 0.035 * sin(a * 5.0 + basin.x * 0.04) + 0.024 * cos(a * 9.0 + basin.y * 0.03)
	return q.length() / shape

func lake_outline_distance(x: float, z: float) -> float:
	var r: = INF
	for basin in MOON_LAKE_BASINS: r = minf(r, lake_basin_radius(x, z, basin))
	return r

func lake_water_contains(x: float, z: float) -> bool:
	if x < -139.0 or x > -7.0 or z < 84.0 or z > 195.0: return false
	return lake_outline_distance(x, z) < 1.035 and height_at(x, z) < MOON_LAKE_LEVEL - 0.08

func lake_safe_zone(p: Vector3) -> bool:
	return Vector2(p.x, p.z).distance_to(MOON_LAKE_REST) < 8.3 and p.y > MOON_LAKE_LEVEL

func is_lord_arena_pad(x: float, z: float, margin: float = 22.0) -> bool:
	for center in LORD_ARENA_PADS:
		if Vector2(x, z).distance_to(center) < margin: return true
	return false

func is_hamlet_pad(x: float, z: float, margin: float = 24.0) -> bool:
	if ravine_ratio(x, z) < 1.25: return true
	if _bypass_sample(x, z).x < BYPASS_HALF + 3.0: return true


	if z < -258.0 and z > -320.0 and (Vector2(x, z).distance_to(Vector2(-34.0, -290.0)) < 25.0 or Vector2(x, z).distance_to(Vector2(52.0, -290.0)) < 25.0): return true
	for i in range(HAMLET_PADS.size()):
		var center: Vector2 = HAMLET_PADS[i]
		if absf(x - center.x) < CITY_PAD_CORE[i] + 8.0 and absf(z - center.y) < CITY_PAD_CORE[i] + 8.0: return true
	for center in [NEW_PALACE_PAD, NEW_FORTRESS_PAD]:
		var reach: float = 46.0 if center == NEW_PALACE_PAD else 34.0
		if absf(x - center.x) < reach and absf(z - center.y) < reach: return true
	for center in LAIR_PADS:
		if Vector2(x, z).distance_to(center) < 58.0: return true



	for cave in [[Vector2(-247, 122), - PI / 2.0], [Vector2(125, 174), 2.39], [Vector2(260, 185), PI], [Vector2(245, -300), 0.0]]:
		var yaw: float = cave[1]
		var at: Vector2 = cave[0]
		var origin: = Vector3(at.x, 0.0, at.y) + Vector3(0, 0, -17.0).rotated(Vector3.UP, yaw)
		var local: Vector3 = (Vector3(x, 0.0, z) - origin).rotated(Vector3.UP, - yaw)
		if absf(local.x) < 51.5 and local.z > -53.5 and local.z < 42.0: return true
	if Vector2(x, z).distance_to(Vector2(-172, 95)) < 24.0: return true
	if x > -143 and x < -6 and z > 80 and z < 200 and (lake_outline_distance(x, z) < 1.3 or Vector2(x, z).distance_to(MOON_LAKE_REST) < 13.0): return true
	if z > 8.0 and z < 70.0 and absf(x - path_x(z)) < 30.0: return true
	return false

func world_extent() -> float: return 4800.0 if is_instance_valid(expanse) else 400.0

func ensure_world_at(p: Vector3) -> void :
	if is_instance_valid(expanse): expanse.ensure_at(p)

func stream_world_at(p: Vector3) -> void :
	if is_instance_valid(expanse): expanse.tick(p)

func world_stream_stats() -> Dictionary:
	return expanse.stats() if is_instance_valid(expanse) else {}

func world_road_lengths() -> Dictionary:
	return expanse.road_lengths() if is_instance_valid(expanse) else {}

func wilderness_camps() -> Array:
	var out: Array = []
	if not is_instance_valid(expanse): return out
	for c in expanse.camps:
		var p: Vector2 = c.xz
		out.append({"name": c.name, "position": Vector3(p.x, height_at(p.x, p.y), p.y), "route": c.route, "tier": c.tier})
	return out

func height_at(x: float, z: float) -> float:
	if is_instance_valid(demon_realm) and demon_realm.active and demon_realm.contains(Vector3(x, 0, z)): return demon_realm.height_at(x, z)
	if is_instance_valid(expanse) and (absf(x) > 400.0 or absf(z) > 400.0): return expanse.height_at(x, z)
	var bridge_y: float = bridge_surface_at(x, z)
	if is_finite(bridge_y): return bridge_y
	if is_instance_valid(terrain_fill) and is_instance_valid(terrain_mesh) and absf(x) <= 400.0 and absf(z) <= 400.0:

		var lane_core: float = 2.75
		if narrow_ascent_factor(z) > 0.0: lane_core = minf(lane_core, ascent_shelf_half(z) - 0.18)
		if z >= -202.0 and z <= 94.0 and absf(x - path_x(z)) < lane_core: return original_height(x, z)
		return terrain_fill.mesh_height(x, z) + 0.04
	return original_height(x, z)

func exploration_limit(z: float) -> float:

	if z <= -112.0: return ascent_shelf_half(z) - 0.82 * tangent_factor(z)
	if z < -48.0 and z > -74.0: return 2.65
	if z >= -48.0:
		var near_gorge: float = 1.0 - smoothstep(40.0, 48.0, - z)
		return 2.65 + 38.35 * near_gorge
	if z <= -74.0 and z >= -112.0:
		var start: float = smoothstep(74.0, 79.0, - z)
		var finish: float = 1.0 - smoothstep(105.0, 112.0, - z)
		return 2.65 + 34.85 * start * finish + 1.24 * tangent_factor(z) * smoothstep(105.0, 112.0, - z)
	return 11.0

func register_obstacle(o: Vector3) -> void :
	obstacles.append(o)
	if not obstacle_grid.is_empty():
		var cell: = Vector2i(floori(o.x / 8.0), floori(o.y / 8.0))
		if not obstacle_grid.has(cell): obstacle_grid[cell] = []
		obstacle_grid[cell].append(o)

func reindex_obstacles() -> void :
	obstacle_grid.clear()
	for o in obstacles:
		var cell: = Vector2i(floori(o.x / 8.0), floori(o.y / 8.0))
		if not obstacle_grid.has(cell): obstacle_grid[cell] = []
		obstacle_grid[cell].append(o)

func legal_position(p: Vector3) -> bool:
	if is_instance_valid(demon_realm) and demon_realm.active:return demon_realm.legal_position(p)
	var edge:float=world_extent()-2.0
	if absf(p.x)>edge or absf(p.z)>edge:return false
	# A bridge sample can only affect the water rejection. Preserve the
	# original exact deck clearance at wet points, not unrelated dry land.
	var water_y:float=water_surface_at(p.x,p.z)
	if is_finite(water_y):
		var deck_y:float=bridge_surface_at(p.x,p.z)
		if not is_finite(deck_y) or p.y<deck_y-1.5:return false
	# Same gorge condition, defer the path projection until it matters.
	if p.z<=-112.0 and p.z>-152.0:
		var d:float=absf(p.x-path_x(p.z))
		if d>exploration_limit(p.z) and d<ascent_shelf_half(p.z)+13.0:return false
	# Iterate the exact earlier candidate cells in the same order, without
	# allocating and copying a temporary Array on each movement/AI query.
	# Keep the original Vector2.length comparison (including rounding).
	if obstacle_grid.is_empty():
		for o in obstacles:
			if Vector2(p.x-o.x,p.z-o.y).length()<o.z:return false
	else:
		var center:=Vector2i(floori(p.x/8.0),floori(p.z/8.0))
		for dx in range(-1,2):
			for dz in range(-1,2):
				var cell:=center+Vector2i(dx,dz)
				if not obstacle_grid.has(cell):continue
				for o in obstacle_grid[cell]:
					if Vector2(p.x-o.x,p.z-o.y).length()<o.z:return false
	return true

func exploration_spawn_points(region: String) -> Array[Vector3]:

	var result: Array[Vector3] = []
	var name: String = region.to_lower()
	if name == "lords":
		for p in [Vector2(-210, -128), Vector2(218, -118), Vector2(95, -285)]:
			var at: = Vector3(p.x, height_at(p.x, p.y), p.y)
			if legal_position(at): result.append(at)
		return result
	var cave: bool = name.contains("cave") or name.contains("cavern")
	var deep: bool = name.contains("deep")
	var zs: Array[float] = []
	var offsets: Array[float] = []
	if cave:
		zs = [-119.2, -123.8, -128.5, -134.0, -139.3, -144.5, -148.4]
		offsets = [-4.2, 4.2, -5.1, 5.1, -3.3, 3.3]
	elif deep:
		zs = [-93.0, -97.4, -101.2, -104.2]
		offsets = [-17.5, 17.5, -23.2, 23.2, -30.0, 30.0, -11.8, 11.8]
	else:
		zs = [-80.2, -84.5, -88.5, -92.0]
		offsets = [-14.5, 14.5, -20.2, 20.2, -28.0, 28.0, -9.5, 9.5]
	for z in zs:
		for off in offsets:
			var x: float = path_x(z) + off
			var p: = Vector3(x, height_at(x, z), z)
			if not legal_position(p): continue
			if absf(height_at(x + 0.44, z) - height_at(x - 0.44, z)) > 0.73: continue
			if absf(height_at(x, z + 0.44) - height_at(x, z - 0.44)) > 0.73: continue
			var too_close: bool = false
			for old in result:
				if old.distance_to(p) < 2.5: too_close = true;break
			if not too_close: result.append(p)
	return result


func model(path: String, p: Vector3, size: Vector3 = Vector3.ONE, yaw: float = 0.0, is_scenery: bool = true) -> Node3D:
	if not library.has(path):
		if not ResourceLoader.exists(path):
			return null
		var packed: = load(path)
		if not packed is PackedScene:
			return null
		library[path] = packed
	var n: Node3D = library[path].instantiate()
	add_child(n)
	n.position = p
	n.scale = size
	n.rotation.y = yaw
	_tone_surface_asset(n,path,p)
	if is_scenery: n.set_meta("static_asset_path", path)
	if is_scenery:
		scenery.append(n)
	return n

# Only the authored environmental surfaces listed here are graded. Shared
# instance variants retain static batching and never touch actors, colliders,
# layout, or spectacular cosmic scenery in its special biomes.
func _tone_surface_asset(n:Node3D,path:String,p:Vector3)->void:
	var file:=path.get_file()
	if file not in ["house.glb","potion_shop.glb","tower.glb","gatehouse.glb","mushroom.glb","foliage.glb"]:return
	var ordinary:bool=p.z> -43.0
	for obj in n.find_children("*","MeshInstance3D",true,false):
		var mi:=obj as MeshInstance3D
		if not mi.mesh:continue
		for i in range(mi.mesh.get_surface_count()):
			var original:Material=mi.get_active_material(i)
			if not original is StandardMaterial3D:continue
			var key:String=file+":"+str(original.get_instance_id())+":"+str(ordinary)
			if not grounded_materials.has(key):
				var label:String=original.resource_name.to_lower()
				var m:=original.duplicate() as StandardMaterial3D
				if label.contains("warmglass"):
					m.albedo_texture=load("res://assets/world/gothic_leaded_glass_v22.png");m.albedo_color=Color(1.0,.82,.53);m.emission_texture=m.albedo_texture;m.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY;m.emission=Color(1.0,.69,.35);m.emission_energy_multiplier=.76
				elif label.contains("mushroomcap"):
					m.albedo_texture=load("res://assets/world/mushroom_cap_organic_v22.png");m.albedo_color=Color(.59,.42,.30) if ordinary else Color(.83,.76,.93);m.emission_enabled=not ordinary;m.emission_energy_multiplier=0.0 if ordinary else .42
					m.normal_texture=load("res://assets/world/mushroom_cap_normal_v22.png");m.normal_scale=.35
					m.normal_enabled=quality=="high";surface_amendments["fungal_cap_"+key]=m
				elif label.contains("mushroomstem"):
					m.albedo_color=Color(.65,.59,.49) if ordinary else Color(.75,.71,.64)
				elif label.contains("masonry") or label.contains("limestone"):
					m.albedo_color=Color(.78,.75,.68)
				elif label.contains("oak"):
					m.albedo_color=Color(.72,.61,.49)
				elif label.contains("plaster"):
					m.albedo_color=Color(.73,.69,.62)
				elif label.contains("slate") or label.contains("terracotta"):
					m.albedo_color=Color(.72,.73,.71) if label.contains("slate") else Color(.68,.53,.43)
				elif label.contains("moss"):
					m.albedo_color=Color(.61,.68,.47)
				else:continue
				grounded_materials[key]=m
				if guided_ashlar_enabled:_apply_guided_ashlar(key,m)
			mi.set_surface_override_material(i,grounded_materials[key])

# Guided bridge guards' stonework only: use original weathered ashlar
# art on the existing exact tower/gatehouse meshes, not rock, sky or castle.
# Shared resources are retained by the native static scenery batches.
func _apply_guided_ashlar(key:String,m:StandardMaterial3D)->void:
	if not (key.begins_with("tower.glb:") or key.begins_with("gatehouse.glb:")):return
	var label:String=m.resource_name.to_lower()
	if not (label.contains("masonry") or label.contains("limestone")):return
	if guided_ashlar_originals.has(key):return
	guided_ashlar_originals[key]={"mat":m,"tex":m.albedo_texture,"tint":m.albedo_color,"normal":m.normal_enabled,"normtex":m.normal_texture,"scale":m.normal_scale}
	m.albedo_texture=load("res://assets/world/weathered_ashlar_v113.jpg")
	m.albedo_color=Color(.70,.72,.75)
	m.normal_texture=load("res://assets/world/weathered_ashlar_normal_v113.png");m.normal_scale=.36
	m.normal_enabled=quality=="high" or (quality=="medium" and not mobile_scene)
	surface_amendments["guided_ashlar_"+key]=m

func set_guided_ashlar(enabled:bool)->void:
	guided_ashlar_enabled=enabled
	if enabled:
		for key in grounded_materials:_apply_guided_ashlar(str(key),grounded_materials[key])
	else:
		for key in guided_ashlar_originals:
			var entry:Dictionary=guided_ashlar_originals[key]
			var m:StandardMaterial3D=entry.mat
			if is_instance_valid(m):
				m.albedo_texture=entry.tex;m.albedo_color=entry.tint;m.normal_texture=entry.normtex;m.normal_scale=entry.scale;m.normal_enabled=entry.normal
			surface_amendments.erase("guided_ashlar_"+key)
		guided_ashlar_originals.clear()

# Guided presentation only, original first open arch and all its colliders
# remain. Build lazily so legacy never allocates the decorative iron mesh.
func set_story_gate_detail(enabled:bool)->void:
	if enabled and not is_instance_valid(story_gate_detail) and not gate_nodes.is_empty():
		story_gate_detail=preload("res://world/story_gate_detail_v116.gd").build(gate_nodes[0])
	if is_instance_valid(story_gate_detail):story_gate_detail.visible=enabled

func land_model(name: String, x: float, z: float, s: float = 1.0, yaw: float = 0.0, offset: float = 0.0) -> Node3D:
	return model("res://assets/world/" + name + ".glb", Vector3(x, height_at(x, z) + offset, z), Vector3.ONE * s, yaw)

func light_at(p: Vector3, color: Color, energy: float, distance: float) -> OmniLight3D:
	var l: = OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = distance
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	add_child(l)
	l.position = p
	lights.append(l)
	l.set_meta("base_energy", energy)
	return l

func _material(tex: String, color: Color, rough: float = 0.85) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.albedo_color = color
	if ResourceLoader.exists(tex):
		m.albedo_texture = load(tex)
	m.roughness = rough
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func make_terrain() -> void :
	terrain_fill = OriginalTerrain.new()
	add_child(terrain_fill)
	terrain_fill.build_ground(self)
	terrain_mesh = terrain_fill.terrain_mesh

func make_environment() -> void :
	var env: = WorldEnvironment.new()
	atmosphere = Environment.new()
	atmosphere.background_mode = Environment.BG_SKY
	var sky: = Sky.new()
	var pano: = PanoramaSkyMaterial.new()
	pano.panorama = load("res://assets/sky/cosmos.jpg")
	pano.energy_multiplier = 1.16
	sky.sky_material = pano
	atmosphere.sky = sky
	atmosphere.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color = Color(0.31, 0.24, 0.61)
	atmosphere.ambient_light_energy = 0.63
	atmosphere.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	atmosphere.tonemap_exposure = 1.08
	atmosphere.fog_enabled = true
	atmosphere.fog_light_color = Color(0.085, 0.06, 0.27)
	atmosphere.fog_density = 0.009
	atmosphere.fog_sky_affect = 0.0
	env.environment = atmosphere
	add_child(env)
	var blue: = DirectionalLight3D.new()
	blue.rotation_degrees = Vector3(-51, -35, 0)
	blue.light_color = Color(0.59, 0.73, 1.0)
	blue.light_energy = 1.55
	blue.shadow_enabled = true
	blue.directional_shadow_max_distance = 34.0
	add_child(blue)
	moon_light = blue
	var edge: = DirectionalLight3D.new()
	edge.rotation_degrees = Vector3(-35, 144, 0)
	edge.light_color = Color(0.43, 0.25, 0.92)
	edge.light_energy = 0.68
	add_child(edge)
	storm_light = DirectionalLight3D.new()
	storm_light.rotation_degrees = Vector3(-60, 25, 0)
	storm_light.light_color = Color(0.65, 0.72, 1.0)
	storm_light.light_energy = 0.0
	add_child(storm_light)
	day_night = DayNightCycle.new()
	add_child(day_night)
	day_night.build(atmosphere, blue, edge)

func water_material(pond: bool) -> ShaderMaterial:
	# Shallow roadside puddles use a transparent, soft-edged material.
	# The original river/valley water shader remains unchanged.
	if pond:
		var wet_road := ShaderMaterial.new()
		wet_road.shader = preload("res://world/road_puddle_v76.gdshader")
		wet_road.set_shader_parameter("puddle", true)
		return wet_road
	if ripple_shader == null:
		ripple_shader = Shader.new()
		ripple_shader.code = "shader_type spatial;\nrender_mode cull_disabled;\nuniform bool puddle = false;\nuniform float astral=0.0;\nvoid fragment(){\n    vec2 uv=UV;\n    vec2 xy=(uv-vec2(0.5))*2.0;\n    float border=dot(xy,xy)+0.065*sin(xy.x*13.0)*sin(xy.y*15.0);\n    if(puddle && border>1.0){discard;}\n    float t=TIME;\n    float a=sin(uv.x*57.0+uv.y*25.0+t*1.65);\n    float b=sin(uv.y*75.0-uv.x*14.0-t*1.04+sin(uv.x*19.0)*1.4);\n    float c=sin(uv.x*103.0+uv.y*91.0+t*2.45);\n    float r=clamp(a*b*0.7+c*0.18,0.0,1.0);\n    vec3 n=normalize(NORMAL+vec3(a*0.062,b*0.04,c*0.044));\n    float fresnel=pow(1.0-clamp(abs(dot(n,normalize(VIEW))),0.0,1.0),3.0);\n    vec3 base=mix(vec3(0.008,0.013,0.055),vec3(0.095,0.035,0.30),fresnel);\n    vec3 sheen=mix(vec3(0.07,0.22,1.0),vec3(0.63,0.21,1.0),smoothstep(-0.25,0.9,a));\n    float flow=sin(uv.y*35.0+sin(uv.x*18.0+t*.34)*3.3-t*2.8);\n    float glint=pow(r,2.0)*(0.52+0.48*fresnel)+.36*pow(max(0.0,flow),12.);\n    vec3 wet=mix(vec3(.032,.041,.050),vec3(.09,.115,.14),fresnel)+vec3(.08,.10,.12)*glint*.12;\n    ALBEDO=mix(wet,base+sheen*glint*.62,astral);\n    EMISSION=(base*.45+sheen*glint*.92)*astral+vec3(.006,.008,.011)*fresnel*(1.-astral);\n    ROUGHNESS=mix(.43,.24+.17*abs(b),astral);\n    SPECULAR=mix(.39,.72,astral);\n    NORMAL=normalize(mix(NORMAL,n,.34+.66*astral));\n}\n"

























	var mat: = ShaderMaterial.new()
	mat.shader = ripple_shader
	mat.set_shader_parameter("puddle", pond)
	return mat

func make_river(_z: float) -> void :
	bridge_water_v14 = preload("res://world/bridge_water_v14.gd").new()
	add_child(bridge_water_v14)
	bridge_water_v14.build_water(self)

func make_puddle(z: float, side: float, stretch: float) -> void :
	var p: = MeshInstance3D.new()
	var plane: = PlaneMesh.new()
	plane.size = Vector2(stretch, stretch * 0.54)
	p.mesh = plane
	p.material_override = water_material(true)
	p.material_override.set_shader_parameter("astral",1.0 if z< -45.0 else 0.0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.position = Vector3(path_x(z) + side * 1.55, road_y(z) + 0.075, z)
	p.rotation.y = 0.38 * side
	puddles.append(p)

func make_noise_normal() -> ImageTexture:

	var img: = Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in range(64):
		for x in range(64):
			var u: float = float(x) * TAU / 64.0
			var v: float = float(y) * TAU / 64.0
			var dx: float = cos(u * 7.0 + sin(v * 5.0)) * 0.13 + cos(u * 13.0 - v * 9.0) * 0.055
			var dy: float = cos(v * 8.0 + sin(u * 3.0)) * 0.13 + sin(v * 11.0 + u * 6.0) * 0.05
			var n: = Vector3(dx, dy, 1.0).normalized()
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func stone_finish(n: Node3D, wet: bool = false) -> void :
	if not n: return
	for obj in n.find_children("*", "MeshInstance3D", true, false):
		if not obj is MeshInstance3D: continue
		var mesh_instance: = obj as MeshInstance3D
		if not mesh_instance.mesh: continue
		for idx in range(mesh_instance.mesh.get_surface_count()):
			var original: = mesh_instance.get_active_material(idx)
			if not original is StandardMaterial3D: continue
			var name_lower: String = original.resource_name.to_lower()
			if name_lower.contains("glass") and str(n.get_meta("static_asset_path","")).ends_with("cathedral.glb"):
				var glass_key:String="cathedral_glass40_"+name_lower
				if not surface_amendments.has(glass_key):
					var pane:=original.duplicate() as StandardMaterial3D
					preload("res://world/cathedral_glass_v40.gd").style(pane,name_lower)
					surface_amendments[glass_key]=pane
				mesh_instance.set_surface_override_material(idx,surface_amendments[glass_key])
				continue
			if not (name_lower.contains("stone") or name_lower.contains("masonry") or name_lower.contains("limestone") or name_lower.contains("cobble") or name_lower.contains("cliffrock") or name_lower.contains("moss")): continue
			var key: String = str(original.get_instance_id()) + str(wet)
			# Scope actual weathered CC0 ashlar to the original ascent gate and
			# home keep. Village masonry, trim, windows and all geometry stay exact.
			var asset_file:=str(n.get_meta("static_asset_path","")).get_file()
			var keep_masonry:bool=name_lower=="ashmasonry" and n.position.z< -112.0 and asset_file in ["gatehouse.glb","cathedral.glb"]
			if keep_masonry:key+=":weathered_keep73"
			if not surface_amendments.has(key):
				var upgraded: = original.duplicate() as StandardMaterial3D
				upgraded.roughness = 0.62 if wet else 0.84
				upgraded.metallic = 0.0
				upgraded.metallic_specular = 0.46 if wet else 0.22
				upgraded.normal_enabled = true
				upgraded.normal_texture = normal_map
				upgraded.normal_scale = 0.22 if wet else 0.12
				upgraded.albedo_color = Color(0.75, 0.8, 0.81) if wet else Color(0.72, 0.70, 0.65)
				if keep_masonry:
					if asset_file=="gatehouse.glb":
						# Original dark UV mortar/solid panels with baked real grain.
						upgraded.albedo_texture=load("res://assets/world/ascent_weathered_masonry_v73.png")
						upgraded.roughness=.88
					else:
						upgraded.albedo_texture=load("res://assets/pbr/castle_brick_01_diff.jpg")
						upgraded.normal_texture=load("res://assets/pbr/castle_brick_01_nor_gl.jpg")
						upgraded.normal_scale=.44
						upgraded.albedo_color=Color(.54,.66,.78)
						upgraded.uv1_scale=Vector3(.58,.58,1.)
						upgraded.roughness=.91
						upgraded.metallic_specular=.27
				surface_amendments[key] = upgraded
			mesh_instance.set_surface_override_material(idx, surface_amendments[key])

func camera_house_proxy(h: Node3D) -> void :
	if not h: return

	var body: = StaticBody3D.new()
	body.name = "CameraHouseWall"
	body.collision_layer = 3
	body.collision_mask = 0
	var shape: = CollisionShape3D.new()
	var bounds: = BoxShape3D.new()
	bounds.size = Vector3(4.5, 4.75, 3.58)
	shape.shape = bounds
	body.add_child(shape)
	h.add_child(body)
	shape.position = Vector3(0, 2.375, 0)
	solid_proxy(h, Vector3(4.65, 1.7, 3.75), Vector3(0, 4.65, 0))

func street_material(kind: String) -> StandardMaterial3D:
	if detail_materials.has(kind): return detail_materials[kind]
	var material: = StandardMaterial3D.new()
	match kind:
		"iron":
			material.albedo_color = Color(0.14, 0.16, 0.19)
			material.metallic = 0.52
			material.roughness = 0.72
		"wood":
			material.albedo_color = Color(0.28, 0.18, 0.1)
			if ResourceLoader.exists("res://assets/sky/rock.jpg"): material.albedo_texture = load("res://assets/sky/rock.jpg")
			material.roughness = 0.94
		"amber":
			material.albedo_color = Color(1.0, 0.58, 0.2)
			material.emission_enabled = true
			material.emission = Color(1.0, 0.35, 0.07)
			material.emission_energy_multiplier = 1.4
		"emerald":
			material.albedo_color = Color(0.08, 0.68, 0.41)
			material.emission_enabled = true
			material.emission = Color(0.02, 0.65, 0.25)
			material.emission_energy_multiplier = 0.8
		"cloth":
			material.albedo_color = Color(0.31, 0.06, 0.36)
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
			material.roughness = 0.99
		"gold":
			material.albedo_color = Color(0.5, 0.34, 0.09)
			material.metallic = 0.22
			material.roughness = 0.65
		_:
			material.albedo_color = Color(0.2, 0.2, 0.23)
	detail_materials[kind] = material
	return material

func prop_box(parent: Node3D, p: Vector3, size: Vector3, mat: String, angle: float = 0.0) -> MeshInstance3D:
	var inst: = MeshInstance3D.new()
	var geo: = BoxMesh.new()
	geo.size = size
	inst.mesh = geo
	inst.material_override = street_material(mat)
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	inst.position = p
	inst.rotation.z = angle
	return inst

func prop_cylinder(parent: Node3D, p: Vector3, top: float, bottom: float, h: float, mat: String) -> MeshInstance3D:
	var inst: = MeshInstance3D.new()
	var geo: = CylinderMesh.new()
	geo.top_radius = top
	geo.bottom_radius = bottom
	geo.height = h
	geo.radial_segments = 8
	inst.mesh = geo
	inst.material_override = street_material(mat)
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	inst.position = p
	return inst

func make_lantern(x: float, z: float, emerald: bool = false) -> void :
	var prop: = Node3D.new();prop.name = "CrystalStreetLamp"
	add_child(prop)
	prop.position = Vector3(x, height_at(x, z), z)
	var side: = signf(x - path_x(z))
	prop_cylinder(prop, Vector3(0, 0.15, 0), 0.21, 0.31, 0.3, "iron")
	prop_box(prop, Vector3(0, 1.67, 0), Vector3(0.14, 3.3, 0.14), "iron")
	prop_box(prop, Vector3( - side * 0.38, 3.25, 0), Vector3(0.83, 0.12, 0.15), "iron")
	var mid: = Vector3( - side * 0.67, 2.7, 0)
	prop_box(prop, mid + Vector3.UP * 0.49, Vector3(0.62, 0.1, 0.62), "iron")
	prop_box(prop, mid - Vector3.UP * 0.49, Vector3(0.64, 0.13, 0.64), "iron")
	prop_cylinder(prop, mid + Vector3.UP * 0.71, 0.02, 0.39, 0.41, "iron")
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			prop_box(prop, mid + Vector3(sx * 0.257, 0, sz * 0.257), Vector3(0.05, 0.94, 0.05), "iron")
	GemLamp.decorate(prop, mid, 1.0, absi(int(z)))
	var lamp: = light_at(prop.position + mid, Color(1.0, 0.63, 0.28), 2.5, 6.7)
	lamp.set_meta("gem_phase", z * 0.23)
	street_props.append(prop)
	scenery.append(prop)

func make_market_props(x: float, z: float, with_banner: bool) -> void :
	var prop: = Node3D.new()
	add_child(prop)
	prop.position = Vector3(x, height_at(x, z), z)
	var side: = signf(x - path_x(z))

	prop_cylinder(prop, Vector3(0, 0.27, 0), 0.36, 0.28, 0.54, "wood")
	prop_cylinder(prop, Vector3(0, 0.66, 0), 0.3, 0.36, 0.28, "wood")
	for yy in [0.12, 0.43, 0.76]: prop_cylinder(prop, Vector3(0, yy, 0), 0.365 if yy == 0.43 else 0.318, 0.365 if yy == 0.43 else 0.318, 0.05, "iron")
	prop_box(prop, Vector3(side * 0.6, 0.31, 0.66), Vector3(0.55, 0.62, 0.55), "wood")
	prop_box(prop, Vector3(side * 0.6, 0.31, 0.36), Vector3(0.07, 0.76, 0.04), "iron", 0.67)
	if with_banner:
		prop_box(prop, Vector3(0, 1.55, -0.45), Vector3(0.075, 3.1, 0.075), "iron")
		prop_box(prop, Vector3( - side * 0.22, 2.85, -0.45), Vector3(0.56, 0.055, 0.06), "gold")
		var banner: = MeshInstance3D.new()
		var st: = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var a: = Vector3(-0.49, 2.8, -0.45)
		var b: = Vector3(0.05, 2.8, -0.45)
		var c: = Vector3(0.05, 1.75, -0.48)
		var d: = Vector3(-0.49, 1.75, -0.42)
		var e: = Vector3(-0.22, 1.52, -0.45)
		for v in [a, b, c, a, c, d, d, c, e]: st.add_vertex(v)
		st.generate_normals()
		banner.mesh = st.commit()
		banner.material_override = street_material("cloth")
		prop.add_child(banner)
		if side < 0: banner.rotation.y = PI
	street_props.append(prop)
	scenery.append(prop)

func make_sign(z: float, title: String, side: float = 1.0) -> void :
	var prop: = Node3D.new()
	add_child(prop)
	var xx: float = path_x(z) + side * (3.55 + 4.08 * plaza_factor(z))
	prop.position = Vector3(xx, height_at(xx, z), z)
	prop_box(prop, Vector3(0, 0.85, 0), Vector3(0.13, 1.7, 0.14), "wood")
	prop_box(prop, Vector3(0, 1.48, 0), Vector3(1.32, 0.46, 0.1), "wood")
	var label: = Label3D.new()
	label.text = title
	label.font_size = 34
	label.outline_size = 6
	label.modulate = Color(0.95, 0.78, 0.42)
	label.outline_modulate = Color(0.04, 0.02, 0.08)
	label.pixel_size = 0.0035
	prop.add_child(label)
	label.position = Vector3(0, 1.49, 0.067)
	scenery.append(prop)

func _direction_post(where: Vector2, direction: Vector2, forward: String, back: String, pin: bool = false) -> void :
	var root: = Node3D.new();root.name = "RoadDirectionSign_" + forward.replace(" ", "_")
	add_child(root);root.position = Vector3(where.x, height_at(where.x, where.y), where.y)
	root.rotation.y = atan2( - direction.x, - direction.y)
	prop_box(root, Vector3(0, 1.02, 0), Vector3(0.18, 2.04, 0.17), "wood")
	prop_box(root, Vector3(0, 1.92, 0), Vector3(2.8, 0.57, 0.16), "wood")
	prop_box(root, Vector3(0, 2.24, 0), Vector3(2.92, 0.1, 0.22), "iron")
	for side in [-1.0, 1.0]:
		var l: = Label3D.new();l.text = ("↑ " + forward if side > 0.0 else "↑ " + back)
		l.font_size = 42;l.pixel_size = 0.0058;l.outline_size = 5;l.modulate = Color(0.88, 0.76, 0.47);l.outline_modulate = Color(0.018, 0.022, 0.032)
		root.add_child(l);l.position = Vector3(0, 1.92, 0.088 * float(side));l.rotation.y = 0.0 if side > 0.0 else PI
	var body: = StaticBody3D.new();body.collision_layer = 3;body.collision_mask = 0;root.add_child(body)
	var cs: = CollisionShape3D.new(); var box: = BoxShape3D.new();box.size = Vector3(0.22, 2.05, 0.22);cs.shape = box;body.add_child(cs);cs.position.y = 1.02
	direction_signs.append(root)
	if pin: map_pins.append({"name": forward + " · Road Sign", "x": where.x, "z": where.y, "poi": "sign"})

func build_direction_signs() -> void :



	if not is_instance_valid(expanse): return
	var names: Array[String] = ["EMBERMERE", "MOONWILLOW", "GLOAMREACH", "IRONHOLLOW"]
	for k in range(4):
		var line: PackedVector2Array = expanse.paths[k]
		for fraction in [0.035, 0.39, 0.76]:
			var i: int = clampi(roundi(line.size() * float(fraction)), 1, line.size() - 2)
			var at: Vector2 = line[i]
			var d: Vector2 = (line[i + 1] - line[i - 1]).normalized()
			var n: = Vector2( - d.y, d.x)
			var where: = at + n * 8.5
			if expanse._road_info(where.x, where.y).x < 6.5: where = at - n * 8.5
			if expanse._road_info(where.x, where.y).x < 6.5: continue
			_direction_post(where, d, names[k], "THORNWICK", float(fraction) < 0.05)


	_direction_post(Vector2(path_x(34.0) + 5.9, 34.0), Vector2(0, 1), "EMBERMERE", "THORNWICK", true)
	var x: float = path_x(-39.0) + 5.6
	_direction_post(Vector2(x, -38.5), Vector2(0, -1), "BRIDGE / HOME", "THORNWICK", true)

func add_villager(z: float, side: float, variant: int) -> void :
	var x: float = path_x(z) + side * (3.58 + 4.08 * plaza_factor(z))
	var scale_factor: float = 0.84 + 0.055 * variant
	var citizen_path: = "res://assets/actors/villager.glb" if ResourceLoader.exists("res://assets/actors/villager.glb") else "res://assets/actors/wizard.glb"
	var n: = model(citizen_path, Vector3(x, height_at(x, z), z), Vector3.ONE * scale_factor, side * PI / 2)
	if not n: return
	n.name = "FriendlyVillager_%d" % variant

	for child in n.find_children("*", "MeshInstance3D", true, false):
		if child.name.contains("Potion bottle") or child.name.contains("Staff") or child.name.contains("spellstone") or child.name.contains("Gnarled"): child.hide()
		if child is MeshInstance3D and child.mesh:
			for idx in range(child.mesh.get_surface_count()):
				var orig: Material = child.get_active_material(idx)
				if orig is StandardMaterial3D:
					var nm: String = orig.resource_name.to_lower()
					if nm.contains("wool") or nm.contains("velvet"):
						var copy: = orig.duplicate() as StandardMaterial3D
						var palette: = [Color(0.78, 0.95, 0.82), Color(0.9, 0.65, 0.75), Color(0.75, 0.76, 1.0), Color(0.95, 0.86, 0.65)]
						copy.albedo_color = palette[variant % 4]
						child.set_surface_override_material(idx, copy)
	var driver = load("res://combat/rig_driver.gd").new().bind(n, "pedestrian")
	driver.set_gait_reference(citizen_path,scale_factor)
	n.visible=false
	villagers.append({"node": n, "x": x, "z": z, "side": side, "variant": variant, "scale": scale_factor, "rig": driver, "prepared": false})

func build_cave() -> void :


	cavern_fill = CavernGeometry.new()
	add_child(cavern_fill)
	cavern_fill.build(self)
	for z in [-119.0, -126.2, -134.5, -141.1, -148.0]:
		var x: float = path_x(z) + ascent_shelf_half(z) * 0.66
		light_at(Vector3(x, road_y(z) + 2.65, z), Color(0.14, 0.7, 0.5), 1.45, 9.1)
		land_model("mushroom", path_x(z) - ascent_shelf_half(z) + 0.7, z, 1.14, 0, 0.0)

func make_motes() -> void :
	motes = MultiMeshInstance3D.new()
	motes.name = "DriftingAstralMotes"
	var mult: = MultiMesh.new()
	mult.transform_format = MultiMesh.TRANSFORM_3D
	mult.use_colors = true
	var geo: = SphereMesh.new()
	geo.radius = 0.034
	geo.height = 0.068
	geo.radial_segments = 5
	geo.rings = 2
	var mat: = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 1.0, 1.0)
	geo.material = mat
	mult.mesh = geo
	mult.instance_count = 64
	motes.multimesh = mult
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(motes)
	for i in range(64):
		mote_offsets.append(Vector3(rng.randf_range(-8, 8), rng.randf_range(0.4, 6.0), rng.randf_range(-15, 15)))
		mote_phase.append(rng.randf_range(0, TAU))
		mult.set_instance_color(i, Color(0.28, 0.86, 0.63) if i % 4 == 0 else (Color(0.92, 0.6, 0.28) if i % 5 == 0 else Color(0.48, 0.56, 0.98)))
	motes.custom_aabb = AABB(Vector3(-14, -10, -17), Vector3(28, 28, 34))

func set_quality(level: String, simulate_mobile:bool=false) -> void :
	quality = level.to_lower()
	if not ["low", "medium", "high"].has(quality): quality = "medium"
	cull_clock = 1.0


	mobile_scene = simulate_mobile or OS.has_feature("mobile") or OS.has_feature("android")
	perf_slow = 0;perf_fast = 0;perf_clock = 0.0;perf_shadow_reduced = false;perf_tier=1;perf_30_hold=false
	if mobile_scene:
		Engine.max_fps = 30 if quality == "low" else 60
		_apply_mobile_render_target()
		var camera: = get_viewport().get_camera_3d()
		if camera: camera.far = 460.0 if quality == "low" else (620.0 if quality == "medium" else 720.0)
	if moon_light:
		moon_light.shadow_enabled = quality != "low"
		moon_light.directional_shadow_max_distance = 18.0 if quality == "low" else ((22.0 if mobile_scene else 34.0) if quality == "medium" else 48.0)
		if mobile_scene:
			moon_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if quality == "high" else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if motes and motes.multimesh:
		motes.multimesh.visible_instance_count = 18 if quality == "low" else (36 if quality == "medium" else 64)
	for material in surface_amendments.values():
		if is_instance_valid(material):
			material.normal_enabled = quality == "high" or (quality == "medium" and not mobile_scene)
			if material.has_meta("v22_detail_roughness"):
				material.normal_enabled=quality=="high"
				material.roughness_texture=material.get_meta("v22_detail_roughness") if quality=="high" else null
	if is_instance_valid(terrain_fill): terrain_fill.set_quality(quality)
	if is_instance_valid(expanse): expanse.set_quality(quality)
	_refresh_simple_building_batch()

# GL Compatibility on a high-DPI Android display otherwise renders native
# physical pixels. Low/medium render at the authored 960x540 base (expanded
# horizontally for ultrawide), while high retains full native canvas mode.
# Window's built-in stretch transforms all screen/touch event positions.
func _apply_mobile_render_target()->void:
	var window:=get_window()
	if is_instance_valid(window):
		window.content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS if quality=="high" else Window.CONTENT_SCALE_MODE_VIEWPORT
	get_viewport().scaling_3d_mode=Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale=0.65 if quality=="low" else (PERF_SCALES[perf_tier] if quality=="medium" else 1.0)

func get_map_pins() -> Array:
	var pins: Array = map_pins.duplicate(true)
	return pins

func map_paths() -> Array:
	var result: Array = []
	if is_instance_valid(terrain_fill): result = terrain_fill.map_paths()
	if is_instance_valid(expanse): result.append_array(expanse.map_paths())
	result.append_array(district_paths)
	return result

func build() -> void :
	rng.seed = 708

	for pin in map_pins:
		var poi: String = str(pin.get("poi", ""))
		if ["tavern", "riel", "shop", "forge", "shrine"].has(poi):
			var side: float = 1.0 if poi == "shop" or poi == "shrine" else -1.0
			var z: float = pin.z
			pin.x = path_x(z) + side * (2.2 + 5.4 * plaza_factor(z))
		elif poi == "mountain": pin.x = path_x(float(pin.z)) - 24.0
		else: pin.x = path_x(float(pin.z))
	normal_map = make_noise_normal()
	make_environment()
	_prepare_castle_bypass()
	make_terrain()
	make_river(-61)





	for i in range(6):
		var z: float = 1.0 - i * 7.0
		for side in [-1.0, 1.0]:
			var x: float = path_x(z) + side * (6.0 + 5.65 * plaza_factor(z) + rng.randf_range(-0.3, 0.7))
			if i == 2 and side == 1.0:
				var shop: = land_model("potion_shop", x, z, 1.35, PI / 2)
				shop_node = shop
				if shop: shop_colliders(shop)
				var mage_x: float = path_x(z) + plaza_pavement_half(z) + 0.95
				alchemist=StoryActor.new()
				add_child(alchemist)
				alchemist.configure(StoryNPC.model("sera"),"npc",100,Vector3(mage_x,height_at(mage_x,z-.4),z-.4))
				alchemist.rotation.y=PI/2
				StoryNPC.configure(alchemist,"sera")
				StoryNPC.make_label(alchemist,"Sera · Herbalist",1.73)
				light_at(Vector3(x - 2, height_at(x - 2, z) + 1.6, z), Color(0.36, 0.72, 0.42), 1.18, 6.0)
				continue
			var h: = land_model("house", x, z, rng.randf_range(0.86, 1.2), side * PI / 2.0 + rng.randf_range(-0.12, 0.12))
			stone_finish(h)
			camera_house_proxy(h)
			register_obstacle(Vector3(x, z, 2.3))
			if i % 2 == 0:
				light_at(Vector3(x - side * 2.0, road_y(z) + 2.2, z + 0.3), Color(1.0, 0.52, 0.18), 2.0, 7.0)
	central_footings=preload("res://world/central_masonry_footing_v77.gd").new()
	add_child(central_footings);central_footings.build(self)
	for z in [-13.0, -33.0, -45.0, -81.0, -175.0, -188.0]:
		for side in [-1.0, 1.0]:
			var distance: float = 12.0 if z == -13.0 else (5.6 if z > -100.0 else 6.0)
			var tower_scale: float = 1.05 if z > -100.0 else 1.35
			if z > -40.0: distance = maxf(distance + 5.65 * plaza_factor(z), plaza_pavement_half(z) + 5.2)
			if z == -13.0 or z == -33.0: distance = maxf(distance, 24.0)
			if z == -45.0: distance = maxf(distance, 9.8)
			if z == -175.0: distance = maxf(distance, 15.0)
			if z == -188.0: distance = maxf(distance, 15.0)
			if z < -112.0: distance = maxf(distance, ascent_shelf_half(z) + 3.5 * tower_scale + 1.0)
			var x: float = path_x(z) + side * distance
			var tower_z: float = z
			if z == -45.0 or z == -81.0:


				var edge: float = ravine_center(x) + (1.0 if z > -61.0 else -1.0) * (ravine_half_width(x) + 4.0)
				tower_z = maxf(z, edge) if z > -61.0 else minf(z, edge)
			var tower: = land_model("tower", x, tower_z, tower_scale, PI)
			if tower:
				tower_colliders(tower)
				anchor_tower_foundation(tower)
			if z > -100: register_obstacle(Vector3(x, tower_z, 1.8))

	for g_z in [-35.0, -175.0]:
		var gate_scale: = Vector3(1.8, 1.0, 1.0) if g_z < -112.0 else Vector3(1.25, 1.0, 1.0)
		var gate: = model("res://assets/world/gatehouse.glb", Vector3(path_x(g_z), road_y(g_z), g_z), gate_scale, road_yaw(g_z))
		if gate:
			gate_nodes.append(gate)
			landmarks.append(gate)
			stone_finish(gate)
			gate_colliders(gate)
			anchor_gate_support(gate)

	var keep_z: float = -215.0
	var keep: = model("res://assets/world/cathedral.glb", Vector3(path_x(-205), road_y(-205) - 0.7, keep_z), Vector3.ONE, 0)
	keep_node = keep
	if keep:
		landmarks.append(keep)
		stone_finish(keep)


	for i in range(7):
		var z: float = -85.0 - i * 3.8
		var side: float = -1 if i % 2 == 0 else 1
		var giant:=land_model("mushroom", path_x(z) + side * 8, z, 2.6 + i % 3 * 0.75, i * 0.7)
		if is_instance_valid(giant):giant.set_meta("mossvale_giant",true)

	for i in range(56):
		var z: = rng.randf_range(-106, 4)
		if z < -48 and z > -74: continue
		var x: = path_x(z) + (1.0 if i % 2 == 0 else -1.0) * maxf(rng.randf_range(3.1, 11), plaza_pavement_half(z) + 0.58)
		land_model("mushroom", x, z, rng.randf_range(0.35, 0.85), rng.randf_range( - PI, PI))
		if i % 2 == 0: land_model("foliage", x + 0.2, z + 0.5, rng.randf_range(0.6, 1.35), rng.randf_range( - PI, PI))

	if is_instance_valid(central_footings):central_footings.clear_approach_decor()

	for i in range(12):
		var z: float = -71.0 - i * 3.6
		var side: = 1.0 if i % 2 == 0 else -1.0
		var x: = path_x(z) + side * rng.randf_range(7, 12)

		if ravine_water_contains(x, z): z = ravine_center(x) - (ravine_half_width(x) + 2.0)
		var tree: = model("res://assets/cosmic/face_tree.glb", Vector3(x, height_at(x, z), z), Vector3.ONE * rng.randf_range(0.64, 1.0), side * 0.25)
		if tree: landmarks.append(tree)
		if i % 3 == 0: light_at(Vector3(x, road_y(z) + 1.5, z), Color(0.12, 0.66, 0.58), 1.7, 7)
	for i in range(3):
		var z: float = -86 - i * 42
		var x: float = path_x(z) + (-1.0 if i % 2 == 0 else 1.0) * 24.0
		var mountain: = model("res://assets/cosmic/eye_mountain.glb", Vector3(x, road_y(z) - 6, z), Vector3.ONE * 1.5)
		if mountain: landmarks.append(mountain)

	for i in range(15):
		var z: float = -112 - i * 5.1
		var side: float = -1 if i % 2 == 0 else 1
		var old_offset: float = rng.randf_range(8, 13)
		var rock_scale: float = rng.randf_range(1.1, 1.8)
		var yaw: float = rng.randf_range( - PI, PI)
		var offset: float = maxf(old_offset, ascent_shelf_half(z) + 4.75 * rock_scale + 0.8)
		if z < -113.0 and z > -155.0: offset = maxf(offset, 14.4)
		var x: float = path_x(z) + side * offset

		var center_y: float = height_at(x, z)
		var low_ground: float = center_y
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				low_ground = minf(low_ground, height_at(x + sx * 2.45 * rock_scale, z + sz * 2.1 * rock_scale))
		var embed: float = maxf(1.1, center_y - low_ground + 0.4)
		var cliff: = land_model("cliff", x, z, rock_scale, yaw, - embed)
		if cliff: _physical_rock(cliff)
	for i in [0, 4]:
		var z: float = -198.0 + (i % 2) * 4
		var sz: float = 1.65 if i == 2 else 1.4

		var side: float = -1.0 if i <= 2 else 1.0
		var intended: float = absf(float(i - 2) * 7.0)
		if i == 2:
			z = -201.0
			intended = 19.5
		var x: float = path_x(z) + side * maxf(intended, ascent_shelf_half(z) + 3.5 * sz + 1.15)
		var tower: = land_model("tower", x, z, sz, PI)
		if tower: tower_colliders(tower)

	for idx in range(4):
		add_villager(-4.0 - float(idx) * 8.2, -1.0 if idx % 2 == 0 else 1.0, idx)
	for idx in range(5):
		var street_z: float = 0.0 - float(idx) * 8.3
		var side: float = -1.0 if idx % 2 == 0 else 1.0
		make_lantern(path_x(street_z) + side * (3.82 + 4.08 * plaza_factor(street_z)), street_z, idx == 2)
		make_market_props(path_x(street_z + 1.75) - side * (4.4 + 4.08 * plaza_factor(street_z + 1.75)), street_z + 1.75, idx % 2 == 0)
	for z in [3.2, -7.6, -18.4, -31.1, -82.2, -96.4, -126.5, -139.3]:
		make_puddle(z, 1.0 if int(absf(z)) % 2 == 0 else -1.0, 1.8 + 0.35 * sin(z))
	make_sign(2.1, "THORNWICK")
	make_sign(-40.5, "HELIAC BRIDGE", -1)
	make_sign(-80.3, "OUTER FOREST", 1)
	make_sign(-105.5, "CAVERN", -1)
	build_cave()
	build_ascent_boundaries()
	make_motes()
	set_quality(quality)




	var celestial = preload("res://world/celestial_body_v13.gd")
	sun = celestial.new();add_child(sun);sun.configure(true, DayNightCycle.BODY_DISTANCE)
	moon = celestial.new();add_child(moon);moon.configure(false, DayNightCycle.BODY_DISTANCE)
	landmarks.append(sun);landmarks.append(moon)
	var old_tree: = model("res://assets/cosmic/face_tree.glb", Vector3(-22.8, height_at(-22.8, -24.0), -24.0), Vector3.ONE * 1.0, 0.25)
	if old_tree: landmarks.append(old_tree)
	moon_constellation = preload("res://world/moon_constellation.gd").new()
	add_child(moon_constellation)
	moon_constellation.build()
	if is_instance_valid(terrain_fill): terrain_fill.decorate()
	if is_instance_valid(bridge_water_v14): bridge_water_v14.build_bridges()
	expanse = preload("res://world/expanse_stream.gd").new()
	add_child(expanse);expanse.build(self)
	expanse.set_quality(quality)
	retro_world = preload("res://world/retro_world.gd").new()
	add_child(retro_world);retro_world.build(self)
	map_pins.append_array(retro_world.map_pins())
	build_direction_signs()
	reindex_obstacles()
	_cache_landmark_faces()

func _cache_landmark_faces() -> void :
	landmark_faces.clear();landmark_mouths.clear()
	for m in landmarks:
		if not is_instance_valid(m): continue
		if m.has_meta("celestial_v13"): continue
		for label in ["Eye_L", "Eye_R", "Eye", "EyePivot", "Eye_Left", "Eye_Right", "EyeLeft", "EyeRight", "MountainEye", "TreeEyeLeft", "TreeEyeRight"]:
			var n: = m.find_child(label, true, false)
			if n is Node3D:
				var amount_scale: float = 0.65 if label == "MountainEye" else (0.2 if label.begins_with("Tree") else 0.12)
				landmark_faces.append({"node": n, "upper": m.find_child(label + "_UpperLid", true, false), "lower": m.find_child(label + "_LowerLid", true, false), "factor": amount_scale})
		var mouth: = m.find_child("MouthPivot", true, false)
		if mouth is Node3D: landmark_mouths.append(mouth)

func _cull_nearby(camera_pos: Vector3) -> void :
	if is_instance_valid(terrain_fill): terrain_fill.update_visibility(camera_pos)
	if is_instance_valid(cavern_fill): cavern_fill.update_visibility(camera_pos)
	for signpost in direction_signs: signpost.visible = signpost.position.distance_squared_to(camera_pos) < 105.0 * 105.0
	var nearby: Array[Dictionary] = []
	var light_range: float = 16.0 if quality == "low" else (24.0 if quality == "medium" else 31.0)
	var max_lights: int = 4 if quality == "low" else (7 if quality == "medium" else 11)


	if mobile_scene and quality != "high": max_lights = 2 if quality == "low" else 4
	for l in lights:
		var distance_sq: float = l.position.distance_squared_to(camera_pos)
		if distance_sq < light_range * light_range: nearby.append({"light": l, "distance": distance_sq})
	nearby.sort_custom( func(a, b): return a.distance < b.distance)
	visible_lamps.clear()
	for i in range(mini(max_lights, nearby.size())): visible_lamps.append(nearby[i].light)


	for l in lights:
		var enabled: bool = l in visible_lamps
		if l.visible != enabled: l.visible = enabled
	var draw: float = 44.0 if quality == "low" else (64.0 if quality == "medium" else 92.0)
	# Rebuild from the current actual landmark collection, including Survival
	# removal/Creator changes; avoid O(scenery × landmarks) scans.
	var landmark_set:Dictionary={}
	for n in landmarks:landmark_set[n]=true
	for n in scenery:
		var reach: float = 100.0 if landmark_set.has(n) else draw
		var shown: bool = absf(n.position.z - camera_pos.z) < reach and absf(n.position.x - camera_pos.x) < reach + 26.0
		if n.visible != shown: n.visible = shown



	if is_instance_valid(nearby_building_batches):nearby_building_batches.sync()
	if is_instance_valid(central_footings):central_footings.update_visibility(camera_pos,draw)
	if is_instance_valid(terrain_fill):terrain_fill.update_simple_woodland_surface()
	if mossvale_giant_detail!=null:mossvale_giant_detail.tick()
	if mature_face_bark!=null:mature_face_bark.tick()
	for group in scenery_batches:
		var n: MultiMeshInstance3D = group.node
		var shown: bool = absf(n.position.z - camera_pos.z) < draw + 16.0 and absf(n.position.x - camera_pos.x) < draw + 42.0
		if group.get("mossvale_detail_only",false):shown=shown and mossvale_giant_detail!=null and mossvale_giant_detail.active
		if n.visible != shown: n.visible = shown
		var shadow_mode: int = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if mobile_scene and quality != "high" and bool(group.small) else int(group.shadow)
		if n.cast_shadow != shadow_mode: n.cast_shadow = shadow_mode
	for p in puddles:
		var reach: float = 13.0 if quality == "low" else 24.0
		p.visible = p.position.distance_squared_to(camera_pos) < reach * reach
	for v in villagers:
		var n: Node3D = v.node
		if not is_instance_valid(n): continue
		var reach: float = 16.0 if quality == "low" else 27.0
		var shown: bool = absf(n.position.z - camera_pos.z) < reach and absf(n.position.x - camera_pos.x) < reach + 6.0
		if shown:central_villager_life.prepare(self,v)
		n.visible = shown
		if v.rig and is_instance_valid(v.rig.player): v.rig.player.active = shown

func _adaptive_surface_detail()->void:
	# Spend spare mobile GPU headroom on existing licensed physical texture
	# detail only after the fastest adaptive tier is stable. Lower tiers do
	# not sample normal maps. No geometry, sky, moon or landmark changes.
	if not mobile_scene or quality!="medium":return
	for material in surface_amendments.values():
		if is_instance_valid(material) and material.has_meta("poly_haven_cc0") and material.normal_texture!=null:
			var detailed:bool=perf_tier==0
			if material.normal_enabled!=detailed:material.normal_enabled=detailed

func _apply_perf_tier()->void:
	get_viewport().scaling_3d_scale=PERF_SCALES[perf_tier]
	Engine.max_fps=30 if perf_tier==4 else 60
	perf_30_hold=perf_tier==4
	perf_shadow_reduced=perf_tier>=2
	_adaptive_surface_detail()
	if is_instance_valid(moon_light):
		moon_light.shadow_enabled=not perf_shadow_reduced
		moon_light.directional_shadow_max_distance=28.0 if perf_tier==0 else 22.0
	# Visual actors and original scene remain intact.
	if is_instance_valid(motes) and is_instance_valid(motes.multimesh):
		motes.multimesh.visible_instance_count=36 if perf_tier==0 else (30 if perf_tier==1 else 18)

func _evaluate_perf_fps(fps:int)->void:
	if fps<=0 or perf_30_hold:return
	if fps<50:
		perf_slow+=1;perf_fast=0
	elif fps>=58:
		perf_fast+=1;perf_slow=0
	else:
		perf_slow=0;perf_fast=0
	# Two consecutive deficient seconds trigger a step down. At the lowest
	# rendering tier, only persistent <42 FPS warrants a stable 30 cap.
	if perf_tier<3 and perf_slow>=2:
		perf_tier+=1;perf_slow=0;perf_fast=0;_apply_perf_tier()
	elif perf_tier==3 and perf_slow>=5:
		perf_slow=0
		if fps<42:
			perf_tier=4;_apply_perf_tier()
	# Resist quality oscillation. 12 stable seconds are needed to increase.
	elif perf_fast>=12 and perf_tier>0:
		perf_tier-=1;perf_fast=0;perf_slow=0;_apply_perf_tier()

func _adaptive_mobile_scale(dt: float) -> void :
	if not mobile_scene or quality!="medium":return
	var owner_game:=get_parent()
	# A stand-alone Realm can also be parented directly to a Window. Its
	# native integer window mode is unrelated to the game's string mode.
	if owner_game and "mode" in owner_game:
		var owner_mode:Variant=owner_game.get("mode")
		if owner_mode is String and owner_mode!="play":return
	# Ignore modal menus/cutscenes/loading/teleport when assessing gameplay.
	if owner_game and "ui" in owner_game and is_instance_valid(owner_game.ui) and owner_game.ui.overlay_open():return
	if owner_game and "creator_warp_pending" in owner_game and owner_game.creator_warp_pending:return
	perf_clock+=dt
	if perf_clock<1.0:return
	perf_clock=0.0
	_evaluate_perf_fps(Engine.get_frames_per_second())

func update_realm(dt: float, camera_pos: Vector3) -> void :
	if is_instance_valid(bridge_water_v14): bridge_water_v14.update_water(dt)
	time += dt
	if is_instance_valid(terrain_fill):terrain_fill.update_canopy_wind_time(time)
	if is_instance_valid(expanse):expanse.update_canopy_wind_time(time)
	_adaptive_mobile_scale(dt)
	cull_clock += dt;effect_clock += dt


	if cull_clock >= (0.18 if mobile_scene and quality != "high" else 0.1) or cull_camera.distance_squared_to(camera_pos) > 16.0:
		cull_clock = 0.0;cull_camera = camera_pos
		_cull_nearby(camera_pos)
		if is_instance_valid(face_tree_draw_batches):
			face_tree_draw_batches.sync(true)
			face_tree_draw_batches.update_mobile_lod(camera_pos,quality,mobile_scene,perf_tier)
	face_tick+=dt
	if not mobile_scene or quality=="high" or face_tick>=.033:
		var face_dt:=face_tick;face_tick=0.0
		_update_living_faces(face_dt)
		if is_instance_valid(face_tree_draw_batches):face_tree_draw_batches.sync()
	if is_instance_valid(day_night):
		day_night.update_cycle(dt, camera_pos, sun, moon)
	if is_instance_valid(moon_constellation) and is_instance_valid(day_night):
		moon_constellation.update_moons(dt, camera_pos, day_night.get_hour(), day_night.solar_elevation)
	ambient_tick+=dt
	if not mobile_scene or quality=="high" or ambient_tick>=.05:
		var ambient_dt:=ambient_tick;ambient_tick=0.0
		_update_ambient_props(ambient_dt)
	if motes:
		var cloud_center: = Vector3(camera_pos.x, road_y(camera_pos.z), camera_pos.z)
		motes.position = cloud_center
		if effect_clock >= (0.06 if mobile_scene and quality!="high" else 0.032):
			effect_clock = 0.0
			for i in range(motes.multimesh.visible_instance_count):
				var ph: float = mote_phase[i]
				var base: Vector3 = mote_offsets[i]
				var p: Vector3 = base + Vector3(sin(time * 0.65 + ph) * 0.6, sin(time * 1.05 + ph) * 0.34, cos(time * 0.5 + ph) * 0.9)
				var f: float = 0.78 + 0.33 * sin(time * 2.0 + ph)
				motes.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * f), p))

func _update_living_faces(dt:float)->void:
	var blink: = 1.0 - 0.95 * pow(maxf(0.0, sin(time * 0.74)), 50)
	for face in landmark_faces:
		var n: Node3D = face.node
		if not is_instance_valid(n) or not n.is_visible_in_tree(): continue
		n.scale.y = blink
		var amount: float = (1.0 - blink) * float(face.factor)
		if face.upper is Node3D: face.upper.position.y = - amount
		if face.lower is Node3D: face.lower.position.y = amount * 0.65
	for mouth in landmark_mouths:
		if is_instance_valid(mouth) and mouth.is_visible_in_tree(): mouth.scale.y = 0.92 + 0.18 * sin(time * 0.65)
	if is_instance_valid(sun) and sun.is_visible_in_tree() and sun.has_method("animate_living_face"): sun.animate_living_face(time, dt)
	if is_instance_valid(moon) and moon.is_visible_in_tree() and moon.has_method("animate_living_face"): moon.animate_living_face(time, dt)

func _update_ambient_props(dt:float)->void:
	for l in visible_lamps:
		var base: float = l.get_meta("base_energy", 1.25)
		l.light_energy = base * (0.94 + 0.06 * sin(time * 4.2 + l.position.z)) * (float(day_night.lantern_multiplier) if is_instance_valid(day_night) else 1.0)
		if l.has_meta("gem_phase"): l.light_color = GemLamp.light_color(time, float(l.get_meta("gem_phase")))
	var player_pos:=Vector3.INF
	var owner_node:=get_parent()
	if owner_node and "player_body" in owner_node and is_instance_valid(owner_node.player_body):
		player_pos=owner_node.player_body.global_position
	for v in villagers:
		var n:Node3D=v.node
		if is_instance_valid(n) and n.visible:
			central_villager_life.step(self,v,clampf(dt,.001,.12),player_pos)
func set_time_of_day(hour: float) -> void :
	if is_instance_valid(day_night): day_night.set_hour(hour)

func time_of_day() -> float:
	return day_night.get_hour() if is_instance_valid(day_night) else 0.0

func animate_flame(n: Node3D) -> void :
	for child in n.find_children("*", "MeshInstance3D", true, false):
		if not ("Corona" in child.name and ("Solar" in child.name or "Ember" in child.name)): continue
		var source: Material = child.get_active_material(0)
		if not source is StandardMaterial3D: continue
		var shader: = Shader.new()
		shader.code = "shader_type spatial;\nrender_mode unshaded,cull_disabled,fog_disabled;\nuniform sampler2D flame:source_color,repeat_enable;\nvoid fragment(){\nvec2 sc=UV+vec2(sin(UV.y*12.0+TIME*1.2)*0.025,-TIME*0.065);\nvec3 t=texture(flame,sc).rgb;\nfloat p=0.82+0.18*sin(TIME*5.0+UV.x*22.0+UV.y*14.0);\nALBEDO=t*p*1.32;\nEMISSION=t*0.5*p;\n}"









		var mat: = ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("flame", source.albedo_texture)
		child.set_surface_override_material(0, mat)



func place_road_row(z: float, lateral: float, width: float) -> void :
	var yaw: float = road_yaw(z)
	var lateral_axis: = Vector3(cos(yaw), 0, - sin(yaw))
	var base: = Vector3(path_x(z), road_y(z), z) + lateral_axis * lateral
	base.y = height_at(base.x, base.z) - 0.08
	var a: = Vector3(path_x(z + 2), road_y(z + 2), z + 2)
	var b: = Vector3(path_x(z - 2), road_y(z - 2), z - 2)
	var length: float = a.distance_to(b) * 1.055
	var road: = model("res://assets/world/cobble.glb", base, Vector3(width / 4.0, 0.75, length / 4.0), yaw)
	if road:
		road.rotation.x = atan2(b.y - a.y, Vector2(b.x - a.x, b.z - a.z).length())
		stone_finish(road, true)
		road_visual_rows.append(road)

func batch_road_visuals() -> void :



	if road_visual_rows.is_empty(): return
	var groups: Dictionary = {}
	var source_meshes: int = 0
	var source_rows: int = road_visual_rows.size()
	var removable: Array[Node3D] = []
	var inverse: Transform3D = global_transform.affine_inverse()
	for road in road_visual_rows:
		if not is_instance_valid(road): continue


		if not road.find_children("*", "CollisionObject3D", true, false).is_empty(): continue
		var meshes: Array = road.find_children("*", "MeshInstance3D", true, false)
		if meshes.is_empty(): continue
		var safe: bool = true
		for child in meshes:
			if not child.mesh or child.mesh.get_surface_count() != 1: safe = false;break
		if not safe: continue
		var sector: int = floori(road.position.z / 20.0)
		var origin: = Vector3(0, 0, sector * 20.0 + 10.0)
		for child in meshes:
			var mesh: Mesh = child.mesh
			var mat: Material = child.get_active_material(0)
			var key: String = "%d:%d:%d" % [sector, mesh.get_instance_id(), mat.get_instance_id() if mat else 0]
			if not groups.has(key): groups[key] = {"mesh": mesh, "material": mat, "origin": origin, "transforms": []}
			var local: Transform3D = inverse * child.global_transform
			local.origin -= origin
			groups[key].transforms.append(local)
			source_meshes += 1
		removable.append(road)
	var instances: int = 0
	for info in groups.values():
		var batch: = MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = info.mesh;batch.instance_count = info.transforms.size()
		for i in range(info.transforms.size()): batch.set_instance_transform(i, info.transforms[i])
		var model_batch: = MultiMeshInstance3D.new()
		model_batch.name = "CobbleRoadSector_%d" % scenery.size()
		model_batch.multimesh = batch;model_batch.material_override = info.material


		model_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model_batch.position = info.origin;add_child(model_batch)
		scenery.append(model_batch)
		instances += batch.instance_count
	for road in removable:
		scenery.erase(road)
		remove_child(road);road.queue_free()
	road_visual_rows.clear()
	road_visual_stats = {"rows": source_rows, "batched_rows": removable.size(), "original_meshes": source_meshes, "instances": instances, "batch_calls": groups.size()}
	print("ROAD_BATCH ", road_visual_stats)

func set_simple_settlement_grade(enabled:bool,villages:Node3D)->void:
	if enabled and settlement_day_grade==null:
		settlement_day_grade=load("res://world/settlement_day_grade_v147.gd").new()
		settlement_day_grade.setup(self,villages)
	if settlement_day_grade!=null:settlement_day_grade.set_requested(enabled,float(day_night.daylight) if is_instance_valid(day_night) else 1.)

func update_simple_settlement_grade(daylight:float)->void:
	if settlement_day_grade!=null:settlement_day_grade.refresh(daylight)

func set_simple_building_batch(enabled:bool)->void:
	simple_building_batch_requested=enabled
	_refresh_simple_building_batch()

func _refresh_simple_building_batch()->void:
	if simple_building_batch_requested and mobile_scene and quality=="medium" and not is_instance_valid(nearby_building_batches):
		nearby_building_batches=load("res://world/nearby_building_residual_batches_v156.gd").new();add_child(nearby_building_batches);nearby_building_batches.configure(self)
	if is_instance_valid(nearby_building_batches):nearby_building_batches.set_requested(simple_building_batch_requested)

func set_simple_canopy(enabled:bool)->void:
	if is_instance_valid(terrain_fill):terrain_fill.set_simple_canopy(enabled)
	if is_instance_valid(expanse):expanse.set_simple_canopy(enabled)

func set_simple_face_bark(enabled:bool)->void:
	if enabled and mature_face_bark==null:
		mature_face_bark=load("res://world/mature_face_bark_v144.gd").new()
		mature_face_bark.setup(self)
	if mature_face_bark!=null:mature_face_bark.set_requested(enabled)

func set_simple_mossvale(enabled:bool)->void:
	if enabled and mossvale_giant_detail==null:
		mossvale_giant_detail=load("res://world/mossvale_giant_detail_v141.gd").new()
		mossvale_giant_detail.setup(self)
	if mossvale_giant_detail!=null:mossvale_giant_detail.set_requested(enabled)

func batch_static_scenery() -> void :




	if not scenery_batches.is_empty(): return
	var allowed: = ["house.glb", "tower.glb", "bridge.glb", "cliff.glb", "mushroom.glb", "foliage.glb"]
	var groups: Dictionary = {}
	var inverse: = global_transform.affine_inverse()
	for n in scenery:
		if not is_instance_valid(n) or n in landmarks: continue
		var file: = str(n.get_meta("static_asset_path", "")).get_file()
		if not file in allowed: continue
		var sector: = Vector2i(floori(n.position.x / 28.0), floori(n.position.z / 28.0))
		var origin: = Vector3((sector.x + 0.5) * 28.0, 0.0, (sector.y + 0.5) * 28.0)
		for child in n.find_children("*", "MeshInstance3D", true, false):
			var mi: = child as MeshInstance3D
			if not mi.mesh or mi.skin or not mi.visible or mi.material_overlay: continue
			var key: = "%s:%s:%s:%s" % [sector, mi.mesh.get_instance_id(), mi.cast_shadow, mi.layers]
			var materials: Array[Material] = []
			var safe: = true
			for s in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(s)
				if not mat is StandardMaterial3D or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: safe = false;break
				materials.append(mat);key += ":%d" % mat.get_instance_id()
			if not safe or materials.is_empty(): continue
			if not groups.has(key): groups[key] = {"mesh": mi.mesh, "mats": materials, "origin": origin, "shadow": mi.cast_shadow, "layers": mi.layers, "small": file in ["mushroom.glb", "foliage.glb"], "nodes": [], "transforms": [], "giant_flags": [], "fungus_kind": "cap" if str(mi.name).to_lower().contains("cap") else "stem"}
			var t: Transform3D = inverse * mi.global_transform;t.origin -= origin
			groups[key].nodes.append(mi);groups[key].transforms.append(t)
			groups[key].giant_flags.append(file=="mushroom.glb" and n.get_meta("mossvale_giant",false))
	var originals: = 0; var calls_saved: = 0
	for info in groups.values():
		if info.nodes.size() < 2:
			if info.giant_flags.has(true):
				var single:MeshInstance3D=info.nodes[0]
				mossvale_giant_records.append({"single":single,"kind":info.fungus_kind,"old_mesh":single.mesh,"old_override":single.get_surface_override_material(0)})
			continue
		var copy: Mesh = info.mesh.duplicate() as Mesh
		for i in range(info.mats.size()): copy.surface_set_material(i, info.mats[i])
		var multi: = MultiMesh.new();multi.transform_format = MultiMesh.TRANSFORM_3D;multi.mesh = copy;multi.instance_count = info.transforms.size()
		for i in range(info.transforms.size()): multi.set_instance_transform(i, info.transforms[i])
		var vis: = MultiMeshInstance3D.new();vis.name = "LocalSceneryBatch_%d" % scenery_batches.size();vis.multimesh = multi;vis.cast_shadow = info.shadow;vis.layers = info.layers
		add_child(vis);vis.position = info.origin
		for n in info.nodes: n.hide()
		scenery_batches.append({"node": vis, "small": info.small, "shadow": info.shadow})
		if info.giant_flags.has(true):
			var giants:Array=[];var little:Array=[]
			for i in range(info.transforms.size()):
				if info.giant_flags[i]:giants.append(info.transforms[i])
				else:little.append(info.transforms[i])
			mossvale_giant_records.append({"node":vis,"kind":info.fungus_kind,"old_mesh":copy,"all":info.transforms.duplicate(),"small":little,"giant":giants,"shadow":info.shadow})

		originals += info.nodes.size();calls_saved += (info.nodes.size() - 1) * info.mats.size()
	scenery_batch_stats = {"original_mesh_instances": originals, "batches": scenery_batches.size(), "surface_submissions_saved": calls_saved}



	var trim_saved: = 0
	for prop in street_props:
		var trim_groups: Dictionary = {}
		for child in prop.get_children():
			if not child is MeshInstance3D: continue
			if not (child.mesh is BoxMesh or child.mesh is CylinderMesh): continue
			var material: Material = child.get_active_material(0)
			if not material is StandardMaterial3D or material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue
			var id: int = material.get_instance_id()
			if not trim_groups.has(id):
				var tool: = SurfaceTool.new();tool.begin(Mesh.PRIMITIVE_TRIANGLES);tool.set_material(material)
				trim_groups[id] = {"tool": tool, "originals": []}
			var builder: SurfaceTool = trim_groups[id].tool
			builder.append_from(child.mesh, 0, child.transform)
			trim_groups[id].originals.append(child)
		for group in trim_groups.values():
			if group.originals.size() < 2: continue
			var merged: = MeshInstance3D.new();merged.name = "StaticTrimBatch";merged.mesh = group.tool.commit();merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			prop.add_child(merged)
			for child in group.originals: child.hide()
			trim_saved += group.originals.size() - 1
	scenery_batch_stats["local_trim_submissions_saved"] = trim_saved
	if not is_instance_valid(face_tree_draw_batches):
		face_tree_draw_batches=preload("res://world/face_tree_batches_v22.gd").new()
		add_child(face_tree_draw_batches);face_tree_draw_batches.build(self)
		scenery_batch_stats["face_tree_submissions_saved"]=face_tree_draw_batches.saved_submissions
	print("SCENERY_BATCH ", scenery_batch_stats)

func _parapet_section(side: float, z: float) -> bool:

	return z <= -152.0 and z >= -201.7

func _ascent_edge(z: float, side: float) -> Vector3:
	var x: float = path_x(z) + side * (ascent_shelf_half(z) - 0.11 * tangent_factor(z))
	return Vector3(x, height_at(x, z), z)

func _ascent_stone_mat() -> StandardMaterial3D:
	var mat: = _material("res://assets/pbr/castle_brick_01_diff.jpg", Color(0.43, 0.49, 0.6), 0.77)
	mat.normal_enabled = true;mat.normal_texture = load("res://assets/pbr/castle_brick_01_nor_gl.jpg");mat.normal_scale = 0.68
	mat.uv1_triplanar = true;mat.uv1_world_triplanar = true;mat.uv1_scale = Vector3.ONE * 0.82
	mat.metallic_specular = 0.38
	return mat

func _ascent_batch(mesh: Mesh, mat: Material, list: Array[Transform3D], label: String) -> void :
	if list.is_empty(): return
	var mm: = MultiMesh.new();mm.transform_format = MultiMesh.TRANSFORM_3D;mm.mesh = mesh;mm.instance_count = list.size()
	for i in range(list.size()): mm.set_instance_transform(i, list[i])
	var n: = MultiMeshInstance3D.new();n.name = label;n.multimesh = mm;n.material_override = mat;add_child(n)

func _tooth_mesh() -> ArrayMesh:

	var st: = SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	var radii: Array = [0.48, 0.44, 0.31, 0.17, 0.025]
	var heights: Array = [ - 0.2, 0.35, 0.9, 1.35, 1.72]
	for j in range(5):
		var circle: Array[Vector3] = []
		for i in range(7):
			var a: float = TAU * i / 7.0
			var r: float = float(radii[j]) * (0.8 + 0.23 * sin(i * 2.12 + j * 0.64))
			circle.append(Vector3(cos(a) * r + float(j) * 0.038, float(heights[j]), sin(a) * r + float(j) * 0.042))
		rings.append(circle)
	for j in range(4):
		for i in range(7):
			var k: int = (i + 1) % 7
			var verts: Array[Vector3] = [rings[j][i], rings[j + 1][i], rings[j + 1][k], rings[j][k]]
			for idx in [0, 2, 1, 0, 3, 2]:
				st.set_uv(Vector2(float(i) / 7.0, float(j) * 0.42));st.add_vertex(verts[idx])
	st.index();st.generate_normals();return st.commit()

func build_ascent_boundaries() -> void :

	ascent_boundaries = StaticBody3D.new();ascent_boundaries.name = "ContinuousStormAscentParapets"
	ascent_boundaries.collision_layer = 3;ascent_boundaries.collision_mask = 0;add_child(ascent_boundaries)
	var mat: = _ascent_stone_mat()
	var block: = BoxMesh.new();block.size = Vector3.ONE
	var blocks: Array[Transform3D] = []; var caps: Array[Transform3D] = []; var pillars: Array[Transform3D] = []
	var spikes: Array[Transform3D] = []; var fangs: Array[Transform3D] = []
	var rand: = RandomNumberGenerator.new();rand.seed = 82741
	for side in [-1.0, 1.0]:
		for i in range(54):
			var z0: float = -152.0 - float(i) * 0.92
			var z1: float = z0 - 0.92
			var a: Vector3 = _ascent_edge(z0, float(side)); var b: Vector3 = _ascent_edge(z1, float(side))
			var mid: Vector3 = (a + b) * 0.5; var z: float = (z0 + z1) * 0.5
			var yaw: float = atan2(b.x - a.x, b.z - a.z)
			var length: float = Vector2(b.x - a.x, b.z - a.z).length()
			var basis: = Basis(Vector3.UP, yaw)
			if _parapet_section(float(side), z):

				var box: = BoxShape3D.new();box.size = Vector3(0.54, 1.58, length + 0.24)
				var cs: = CollisionShape3D.new();cs.shape = box;ascent_boundaries.add_child(cs)
				cs.position = mid + Vector3.UP * 0.7;cs.rotation.y = yaw
				for row in range(3):
					var p: = mid + Vector3.UP * (0.19 + row * 0.34)
					blocks.append(Transform3D(basis * Basis.from_scale(Vector3(0.52, 0.36, length + 0.25)), p))
				caps.append(Transform3D(basis * Basis.from_scale(Vector3(0.64, 0.18, length + 0.25)), mid + Vector3.UP * 1.16))
				if i % 6 == 0:
					pillars.append(Transform3D(basis * Basis.from_scale(Vector3(0.79, 1.44, 0.79)), mid + Vector3.UP * 0.72))
					spikes.append(Transform3D(basis * Basis.from_scale(Vector3(0.72, 0.66, 0.72)), mid + Vector3.UP * 1.49))
			else:

				if i % 3 != 0:
					var p: = mid + Vector3.UP * 0.035
					blocks.append(Transform3D(basis * Basis.from_scale(Vector3(0.28, 0.17, length * 0.62)), p))


			if side > 0.0 and i % 2 == 0 and z > -193.0 and z < -155.0:
				var fx: float = path_x(z) + float(side) * (ascent_shelf_half(z) + rand.randf_range(1.2, 2.7))
				var fy: float = height_at(fx, z) - 0.28
				var scale: float = rand.randf_range(0.86, 1.75)
				fangs.append(Transform3D(Basis.from_euler(Vector3(rand.randf_range( - 0.12, 0.12), rand.randf_range( - PI, PI), - 0.08)).scaled(Vector3(scale * 0.72, scale, scale * 0.72)), Vector3(fx, fy, z)))
	_ascent_batch(block, mat, blocks, "WeatheredParapetMasonry")
	_ascent_batch(block, mat, caps, "CutSlateCapstones")
	_ascent_batch(block, mat, pillars, "BrokenGothicPillars")
	var fang_mat: = ShaderMaterial.new()
	var fang_shader: = Shader.new()
	fang_shader.code = "shader_type spatial;\nuniform sampler2D rock:source_color,repeat_enable,filter_linear_mipmap;\nvarying vec3 wp;\nvarying vec3 wn;\nvoid vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;wn=normalize(mat3(MODEL_MATRIX)*NORMAL);}\nvoid fragment(){\n vec3 w=pow(abs(normalize(wn)),vec3(3.0));w/=max(w.x+w.y+w.z,.0001);\n vec3 r=texture(rock,wp.yz*.55).rgb*w.x+texture(rock,wp.xz*.55).rgb*w.y+texture(rock,wp.xy*.55).rgb*w.z;\n float crack=1.0-smoothstep(.025,.12,abs(sin(wp.y*3.9+wp.x*2.5+sin(wp.z*2.1)*1.8+r.r*5.0)));\n float pulse=.60+.40*sin(TIME*1.1+wp.z*.26);\n ALBEDO=r*vec3(.48,.53,.65)+vec3(.025,.028,.039);\n ROUGHNESS=.69;SPECULAR=.36;\n EMISSION=vec3(.15,.06,.66)*crack*pulse*.44;\n}"













	fang_mat.shader = fang_shader
	fang_mat.set_shader_parameter("rock", load("res://assets/sky/rock.jpg"))
	var fang: = _tooth_mesh()
	_ascent_batch(fang, fang_mat, fangs, "RavineFangStoneFormations")
	_ascent_batch(fang, mat, spikes, "GothicParapetFinials")
	preload("res://world/road_reference_v19.gd").build_ascent(self)

func build_bypass_parapets() -> void :


	var route: = castle_bypass_route()
	var rail: = StaticBody3D.new();rail.name = "CastleSideTrailParapets";rail.collision_layer = 3;rail.collision_mask = 0
	add_child(rail)
	var mat: = _material("res://assets/world/gatehouse_AshMasonry.png", Color(0.56, 0.64, 0.72), 0.94)
	mat.uv1_triplanar = true;mat.uv1_scale = Vector3(0.62, 0.62, 0.62)
	for side in [-1.0, 1.0]:
		for i in range(1, route.size() - 2):
			var a: Vector3 = route[i]; var b: Vector3 = route[i + 1]
			if a.x < 20.0 or a.z > -207.0 or b.z < -229.0: continue
			var tangent: = Vector2(b.x - a.x, b.z - a.z).normalized()
			var normal: Vector2 = Vector2( - tangent.y, tangent.x) * float(side) * 3.0
			var p: = Vector3(a.x + normal.x, 0, a.z + normal.y); var q: = Vector3(b.x + normal.x, 0, b.z + normal.y)
			p.y = height_at(p.x, p.z);q.y = height_at(q.x, q.z)
			var mid: Vector3 = (p + q) * 0.5
			var length: float = Vector2(q.x - p.x, q.z - p.z).length() + 0.14
			var box: = BoxShape3D.new();box.size = Vector3(0.36, 1.28, length)
			var cs: = CollisionShape3D.new();cs.shape = box;rail.add_child(cs)
			cs.position = mid + Vector3.UP * 0.58;cs.rotation.y = atan2(q.x - p.x, q.z - p.z)
			var mesh: = BoxMesh.new();mesh.size = Vector3(0.42, 0.76, length)
			var vis: = MeshInstance3D.new();vis.mesh = mesh;vis.material_override = mat;rail.add_child(vis)
			vis.position = mid + Vector3.UP * 0.25;vis.rotation.y = cs.rotation.y

func gate_colliders(gate: Node3D) -> void :

	for side in [-1.0, 1.0]:
		solid_proxy(gate, Vector3(3.24, 9.9, 4.35), Vector3(side * 4.38, 4.95, 0))

	solid_proxy(gate, Vector3(11.9, 2.35, 3.0), Vector3(0, 9.275, 0))

func anchor_gate_support(gate: Node3D) -> void :

	var ascent_gate:bool=gate.position.z< -112.0
	var mat: = _material("res://assets/world/ascent_weathered_masonry_v73.png" if ascent_gate else "res://assets/world/gatehouse_AshMasonry.png", Color(0.6, 0.66, 0.75), 0.94)
	for side in [-1.0, 1.0]:
		var local_x: float = side * 4.38
		var low: float = gate.position.y
		for xx in [-1.51, 1.51]:
			for zz in [-1.96, 1.96]:
				var wp: Vector3 = gate.to_global(Vector3(local_x + xx, 0, zz))
				low = minf(low, height_at(wp.x, wp.z))
		var h: float = gate.position.y - low + 0.37
		if h < 0.5: continue
		var support: = MeshInstance3D.new()
		var block: = BoxMesh.new();block.size = Vector3(3.2, h, 4.05)

		var local_mat: = mat.duplicate() as StandardMaterial3D
		local_mat.uv1_triplanar = true
		local_mat.uv1_scale = Vector3(0.46, 0.46, 0.46)
		support.mesh = block;support.material_override = local_mat
		support.name = "AnchoredGatePillarFoundation"
		gate.add_child(support);support.position = Vector3(local_x, - h * 0.5 + 0.05, 0)
		solid_proxy(gate, Vector3(3.2, h, 4.05), Vector3(local_x, - h * 0.5 + 0.05, 0))

func anchor_tower_foundation(tower: Node3D) -> void :


	var low: float = tower.global_position.y
	for i in range(8):
		var angle: float = TAU * float(i) / 8.0
		var p: Vector3 = tower.to_global(Vector3(cos(angle) * 2.12, 0.0, sin(angle) * 2.12))
		low = minf(low, water_bed_at(p.x, p.z))
	var depth: float = (tower.global_position.y - low + 0.28) / maxf(0.01, tower.scale.y)
	if depth < 0.38: return
	var mat: = _ascent_stone_mat()
	var base: = MeshInstance3D.new();base.name = "BankAnchoredTowerMasonryFoundation"
	var stone: = CylinderMesh.new();stone.top_radius = 2.18;stone.bottom_radius = 2.32;stone.height = depth;stone.radial_segments = 20
	base.mesh = stone;base.material_override = mat;tower.add_child(base);base.position.y = - depth * 0.5 + 0.07
	var body: = StaticBody3D.new();body.name = "TowerBasaltFootingCollision";body.collision_layer = 3;body.collision_mask = 0
	tower.add_child(body);body.position.y = base.position.y
	var cs: = CollisionShape3D.new(); var cylinder: = CylinderShape3D.new();cylinder.radius = 2.15;cylinder.height = depth
	cs.shape = cylinder;body.add_child(cs)

func tower_colliders(tower: Node3D) -> void :

	tower_nodes.append(tower)
	var body: = StaticBody3D.new()
	body.name = "SolidTowerFootprint"
	body.collision_layer = 3;body.collision_mask = 0
	tower.add_child(body)
	var shape: = CollisionShape3D.new()
	var cylinder: = CylinderShape3D.new()
	cylinder.radius = 2.24;cylinder.height = 6.8
	shape.shape = cylinder
	body.add_child(shape);shape.position.y = 3.4
	solid_proxy(tower, Vector3(3.3, 4.8, 3.3), Vector3(0, 9.2, 0))

func shop_colliders(shop: Node3D) -> void :

	solid_proxy(shop, Vector3(2.8, 1.14, 0.68), Vector3(-0.3, 0.57, -0.9))
	solid_proxy(shop, Vector3(3.36, 2.42, 0.62), Vector3(0, 1.21, 1.13))
	solid_proxy(shop, Vector3(1.31, 1.05, 1.31), Vector3(1.27, 0.52, -0.08))
	for x in [-1.9, 1.9]:
		for z in [-1.22, 1.3]:
			solid_proxy(shop, Vector3(0.24, 2.9, 0.24), Vector3(x, 1.45, z))
	solid_proxy(shop, Vector3(4.25, 0.27, 3.13), Vector3(0, 3.03, 0))

# Route boulders match the actual imported stone contours, including climbable tops.
func _physical_rock(parent:Node3D)->void:
	var traversal=preload("res://world/traversal_surfaces_v19.gd")
	var body:=StaticBody3D.new()
	body.name="ClimbableStoneCollision";parent.add_child(body)
	var faces:=PackedVector3Array()
	for n in parent.find_children("*","MeshInstance3D",true,false):
		traversal.append_mesh_faces(faces,body,n)
	if traversal.set_faces_shape(body,faces,"route_rock")==null:
		body.queue_free()
		solid_proxy(parent,Vector3(6.8,7.8,5.7),Vector3(0,3.9,0))

func solid_proxy(parent: Node3D, dimensions: Vector3, center: Vector3) -> void :
	var body: = StaticBody3D.new()
	body.name = "SolidShopOrProp"
	body.collision_layer = 3
	body.collision_mask = 0
	var shape: = CollisionShape3D.new()
	var box: = BoxShape3D.new()
	box.size = dimensions
	shape.shape = box
	parent.add_child(body)
	body.add_child(shape)
	shape.position = center
