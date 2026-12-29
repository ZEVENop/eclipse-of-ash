extends Node3D


const Z_START: float = 400.0
const Z_END: float = -400.0
const Z_STEP: float = 2.0
var OFFSETS: PackedFloat32Array = PackedFloat32Array([-64, -56, -48, -40, -34, -30, -26, -22, -18, -15, -12, -10, -9, -8, -7.5, -7, -6.5, -6, -5.5, -5, -4.5, -4, -3.5, -3, -2.75, -2.45, -2.2, -1.95, -1.75, -1.4, 0, 1.4, 1.75, 1.95, 2.2, 2.45, 2.75, 3, 3.5, 4, 4.5, 5, 5.5, 6, 6.5, 7, 7.5, 8, 9, 10, 12, 15, 18, 22, 26, 30, 34, 40, 48, 56, 64])
const BRANCHES: Array = [{"z0": 76.0, "z1": 13.0, "side": -1.0, "reach": 24.0, "stone": false}, {"z0": 76.0, "z1": 13.0, "side": 1.0, "reach": 25.5, "stone": false}, {"z0": 9.0, "z1": -42.0, "side": -1.0, "reach": 17.5, "stone": true}, {"z0": 9.0, "z1": -42.0, "side": 1.0, "reach": 18.4, "stone": true}, {"z0": -83.2, "z1": -108.7, "side": -1.0, "reach": 15.0, "stone": false}, {"z0": -83.2, "z1": -108.7, "side": 1.0, "reach": 16.8, "stone": false}]
var realm: Node3D
var grid_rows: PackedFloat32Array = PackedFloat32Array()
var grid_columns: PackedFloat32Array = PackedFloat32Array()
var grid_height_values: PackedFloat32Array = PackedFloat32Array()
# Immutable analytic row X values, same double precision as _grid_x().
var grid_x_values:=PackedFloat64Array()
var path_polylines: Array = []
var trail_cells: Dictionary = {}
var outer_trail_meshes: Array[MeshInstance3D] = []
var prepared_outer_paths: Array[PackedVector2Array] = []
var grade_cells: Dictionary = {}
var west_road_grade_points:=PackedVector2Array()
var west_road_grade_heights:=PackedFloat32Array()
var west_road_grade_cells:Dictionary={}
var grade_active: bool = false
var terrain_mesh: MeshInstance3D
var terrain_render_sectors:Node3D
var horizon_meshes: Array[MeshInstance3D] = []
var terrain_material: ShaderMaterial
var grass_material: StandardMaterial3D
var story_meadow_enabled:=false
var story_meadow_groups:Array[Dictionary]=[]
var bark_material: StandardMaterial3D
var leaf_material: StandardMaterial3D
var stone_material: StandardMaterial3D
var moss_material: StandardMaterial3D
var shade_material: StandardMaterial3D
var earth_path: StandardMaterial3D
var stone_path: StandardMaterial3D
var ascent_road_material: ShaderMaterial
var ascent_mortar: Material
var plaza_stone_material: ShaderMaterial
var ascent_tile_count: = 0
var low_cap: StandardMaterial3D
var low_stem: StandardMaterial3D
var low_cap_mesh: Mesh
var low_stem_mesh: Mesh
const ForestArt=preload("res://world/forest_art_v31.gd")
var tree_templates: Array[Array] = []
var tree_leaf_material:StandardMaterial3D
var simple_canopy_requested:=false
var canopy_wind_material:ShaderMaterial
const CanopyWind=preload("res://world/forest_canopy_wind_v145.gd")

var groups: Array[Dictionary] = []
var branch_meshes: Array[MeshInstance3D] = []
var cobble_underlays: Array[MeshInstance3D] = []
var stream_meshes: Array[MeshInstance3D] = []
var quality: String = "medium"
var rand: = RandomNumberGenerator.new()

func _mat(tex: String, tint: Color, rough: float = 0.92) -> StandardMaterial3D:
	var m: = StandardMaterial3D.new()
	m.albedo_color = tint
	m.roughness = rough
	m.metallic_specular = 0.18
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists(tex): m.albedo_texture = load(tex)
	return m

func build_ground(owner: Node3D) -> void :
	realm = owner
	terrain_material = ShaderMaterial.new()
	var shader: Shader = load("res://world/shaders/terrain_detail_v23.gdshader")

























































	terrain_material.shader = shader
	terrain_material.set_shader_parameter("ground_tex", load("res://assets/pbr/forest_ground_04_diff.jpg"))
	terrain_material.set_shader_parameter("rock_tex", load("res://assets/pbr/lichen_rock_diff.jpg"))
	terrain_material.set_shader_parameter("rocky_ground_tex",load("res://assets/pbr/rocks_ground_02_diff.jpg"))
	terrain_material.set_shader_parameter("soil_normal",load("res://assets/pbr/forest_ground_04_nor_gl.jpg"))
	terrain_material.set_shader_parameter("rock_normal",load("res://assets/pbr/rocks_ground_02_nor_gl.jpg"))
	terrain_material.set_shader_parameter("story_meadow_surface",0.0)
	terrain_material.set_shader_parameter("simple_woodland_surface",0.0)
	terrain_material.set_shader_parameter("hamlet_grass",load("res://assets/pbr/wilderness_v53/leafy_grass_diff_1k.jpg"))
	terrain_material.set_shader_parameter("hamlet_normal",load("res://assets/pbr/wilderness_v53/leafy_grass_nor_gl_1k.jpg"))
	_prepare_outer_grade()
	_build_square_ground()



func _grid_x(z: float, offset: float) -> float:

	return offset + realm.path_x(z) * (1.0 - smoothstep(64.0, 400.0, absf(offset)))

# Exact deterministic C113 grid and render-sector resources. Loading avoids
# regenerating the same 115,976 original terrain triangles and 58,473
# analytic coordinates at every boot. Keep the procedural path as fallback.
const EXACT_GRID_CACHE_PATH:String="res://assets/world/terrain_cache/original_terrain_grid_v166.res"
const EXACT_GRID_CACHE_SCHEMA:String="eclipse_exact_terrain_grid_v166_c113"
var use_baked_terrain_grid:bool=true
var baked_grid_used:bool=false

func _load_exact_terrain_grid()->bool:
	if not ResourceLoader.exists(EXACT_GRID_CACHE_PATH):return false
	var data:Resource=load(EXACT_GRID_CACHE_PATH)
	if data==null or data.get_meta("schema","")!=EXACT_GRID_CACHE_SCHEMA:return false
	var rows:PackedFloat32Array=data.get_meta("rows",PackedFloat32Array())
	var cols:PackedFloat32Array=data.get_meta("cols",PackedFloat32Array())
	var xs:PackedFloat64Array=data.get_meta("x",PackedFloat64Array())
	var hs:PackedFloat32Array=data.get_meta("heights",PackedFloat32Array())
	var mesh:Mesh=data.get_meta("source_mesh",null)
	var sectors:Array=data.get_meta("sectors",[])
	var triangles:int=int(data.get_meta("triangles",0))
	if rows.size()!=267 or cols.size()!=219 or xs.size()!=rows.size()*cols.size() or hs.size()!=xs.size():return false
	if not is_instance_valid(mesh) or mesh.get_surface_count()!=1 or mesh.surface_get_array_len(0)!=xs.size() or mesh.surface_get_array_index_len(0)!=triangles*3 or triangles!=115976 or sectors.size()!=16:return false
	var count:int=0
	for info in sectors:
		if not info is Dictionary or not info.get("mesh") is Mesh or not info.get("rect") is Vector4i:return false
		var part:Mesh=info.mesh
		var rect:Vector4i=info.rect
		if part.get_surface_count()!=1 or rect.z<2 or rect.w<2 or part.surface_get_array_len(0)!=rect.z*rect.w or part.surface_get_array_index_len(0)!=(rect.z-1)*(rect.w-1)*6:return false
		count+=part.surface_get_array_index_len(0)/3
	if count!=triangles:return false
	grid_rows=rows;grid_columns=cols;grid_x_values=xs;grid_height_values=hs
	terrain_mesh=MeshInstance3D.new()
	terrain_mesh.name="PlayableSquareTerrain_800x800"
	terrain_mesh.mesh=mesh;terrain_mesh.material_override=terrain_material
	terrain_mesh.cast_shadow=int(data.get_meta("source_shadow",GeometryInstance3D.SHADOW_CASTING_SETTING_ON))
	terrain_mesh.layers=int(data.get_meta("source_layers",1));terrain_mesh.gi_mode=int(data.get_meta("source_gi",GeometryInstance3D.GI_MODE_STATIC))
	add_child(terrain_mesh)
	terrain_render_sectors=Node3D.new();terrain_render_sectors.name="ExactGroundRenderSectors41";add_child(terrain_render_sectors)
	for info in sectors:
		var n:=MeshInstance3D.new();n.name=str(info.name);n.mesh=info.mesh
		n.material_override=terrain_material;n.cast_shadow=int(info.shadow);n.layers=int(info.layers);n.gi_mode=int(info.gi)
		n.set_meta("source_grid_rect",info.rect);terrain_render_sectors.add_child(n)
	terrain_render_sectors.set_meta("exact_source_triangles",triangles)
	set_terrain_partitioned(true);baked_grid_used=true
	return true

func _build_square_ground() -> void :
	baked_grid_used=false
	if use_baked_terrain_grid and _load_exact_terrain_grid():return

	grid_rows.clear();grid_columns.clear();grid_height_values.clear();grid_x_values.clear()

	for i in range(22): grid_rows.append(400.0 - float(i) * 10.0)
	for z in range(188, 99, -2): grid_rows.append(float(z))
	for i in range(1, 187): grid_rows.append(100.0 - float(i) * 2.0)

	for i in range(1, 15): grid_rows.append(lerpf(-272.0, -400.0, float(i) / 14.0))
	for i in range(42): grid_columns.append(-400.0 + float(i) * 8.0)
	for off in OFFSETS: grid_columns.append(off)
	for i in range(1, 43): grid_columns.append(64.0 + float(i) * 8.0)
	for x in range(-140, -19, 2):
		if not grid_columns.has(float(x)): grid_columns.append(float(x))
	for x in range(-180, 185, 4):
		if not grid_columns.has(float(x)): grid_columns.append(float(x))
	grid_columns.sort()
	var count: int = grid_columns.size()
	var vertices: = PackedVector3Array(); var uv: = PackedVector2Array(); var colors: = PackedColorArray(); var inds: = PackedInt32Array()
	for z in grid_rows:
		for o in grid_columns:
			var x: float = _grid_x(z, o)
			grid_x_values.append(x)
			var v: = Vector3(x, _ground(x, z), z)
			vertices.append(v);grid_height_values.append(v.y);uv.append(Vector2(x, z) * 0.23);colors.append(_color(v))
	for j in range(grid_rows.size() - 1):
		for i in range(count - 1):
			var a: int = j * count + i; var b: int = a + 1; var d: int = a + count; var c: int = d + 1
			inds.append_array(PackedInt32Array([a, c, b, a, d, c]))
	terrain_mesh = _indexed_ground(vertices, uv, colors, inds, true)
	terrain_mesh.name = "PlayableSquareTerrain_800x800"
	set_terrain_partitioned(true)

func set_terrain_partitioned(on:bool)->void:
	if not is_instance_valid(terrain_render_sectors):return
	terrain_mesh.visible=not on
	terrain_render_sectors.visible=on

func _rect_ground(bounds: Vector4, step: float, far: bool) -> MeshInstance3D:
	var rows: int = ceili((bounds.w - bounds.z) / step); var cols: int = ceili((bounds.y - bounds.x) / step)
	var verts: = PackedVector3Array(); var uv: = PackedVector2Array(); var colors: = PackedColorArray(); var inds: = PackedInt32Array()
	for j in range(rows + 1):
		var z: float = lerpf(bounds.w, bounds.z, float(j) / float(rows))
		for i in range(cols + 1):
			var x: float = lerpf(bounds.x, bounds.y, float(i) / float(cols))
			var v: = Vector3(x, _ground(x, z), z)
			verts.append(v);uv.append(Vector2(x, z) * 0.23);colors.append(_color(v))
	var count: int = cols + 1
	for j in range(rows):
		for i in range(cols):
			var a: int = j * count + i; var b: int = a + 1; var d: int = a + count; var c: int = d + 1
			inds.append_array(PackedInt32Array([a, c, b, a, d, c]))
	return _indexed_ground(verts, uv, colors, inds, false)

func _indexed_ground(verts: PackedVector3Array, uvs: PackedVector2Array, colors: PackedColorArray, indices: PackedInt32Array, physical: bool) -> MeshInstance3D:
	var normals: = PackedVector3Array();normals.resize(verts.size())
	for j in range(0, indices.size(), 3):
		var ia: int = indices[j]; var ib: int = indices[j + 1]; var ic: int = indices[j + 2]
		var n: Vector3 = (verts[ic] - verts[ia]).cross(verts[ib] - verts[ia])
		normals[ia] += n;normals[ib] += n;normals[ic] += n
	for j in range(normals.size()): normals[j] = normals[j].normalized()
	var arrays: Array = [];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts;arrays[Mesh.ARRAY_NORMAL] = normals;arrays[Mesh.ARRAY_TEX_UV] = uvs;arrays[Mesh.ARRAY_COLOR] = colors;arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: = ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node: = MeshInstance3D.new();node.mesh = mesh;node.material_override = terrain_material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if physical else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	if physical:terrain_render_sectors=preload("res://world/terrain_partition_v41.gd").build(node,grid_rows,grid_columns,self,arrays)
	return node

func _ground(x: float, z: float, back: bool = false) -> float:
	var y: float = realm.original_height(x, z)
	if back and z > Z_START:
		var t: float = smoothstep(Z_START, 173.0, z)
		y += t * (3.0 + 5.4 * sin(z * 0.055 + x * 0.047) + 4.7 * cos(x * 0.085 - z * 0.021) + 0.08 * absf(x))
	return y - 0.04

func _vertex(z: float, off: float, back: bool = false) -> Vector3:
	var x: float = realm.path_x(z) + off
	return Vector3(x, _ground(x, z, back), z)

func _color(v: Vector3) -> Color:
	var d: float = absf(v.x - realm.path_x(v.z))
	var a: float = realm.original_height(v.x - 1.0, v.z)
	var b: float = realm.original_height(v.x + 1.0, v.z)
	var steep: float = absf(a - b) * 0.5
	var rock: float = clampf(smoothstep(0.18, 0.94, steep) + smoothstep(52.0, 112.0, d) * 0.64 + realm._cliff_weight(v.z) * smoothstep(2.8, 7.2, d) * 0.55, 0.0, 1.0)
	var moss: float = 0.5 + 0.36 * sin(v.x * 0.18 + v.z * 0.17) * cos(v.z * 0.13 - v.x * 0.11)
	var road: float = (1.0 - smoothstep(2.15, 3.05, d)) * 0.83 if v.z >= -208.0 and v.z <= 280.0 else 0.0
	var storm: float = smoothstep(147.0, 156.0, - v.z) * (1.0 - smoothstep(250.0, 270.0, - v.z))
	var drop: float = clampf((realm.road_y(v.z) - v.y) / 32.0, 0.0, 1.0) * storm * (1.0 - smoothstep(38.0, 53.0, d))
	rock = maxf(rock, storm * smoothstep(2.0, 8.0, d) * smoothstep(0.15, 4.0, realm.road_y(v.z) - v.y) * 0.98)
	return Color(rock, moss, road, 1.0 - drop * 0.82)

func _grid_strip(z0: float, z1: float, offsets: PackedFloat32Array, step: float, physical: bool, back: bool = false) -> MeshInstance3D:
	var rows: int = ceili((z0 - z1) / step)
	var count: int = offsets.size()

	var verts: = PackedVector3Array()
	var uvs: = PackedVector2Array()
	var colors: = PackedColorArray()
	var indices: = PackedInt32Array()
	for j in range(rows + 1):
		var z: float = lerpf(z0, z1, float(j) / float(rows))
		for o in offsets:
			var v: = _vertex(z, o, back)
			verts.append(v)
			uvs.append(Vector2(v.x, v.z) * 0.23)
			colors.append(_color(v))
	for j in range(rows):
		for i in range(count - 1):
			var a: int = j * count + i
			var b: int = a + 1
			var d: int = a + count
			var c: int = d + 1
			indices.append_array(PackedInt32Array([a, c, b, a, d, c]))
	var normals: = PackedVector3Array()
	normals.resize(verts.size())
	for j in range(0, indices.size(), 3):
		var ia: int = indices[j]
		var ib: int = indices[j + 1]
		var ic: int = indices[j + 2]
		var n: Vector3 = (verts[ic] - verts[ia]).cross(verts[ib] - verts[ia])
		normals[ia] += n
		normals[ib] += n
		normals[ic] += n
	for j in range(normals.size()): normals[j] = normals[j].normalized()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var n: = MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = terrain_material
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if physical else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n

func mesh_height(x: float, z: float) -> float:
	if grid_rows.size() < 2: return _ground(x, z)
	if absf(x) > 400.0 or absf(z) > 400.0: return _ground(x, z)
	var lo: int = 0; var hi: int = grid_rows.size() - 1
	while hi - lo > 1:
		var mid: int = (lo + hi) / 2
		if grid_rows[mid] >= z: lo = mid
		else: hi = mid
	var j: int = clampi(lo, 0, grid_rows.size() - 2)
	var za: float = grid_rows[j]; var zb: float = grid_rows[j + 1]
	var t: float = clampf((za - z) / (za - zb), 0.0, 1.0)
	var count:int=grid_columns.size()
	var row_a:int=j*count
	var row_b:int=row_a+count
	var cached:bool=grid_x_values.size()==grid_rows.size()*count
	lo = 0;hi = count - 1
	while hi - lo > 1:
		var mid: int = (lo + hi) / 2
		var mx: float = lerpf(grid_x_values[row_a+mid],grid_x_values[row_b+mid],t) if cached else lerpf(_grid_x(za, grid_columns[mid]), _grid_x(zb, grid_columns[mid]), t)
		if mx <= x: lo = mid
		else: hi = mid
	var i: int = clampi(lo, 0, grid_columns.size() - 2)
	var x0: float = grid_x_values[row_a+i] if cached else _grid_x(za, grid_columns[i]); var x1: float = grid_x_values[row_a+i+1] if cached else _grid_x(za, grid_columns[i + 1])
	var x2: float = grid_x_values[row_b+i+1] if cached else _grid_x(zb, grid_columns[i + 1]); var x3: float = grid_x_values[row_b+i] if cached else _grid_x(zb, grid_columns[i])
	var lower: float = lerpf(x0, x3, t); var upper: float = lerpf(x1, x2, t)
	var u: float = clampf((x - lower) / maxf(0.001, upper - lower), 0.0, 1.0)
	var a: float = grid_height_values[j * count + i]; var b: float = grid_height_values[j * count + i + 1]; var c: float = grid_height_values[(j + 1) * count + i + 1]; var d: float = grid_height_values[(j + 1) * count + i]
	if t <= u: return a * (1.0 - u) + b * (u - t) + c * t
	return a * (1.0 - t) + d * (t - u) + c * u

func _exact_ribbon_height(x: float, z: float) -> float:


	var lo: int = 0; var hi: int = grid_rows.size() - 1
	while hi - lo > 1:
		var mid: int = (lo + hi) / 2
		if grid_rows[mid] >= z: lo = mid
		else: hi = mid
	var row: int = clampi(lo, 0, grid_rows.size() - 2)
	var za: float = grid_rows[row]; var zb: float = grid_rows[row + 1]
	var t: float = clampf((za - z) / (za - zb), 0.0, 1.0)
	var count:int=grid_columns.size()
	var row_a:int=row*count
	var row_b:int=row_a+count
	var cached:bool=grid_x_values.size()==grid_rows.size()*count
	lo = 0;hi = count - 1
	while hi - lo > 1:
		var mid: int = (lo + hi) / 2
		var mx: float = lerpf(grid_x_values[row_a+mid],grid_x_values[row_b+mid],t) if cached else lerpf(_grid_x(za, grid_columns[mid]), _grid_x(zb, grid_columns[mid]), t)
		if mx <= x: lo = mid
		else: hi = mid
	var i: int = clampi(lo, 0, grid_columns.size() - 2)
	var x0: float = grid_x_values[row_a+i] if cached else _grid_x(za, grid_columns[i]); var x1: float = grid_x_values[row_a+i+1] if cached else _grid_x(za, grid_columns[i + 1])
	var x2: float = grid_x_values[row_b+i+1] if cached else _grid_x(zb, grid_columns[i + 1]); var x3: float = grid_x_values[row_b+i] if cached else _grid_x(zb, grid_columns[i])
	var diag: float = lerpf(x0, x2, t)
	var a: float = grid_height_values[row * count + i]; var b: float = grid_height_values[row * count + i + 1]
	var c: float = grid_height_values[(row + 1) * count + i + 1]; var d: float = grid_height_values[(row + 1) * count + i]
	if x >= diag:
		var wb: float = clampf((x - diag) / maxf(0.001, x1 - x0), 0.0, 1.0 - t)
		return a * (1.0 - t - wb) + b * wb + c * t
	var wd: float = clampf((diag - x) / maxf(0.001, x2 - x3), 0.0, t)
	return a * (1.0 - t) + c * (t - wd) + d * wd

func branch_offset(cfg: Dictionary, z: float) -> float:
	var t: float = clampf((cfg.z0 - z) / (cfg.z0 - cfg.z1), 0.0, 1.0)
	var enter_f: float = 0.1 if cfg.stone else 0.19
	var exit_f: float = 0.88 if cfg.stone else 0.77
	var bend: float = smoothstep(0.0, enter_f, t) * (1.0 - smoothstep(exit_f, 1.0, t))
	var wobble: float = 1.55 * sin(t * TAU + cfg.side * 0.8) * bend
	return cfg.side * (cfg.reach * bend + wobble)

func _near_branch(x: float, z: float, padding: float = 2.1) -> bool:
	for c in BRANCHES:
		if z <= c.z0 and z >= c.z1:
			var bx: float = realm.path_x(z) + branch_offset(c, z)
			if absf(x - bx) < padding: return true
	return false

func _make_branch(cfg: Dictionary) -> void :
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: int = ceili((cfg.z0 - cfg.z1) / 0.72)
	var poly: = PackedVector2Array()
	for i in range(rows + 1):
		var z: float = lerpf(cfg.z0, cfg.z1, float(i) / float(rows))
		poly.append(Vector2(realm.path_x(z) + branch_offset(cfg, z), z))
	_record_path(poly)
	var width: float = 1.02 if cfg.stone else 0.94
	for i in range(rows):
		var z0: float = lerpf(cfg.z0, cfg.z1, float(i) / float(rows))
		var z1: float = lerpf(cfg.z0, cfg.z1, float(i + 1) / float(rows))
		var dx0: float = realm.path_x(z0) + branch_offset(cfg, z0)
		var dx1: float = realm.path_x(z1) + branch_offset(cfg, z1)

		for j in range(4):
			var s0: float = - width + 2.0 * width * float(j) / 4.0
			var s1: float = - width + 2.0 * width * float(j + 1) / 4.0
			var x0: float = dx0 + s0
			var x1: float = dx0 + s1
			var x2: float = dx1 + s1
			var x3: float = dx1 + s0
			var a: = Vector3(x0, (_exact_ribbon_height(x0, z0) if cfg.stone else mesh_height(x0, z0)) + 0.035, z0)
			var b: = Vector3(x1, (_exact_ribbon_height(x1, z0) if cfg.stone else mesh_height(x1, z0)) + 0.035, z0)
			var c: = Vector3(x2, (_exact_ribbon_height(x2, z1) if cfg.stone else mesh_height(x2, z1)) + 0.035, z1)
			var d: = Vector3(x3, (_exact_ribbon_height(x3, z1) if cfg.stone else mesh_height(x3, z1)) + 0.035, z1)
			for v in [a, c, b, a, d, c]:
				var edge: float = 1.0 - smoothstep(0.64, 1.0, absf((v.x - (dx0 if absf(v.z - z0) < 0.01 else dx1)) / width))
				st.set_color(Color(0.72 + edge * 0.28, 0.72 + edge * 0.28, 0.74 + edge * 0.26, 1.0 if cfg.stone else edge))
				st.set_uv(Vector2(v.x, v.z) * 0.3)
				st.add_vertex(v)
	st.index();st.generate_normals()
	var n: = MeshInstance3D.new()
	n.name = "VillageCobbleLoop" if cfg.stone else "ForestDirtTrail"
	n.mesh = st.commit()
	n.material_override = plaza_stone_material if cfg.stone else earth_path
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n);branch_meshes.append(n)

func _make_cobble_underlay(z0: float, z1: float, gothic: bool = false, plaza: bool = false) -> void :


	var st: = SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: int = ceili((z0 - z1) / (0.29 if gothic else 0.48))
	for i in range(rows):
		var za: float = lerpf(z0, z1, float(i) / float(rows))
		var zb: float = lerpf(z0, z1, float(i + 1) / float(rows))
		var wa: float = realm.pavement_half(za) * realm.tangent_factor(za)
		var wb: float = realm.pavement_half(zb) * realm.tangent_factor(zb)
		var xa: float = realm.path_x(za)
		var xb: float = realm.path_x(zb)
		var strips: int = 24 if gothic else 14
		for j in range(strips):
			var a0: float = -1.0 + 2.0 * float(j) / strips
			var a1: float = -1.0 + 2.0 * float(j + 1) / strips
			var x1: float = xa + wa * a0
			var x2: float = xa + wa * a1
			var x3: float = xb + wb * a1
			var x4: float = xb + wb * a0
			var lift: float = 0.022 if gothic else 0.038
			var p: = Vector3(x1, (_exact_ribbon_height(x1, za) if gothic or plaza else mesh_height(x1, za)) + lift, za)
			var q: = Vector3(x2, (_exact_ribbon_height(x2, za) if gothic or plaza else mesh_height(x2, za)) + lift, za)
			var r: = Vector3(x3, (_exact_ribbon_height(x3, zb) if gothic or plaza else mesh_height(x3, zb)) + lift, zb)
			var v: = Vector3(x4, (_exact_ribbon_height(x4, zb) if gothic or plaza else mesh_height(x4, zb)) + lift, zb)
			for vertex in [p, r, q, p, v, r]:
				st.set_uv(Vector2(vertex.x, vertex.z) * (0.52 if gothic else 0.34))
				var edge: float = absf(vertex.x - realm.path_x(vertex.z)) / maxf(0.1, realm.pavement_half(vertex.z) * realm.tangent_factor(vertex.z))
				st.set_color(Color(edge, 1, 1, 1) if gothic else Color.WHITE)
				st.add_vertex(vertex)
	st.index();st.generate_normals()
	var ground: = MeshInstance3D.new()
	ground.name = "StormAscentDarkMortar" if gothic else ("ThornwickContinuousMatteCobblestone" if plaza else "VisualOnlyContinuousCobbleUnderlay")
	ground.mesh = st.commit()
	ground.material_override = ascent_mortar if gothic else (plaza_stone_material if plaza else stone_path)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground);cobble_underlays.append(ground)
	if gothic: _make_galaxy_tiles(z0, z1)

func _tile_point(z: float, u: float, lift: float) -> Vector3:
	var x: float = realm.path_x(z) + realm.pavement_half(z) * realm.tangent_factor(z) * u
	return Vector3(x, _exact_ribbon_height(x, z) + lift, z)

func _make_galaxy_tiles(z0: float, z1: float) -> void :


	var st: = SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: int = ceili((z0 - z1) / 0.86)
	var count: = 0
	for i in range(rows):
		var a: float = lerpf(z0, z1, float(i) / rows) - 0.026
		var b: float = lerpf(z0, z1, float(i + 1) / rows) + 0.026
		var width: float = realm.pavement_half((a + b) * 0.5) * realm.tangent_factor((a + b) * 0.5) * 2.0
		var cols: int = maxi(3, ceili(width / 0.92))
		for j in range(cols):
			# Offset every other row's joints, with hand-hewn width variation.
			# Both shared interior boundaries use the same deterministic
			# value; physical road ribbon and exact edge remain untouched.
			var shift0:float=(.18 if i%2==0 else -.18)+.075*sin(float(i)*2.31+float(j)*4.17) if j>0 else 0.
			var shift1:float=(.18 if i%2==0 else -.18)+.075*sin(float(i)*2.31+float(j+1)*4.17) if j+1<cols else 0.
			var u0: float = -1.0 + 2.0 * (float(j)+shift0) / cols + 0.052 / cols
			var u1: float = -1.0 + 2.0 * (float(j+1)+shift1) / cols - 0.052 / cols
			var shade: float = 0.7 + 0.29 * fposmod(sin(float(i * 37 + j * 19) * 12.9898) * 43758.5453, 1.0)
			var p: = [_tile_point(a, u0, 0.048), _tile_point(a, u1, 0.048), _tile_point(b, u1, 0.048), _tile_point(b, u0, 0.048)]
			var uv: = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
			for k in [0, 2, 1, 0, 3, 2]:
				st.set_color(Color(shade, 1.0, 1.0, 1));st.set_uv(uv[k]);st.add_vertex(p[k])

			for k in range(4):
				var m: int = (k + 1) % 4
				for v in [p[k], p[m], p[m] - Vector3.UP * 0.023, p[k], p[m] - Vector3.UP * 0.023, p[k] - Vector3.UP * 0.023]:
					st.set_color(Color(shade * 0.51, 0.25, 1.0, 1));st.set_uv(Vector2(0.48, 0.48));st.add_vertex(v)
			count += 1
	st.index();st.generate_normals()
	var slabs: = MeshInstance3D.new();slabs.name = "IndividualGalaxyObsidianSlabs";slabs.mesh = st.commit();slabs.material_override = ascent_road_material;slabs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;slabs.set_meta("tile_count", count);add_child(slabs);cobble_underlays.append(slabs);ascent_tile_count += count

func _stream(z0: float, z1: float, side: float) -> void :

	var st: = SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count: int = ceili((z0 - z1) / 1.4)
	for i in range(count):
		var za: float = lerpf(z0, z1, float(i) / float(count))
		var zb: float = lerpf(z0, z1, float(i + 1) / float(count))
		var xa: float = realm.path_x(za) + side * (30.5 + 2.0 * sin(za * 0.11))
		var xb: float = realm.path_x(zb) + side * (30.5 + 2.0 * sin(zb * 0.11))
		var wa: float = 1.24 + 0.26 * sin(za * 0.23)
		var wb: float = 1.24 + 0.26 * sin(zb * 0.23)
		var ya: float = mesh_height(xa, za) + 0.23
		var yb: float = mesh_height(xb, zb) + 0.23
		for v in [Vector3(xa - wa, ya, za), Vector3(xb + wb, yb, zb), Vector3(xa + wa, ya, za), Vector3(xa - wa, ya, za), Vector3(xb - wb, yb, zb), Vector3(xb + wb, yb, zb)]:
			st.set_uv(Vector2(v.x * 0.1, v.z * 0.065));st.add_vertex(v)
	st.index();st.generate_normals()
	var n: = MeshInstance3D.new()
	n.mesh = st.commit();n.material_override = realm.water_material(false);n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n);stream_meshes.append(n)

func _multi(mesh: Mesh, material: Material, trans: Array[Transform3D], tag: String, center: Vector3, tier: int, far_mesh:Mesh=null) -> void :
	if trans.is_empty(): return
	var mm: = MultiMesh.new();mm.transform_format = MultiMesh.TRANSFORM_3D;mm.mesh = mesh;mm.instance_count = trans.size()
	for i in range(trans.size()): mm.set_instance_transform(i, trans[i])
	var n: = MultiMeshInstance3D.new()
	n.name = tag;n.multimesh = mm;n.material_override = material;n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n);groups.append({"node": n, "center": center, "count": trans.size(), "tier": tier,"tree_near":mesh if far_mesh!=null else null,"tree_far":far_mesh,"canopy":material==tree_leaf_material})

func _forest_patch(z0: float, z1: float, side: float, near_min: float, near_max: float, count: int, tier: int) -> void :
	var transforms: Array[Transform3D] = []
	var sum: = Vector3.ZERO
	for i in range(count):
		var z: float = rand.randf_range(z1, z0)
		var d: float = rand.randf_range(near_min, near_max)
		var x: float = realm.path_x(z) + side * d
		if _near_branch(x, z, 2.4) or _on_trail(x, z) or realm.is_lord_arena_pad(x, z) or realm.is_hamlet_pad(x, z): continue
		if z < -48 and z > -74 and d < 38.0: continue

		if d < 12.8 and z < -76.0 and z > -107.0: continue
		var p: = Vector3(x, mesh_height(x, z), z)
		var s: float = rand.randf_range(0.71, 1.25) if tier == 0 else rand.randf_range(0.92, 1.61)
		var basis: = Basis(Vector3.UP, rand.randf_range( - PI, PI)).scaled(Vector3(s, rand.randf_range(1.15, 1.8) * s, s))
		transforms.append(Transform3D(basis, p));sum += p
		if tier == 0 and d < realm.exploration_limit(z) - 0.6:
			if realm.legal_position(p): realm.register_obstacle(Vector3(p.x, p.z, 0.63 * s))
	if transforms.is_empty(): return
	var center: Vector3 = sum / float(transforms.size())
	var model: Array = tree_templates[roundi(rand.randf_range(0, tree_templates.size() - 1))]
	_multi(model[0], bark_material, transforms, "GnarledTrunks", center, tier,model[2])
	_multi(model[1], tree_leaf_material, transforms, "DarkCanopy", center, tier,model[3])

func _grass_tuft_mesh()->ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(7):
		var a:float=float(j)*2.39996
		var direction:=Vector3(cos(a),0,sin(a))
		var across:=Vector3(-direction.z,0,direction.x)
		var base:Vector3=direction*(.025+.015*float(j%3))
		var h:float=.12+.035*float(j%4)
		var w:float=.016+.004*float(j%3)
		var mid:Vector3=base+direction*.055+Vector3.UP*h*.62
		var tip:Vector3=base+direction*.112+Vector3.UP*h
		var points:Array[Vector3]=[base-across*w,base+across*w,mid+across*w*.5,base-across*w,mid+across*w*.5,mid-across*w*.5,mid-across*w*.5,mid+across*w*.5,tip]
		for k in range(points.size()):
			var v:=points[k]
			st.set_color(Color(.21,.27,.095).lerp(Color(.46,.50,.22),v.y/maxf(h,.01)))
			st.set_uv(Vector2(.5+v.x,v.y/h));st.add_vertex(v)
	st.generate_normals();return st.commit()

func _route_grass_detail()->void:
	# Independent RNG: adding fine visual foliage cannot perturb the
	# existing placements/collision, navigation or landscape seed.
	var rng:=RandomNumberGenerator.new();rng.seed=220708
	var tuft:=_grass_tuft_mesh()
	grass_material=_mat("",Color(.78,.83,.66))
	grass_material.vertex_color_use_as_albedo=true
	grass_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	for mid in [12.0,2.0,-8.0,-18.0,-28.0,-37.0,-83.0,-92.0,-101.0,-109.0]:
		var transforms:Array[Transform3D]=[]
		for j in range(86):
			var z:float=mid+rng.randf_range(-4.7,4.7)
			var side:float=-1.0 if j%2==0 else 1.0
			var edge:float=maxf(realm.pavement_half(z),realm.plaza_pavement_half(z))
			var x:float=realm.path_x(z)+side*(edge+rng.randf_range(.70,3.0))
			var y:float=mesh_height(x,z)
			if _near_branch(x,z,.55) or realm.ravine_water_contains(x,z) or realm.lake_water_contains(x,z):continue
			if not realm.legal_position(Vector3(x,y,z)):continue
			var scale:float=rng.randf_range(.70,1.58)
			transforms.append(Transform3D(Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3.ONE*scale),Vector3(x,y+.012,z)))
		_multi(tuft,grass_material,transforms,"ClusteredPathsideGrass",Vector3(realm.path_x(mid),0,mid),3)

func _lair_ground_detail()->void:
	# Layer modest organic foliage around the existing grove, not the
	# fight lane, arena pads, water, walls or walking path.
	var Detail=preload("res://world/ground_detail_v24.gd")
	var rng:=RandomNumberGenerator.new();rng.seed=240220
	var grass:=Detail.grass();var fern:=Detail.fern();var mat:=Detail.foliage_material()
	for mid in [-82.,-91.,-100.,-108.]:
		var grasses:Array[Transform3D]=[];var ferns:Array[Transform3D]=[]
		for side in [-1.,1.]:
			for cluster in range(8):
				var z:float=mid+rng.randf_range(-4.,4.)
				var edge:float=maxf(realm.pavement_half(z),realm.plaza_pavement_half(z))
				var x:float=realm.path_x(z)+side*(edge+rng.randf_range(3.,13.))
				for j in range(5):
					var px:float=x+rng.randf_range(-1.5,1.5);var pz:float=z+rng.randf_range(-1.5,1.5)
					var y:float=mesh_height(px,pz)
					if _near_branch(px,pz,.65) or _on_trail(px,pz) or realm.is_lord_arena_pad(px,pz) or realm.is_hamlet_pad(px,pz) or realm.ravine_water_contains(px,pz) or realm.lake_water_contains(px,pz):continue
					if not realm.legal_position(Vector3(px,y,pz)):continue
					var scale:float=rng.randf_range(.72,1.5)
					var tr:=Transform3D(Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3.ONE*scale),Vector3(px,y-.014,pz))
					if j==0:ferns.append(tr)
					else:grasses.append(tr)
		_multi(grass,mat,grasses,"LairGrassClusters",Vector3(realm.path_x(mid),0,mid),3)
		_multi(fern,mat,ferns,"LairFernClusters",Vector3(realm.path_x(mid),0,mid),3)

func _dragon_grove_ground_detail()->void:
	# The lair approach rings were unusually empty in actual engine footage.
	# Seed clusters outside the level cave and fight pads, split into small
	# view-distance batches so the central forest has no global grass draw.
	var Detail=preload("res://world/ground_detail_v24.gd")
	var grass:=Detail.grass();var fern:=Detail.fern();var mat:=Detail.foliage_material()
	var rng:=RandomNumberGenerator.new();rng.seed=240223
	for center:Vector2 in realm.LAIR_PADS:
		for sector in range(12):
			var angle:float=TAU*sector/12.
			var center_at:Vector2=center+Vector2(cos(angle),sin(angle))*77.
			var grasses:Array[Transform3D]=[];var ferns:Array[Transform3D]=[]
			for cluster in range(38):
				var a:float=angle+rng.randf_range(-.19,.19)
				var loc:Vector2=center+Vector2(cos(a),sin(a))*rng.randf_range(61.,93.)
				for j in range(5):
					var px:float=loc.x+rng.randf_range(-1.8,1.8);var pz:float=loc.y+rng.randf_range(-1.8,1.8)
					if absf(px)>389. or absf(pz)>389. or _on_trail(px,pz) or realm.is_hamlet_pad(px,pz) or realm.is_lord_arena_pad(px,pz) or realm.ravine_water_contains(px,pz) or realm.lake_water_contains(px,pz):continue
					var y:float=mesh_height(px,pz)
					if not realm.legal_position(Vector3(px,y,pz)):continue
					var scale:float=rng.randf_range(.82,1.52) if j>0 else rng.randf_range(1.2,2.0)
					var tr:=Transform3D(Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3.ONE*scale),Vector3(px,y-.012,pz))
					if j==0:ferns.append(tr)
					else:grasses.append(tr)
			_multi(grass,mat,grasses,"DragonGroveGrasses",Vector3(center_at.x,0,center_at.y),3)
			_multi(fern,mat,ferns,"DragonGroveFerns",Vector3(center_at.x,0,center_at.y),3)

func _mushroom_patch(z0: float, z1: float, side: float) -> void :
	var caps: Array[Transform3D] = []; var stems: Array[Transform3D] = []; var sum: = Vector3.ZERO
	for i in range(32):
		var z: float = rand.randf_range(z1, z0); var x: float = realm.path_x(z) + side * rand.randf_range(8.5, 23.5)
		if _near_branch(x, z, 1.45): continue
		var p: = Vector3(x, mesh_height(x, z), z); var s: float = rand.randf_range(0.48, 1.16)
		# Match the old .78m by .815m envelope: the organic shared
		# mesh is ~1.58m by 1.62m and is rooted at terrain height.
		var basis: = Basis.IDENTITY.scaled(Vector3.ONE * s * 0.5)
		stems.append(Transform3D(basis, p))
		caps.append(Transform3D(basis, p));sum += p
	if caps.is_empty(): return
	var c: = sum / float(caps.size())
	_multi(low_stem_mesh, low_stem, stems, "MossvaleMushroomStems", c, 0)
	_multi(low_cap_mesh, low_cap, caps, "MossvaleMushroomCaps", c, 0)

func _fern_mesh() -> ArrayMesh:
	var st: = SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(8):
		var a: float = float(i) * TAU / 8.0
		var forward: = Vector3(cos(a), 0, sin(a))
		var across: = Vector3( - sin(a), 0, cos(a))
		for j in range(5):
			var u: float = float(j) / 5.0
			var v: float = float(j + 1) / 5.0
			var p: Vector3 = forward * (u * 0.72) + Vector3(0, 0.12 + sin(u * PI * 0.87) * 0.48, 0)
			var q: Vector3 = forward * (v * 0.72) + Vector3(0, 0.12 + sin(v * PI * 0.87) * 0.48, 0)
			var w: float = 0.13 * (1.0 - u * 0.9)
			for side in [-1.0, 1.0]:
				var tip: Vector3 = p + forward * 0.13 + across * side * w + Vector3.UP * 0.04
				for vert in [p, tip, q]:
					st.set_uv(Vector2(vert.x, vert.z) * 1.8)
					st.add_vertex(vert)
	st.index();st.generate_normals();return st.commit()

func _undergrowth(z0: float, z1: float, side: float) -> void :
	var ferns: Array[Transform3D] = []; var rocks: Array[Transform3D] = []; var sum: = Vector3.ZERO
	for i in range(35):
		var z: float = rand.randf_range(z1, z0)
		var x: float = realm.path_x(z) + side * rand.randf_range(11.0, 25.0)
		if _near_branch(x, z, 1.2): continue
		var p: = Vector3(x, mesh_height(x, z), z)
		var s: float = rand.randf_range(0.58, 1.3)
		var b: = Basis(Vector3.UP, rand.randf_range( - PI, PI)).scaled(Vector3.ONE * s)
		ferns.append(Transform3D(b, p));sum += p
		if i % 4 == 0:
			var q: = p + Vector3(side * 0.42, 0.07, 0.34)
			rocks.append(Transform3D(Basis(Vector3.UP, float(i)).scaled(Vector3(0.52, 0.32, 0.38) * s), q))
	if ferns.is_empty(): return
	var c: = sum / float(ferns.size())
	_multi(_fern_mesh(), leaf_material, ferns, "LowMossFerns", c, 0)
	var rock: = SphereMesh.new();rock.radius = 1.0;rock.height = 2.0;rock.radial_segments = 7;rock.rings = 3
	_multi(rock, stone_material, rocks, "WeatheredLooseRocks", c, 0)
	# Small bounded authored route clusters, not distant decorative scatter.
	# A compound body shares the same low-poly rock geometry, baked at each instance.
	if not rocks.is_empty():
		var body:=StaticBody3D.new();body.name="WeatheredRockSolids";add_child(body)
		var faces:=PackedVector3Array();var local_faces:PackedVector3Array=rock.get_faces()
		for tr in rocks:
			for v in local_faces:faces.append(tr*v)
		preload("res://world/traversal_surfaces_v19.gd").set_faces_shape(body,faces,"route_rock")

func _ruin(z: float, side: float) -> void :

	var x: float = realm.path_x(z) + side * 21.7
	var root: = Node3D.new();root.position = Vector3(x, mesh_height(x, z), z);add_child(root)
	var st: = SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var brick: = BoxMesh.new();brick.size = Vector3(0.79, 0.44, 0.75)
	for ix in range(4):
		for j in range(2 + (ix % 3)):
			var p: = Vector3(float(ix - 2) * 0.78, 0.2 + float(j) * 0.43, 0.1 * sin(float(ix + j)))
			st.append_from(brick, 0, Transform3D(Basis(Vector3.UP, rand.randf_range(-0.09, 0.09)), p))
	for side_local in [-1.0, 1.0]:
		for j in range(4 if side_local > 0.0 else 5):
			st.append_from(brick, 0, Transform3D(Basis(Vector3.UP, rand.randf_range(-0.08, 0.08)), Vector3(side_local * 2.1, 0.2 + float(j) * 0.43, -0.55)))
	for i in range(6):
		st.append_from(brick, 0, Transform3D(Basis.from_euler(Vector3(0, rand.randf_range( - PI, PI), rand.randf_range(-0.45, 0.45))).scaled(Vector3.ONE * 0.57), Vector3(rand.randf_range(-2.8, 2.8), 0.14, rand.randf_range(0.4, 2.2))))
	var m: = MeshInstance3D.new();m.mesh = st.commit();m.material_override = stone_material;root.add_child(m)
	for sx in [-2.1, 0.0, 2.1]:
		var p: Vector3 = root.position + Vector3(sx, 0, 0)
		if realm.legal_position(p): realm.register_obstacle(Vector3(p.x, p.z, 0.8))
	groups.append({"node": root, "center": root.position, "count": 1, "tier": 0})

func _record_path(poly: PackedVector2Array) -> void :
	path_polylines.append(poly)
	for p in poly:
		var cell: = Vector2i(floori(p.x / 5.0), floori(p.y / 5.0))
		for dx in range(-1, 2):
			for dz in range(-1, 2): trail_cells[cell + Vector2i(dx, dz)] = true

func map_paths() -> Array:
	return path_polylines.duplicate(true)

func _on_trail(x: float, z: float) -> bool:
	return trail_cells.has(Vector2i(floori(x / 5.0), floori(z / 5.0)))

func _curve_points(control: Array[Vector2]) -> PackedVector2Array:

	var result: = PackedVector2Array()
	for i in range(control.size() - 1):
		var a: Vector2 = control[maxi(0, i - 1)]
		var b: Vector2 = control[i]
		var c: Vector2 = control[i + 1]
		var d: Vector2 = control[mini(control.size() - 1, i + 2)]
		var rows: int = maxi(2, ceili(b.distance_to(c) / 2.2))
		for j in range(rows):
			var t: float = float(j) / float(rows)
			var p: Vector2 = 0.5 * ((2.0 * b) + ( - a + c) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + ( - a + 3.0 * b - 3.0 * c + d) * t * t * t)
			result.append(p)
	result.append(control[-1]);return result

func _poly_trail(points: PackedVector2Array, half_width: float, stone: bool = false, conform: bool = false) -> void :
	if points.size() < 2: return
	_record_path(points)
	if conform:


		var fine: = PackedVector2Array()
		for i in range(points.size() - 1):
			var n: int = maxi(1, ceili(points[i].distance_to(points[i + 1]) / 0.25))
			for j in range(n): fine.append(points[i].lerp(points[i + 1], float(j) / float(n)))
		fine.append(points[-1]);points = fine
	var strips: int = 20 if conform else 4
	var step: float = 2.0 / float(strips)
	var lift: float = 0.055 if conform else 0.038
	var st: = SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(points.size() - 1):
		var a: Vector2 = points[i]; var b: Vector2 = points[i + 1]
		var da: Vector2 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var db: Vector2 = (points[mini(i + 2, points.size() - 1)] - points[i]).normalized()
		var na: = Vector2( - da.y, da.x); var nb: = Vector2( - db.y, db.x)
		for j in range(strips):
			var s0: float = (-1.0 + float(j) * step) * half_width
			var s1: float = (-1.0 + float(j + 1) * step) * half_width
			var p: = a + na * s0; var q: = a + na * s1; var r: = b + nb * s1; var v: = b + nb * s0
			var corners: Array[Vector2] = [p, r, q, p, v, r]
			var weights: Array[float] = [s0, s1, s1, s0, s0, s1]
			for k in range(6):
				var pos: Vector2 = corners[k]
				var alpha: float = 1.0 if stone else (1.0 - smoothstep(half_width * 0.62, half_width, absf(weights[k])))
				st.set_color(Color(0.8, 0.8, 0.78, alpha))
				st.set_uv(Vector2(pos.x, pos.y) * 0.27)
				var surface_y: float = _exact_ribbon_height(pos.x, pos.y) if conform else mesh_height(pos.x, pos.y)
				st.add_vertex(Vector3(pos.x, surface_y + lift, pos.y))
	st.index();st.generate_normals()
	var n: = MeshInstance3D.new();n.name = "ConnectedOuterTrail"
	n.mesh = st.commit();n.material_override = stone_path if stone else earth_path;n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n);outer_trail_meshes.append(n)

func _compact_controls() -> Array:
	var defs: Array = []
	defs.append([Vector2(realm.path_x(84), 84), Vector2(9, 126), Vector2(-17, 174), Vector2(22, 221), Vector2(5, 278)])
	defs.append([Vector2(5, 278), Vector2(115, 284), Vector2(247, 230), Vector2(306, 112), Vector2(267, -12), Vector2(289, -128), Vector2(220, -243), Vector2(102, -302), Vector2(90,-309), Vector2(76,-321), Vector2(50,-322), Vector2(20,-323), Vector2(-10,-323), Vector2(-40,-323), Vector2(-65,-320), Vector2(-75,-306), Vector2(-83,-304), Vector2(-94,-300), Vector2(-221, -248), Vector2(-294, -127), Vector2(-267, 2), Vector2(-301, 131), Vector2(-209, 248), Vector2(-95, 286), Vector2(5, 278)])
	for side in [-1.0, 1.0]:
		defs.append([Vector2(realm.path_x(-10) + side * 19, -10), Vector2(side * 49, 3), Vector2(side * 96, 18), Vector2(side * 166, -1), Vector2(side * 267, -12)])

		if side<0.:
			# The former west centerline intersected the Goblin Den's real
			# SolidLairRock near (-146,-109). The cave remains solid and
			# accessible via its existing spur; make a north-side bend.
			defs.append([Vector2(realm.path_x(-96)-22.,-96.),Vector2(-48,-94),Vector2(-91,-86),Vector2(-136,-96),Vector2(-150,-97),Vector2(-162,-102),Vector2(-172,-119),Vector2(-181,-139),Vector2(-289,-128)])
		else:
			defs.append([Vector2(realm.path_x(-96) + side * 22, -96), Vector2(side * 48, -94), Vector2(side * 91, -86), Vector2(side * 136, -96), Vector2(side * 181, -139), Vector2(side * 289, -128)])
		defs.append([Vector2(side * 23, 52), Vector2(side * 86, 92), Vector2(side * 155, 140), Vector2(side * 247, 230)])

	defs.append([Vector2(295, 154), Vector2(306, 150), Vector2(310, 145), Vector2(303, 145)])
	defs.append([Vector2(-301, 131), Vector2(-282, 128), Vector2(-263.5, 122)])
	defs.append([Vector2(-136, -96), Vector2(-140, -106), Vector2(-142, -116)])
	defs.append([Vector2(155, 140), Vector2(144, 151), Vector2(136.27, 161.94)])
	defs.append([Vector2(155, 140), Vector2(199, 138), Vector2(236, 148), Vector2(260, 168.5)])
	defs.append([Vector2(-155, 140), Vector2(-166, 117), Vector2(-172, 95)])
	defs.append([Vector2(9, 126), Vector2(-12, 116), Vector2(-25, 110), Vector2(-20, 119), Vector2(-19, 128), Vector2(-18, 137)])
	defs.append([Vector2(-48, -94), Vector2(-47, -106), Vector2(-49, -118)])
	defs.append([Vector2(5, 278), Vector2(18, 335), Vector2(0, 400)])
	defs.append([Vector2(267, -12), Vector2(335, 8), Vector2(400, 60)])
	defs.append([Vector2(102, -302), Vector2(48, -354), Vector2(-20, -400)])
	defs.append([Vector2(-267, 2), Vector2(-335, -22), Vector2(-400, -60)])
	# The railed castle descent ends at (-82,-298). The former outer
	# loop turned back across its solid side railing. A short actual
	# southern landing track joins the loop beyond the open rail end.
	defs.append([Vector2(-82,-298),Vector2(-83,-300),Vector2(-83,-302),Vector2(-83,-304)])
	return defs

func _prepare_outer_grade() -> void :


	grade_active = false;grade_cells.clear();prepared_outer_paths.clear()
	west_road_grade_points.clear();west_road_grade_heights.clear();west_road_grade_cells.clear()
	for control in _compact_controls():
		var typed: Array[Vector2] = []
		for p in control: typed.append(p)
		var path: = _curve_points(typed)
		prepared_outer_paths.append(path)
		var source: = PackedFloat32Array(); var target: = PackedFloat32Array()
		for p in path: source.append(realm.original_height(p.x, p.y))
		for i in range(path.size()):
			var sum: float = 0.0; var n: float = 0.0
			for j in range(maxi(0, i - 3), mini(path.size(), i + 4)):
				var w: float = 4.0 - float(absi(j - i));sum += source[j] * w;n += w
			target.append(sum / n)

		for i in range(1, path.size()):
			var rise: float = path[i].distance_to(path[i - 1]) * 0.45
			target[i] = clampf(target[i], target[i - 1] - rise, target[i - 1] + rise)
		for i in range(path.size() - 2, -1, -1):
			var rise: float = path[i].distance_to(path[i + 1]) * 0.45
			target[i] = clampf(target[i], target[i + 1] - rise, target[i + 1] + rise)
		# The western Deep Forest branch is the actual Warden access.
		# Retain its authored centerline and bounded grade profile rather
		# than averaging neighboring height deltas across this steep hillside.
		if path[0].distance_to(Vector2(realm.path_x(-96.)-22.,-96.))<.1:
			west_road_grade_points=path
			west_road_grade_heights=target
			for i in range(path.size()-1):
				var pa:Vector2=path[i];var pb:Vector2=path[i+1]
				var lo:=Vector2i(floori(minf(pa.x,pb.x)/10.),floori(minf(pa.y,pb.y)/10.))
				var hi:=Vector2i(floori(maxf(pa.x,pb.x)/10.),floori(maxf(pa.y,pb.y)/10.))
				for ix in range(lo.x,hi.x+1):
					for iz in range(lo.y,hi.y+1):
						var key:=Vector2i(ix,iz)
						if not west_road_grade_cells.has(key):west_road_grade_cells[key]=[]
						west_road_grade_cells[key].append(i)
		for i in range(path.size()):
			var p: Vector2 = path[i]
			var fade: float = smoothstep(0.0, 4.0, float(i)) * smoothstep(0.0, 4.0, float(path.size() - 1 - i))
			var cell: = Vector2i(floori(p.x / 10.0), floori(p.y / 10.0))
			if not grade_cells.has(cell): grade_cells[cell] = []
			grade_cells[cell].append({"p": p, "dy": target[i] - source[i], "fade": fade})
	grade_active = true

func lake_road_distance(x: float, z: float) -> float:


	var p: = Vector2(x, z)
	var best: = INF
	if grade_active:
		var cell: = Vector2i(floori(x / 10.0), floori(z / 10.0))
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				for g in grade_cells.get(cell + Vector2i(dx, dz), []): best = minf(best, p.distance_to(Vector2(g.p)))
	else:
		for line in prepared_outer_paths:
			for q in line:
				if absf(q.x - x) < 10.0 and absf(q.y - z) < 10.0: best = minf(best, p.distance_to(q))
	return best

func adjust_outer_height(x: float, z: float, base: float) -> float:
	if not grade_active: return base
	var d: float = absf(x - realm.path_x(z))
	if d < 12.0 or (z < -202.0 and absf(x - 8.772725) < 26.0): return base
	if z <= -112.0 and z >= -202.0 and d < 45.0: return base
	if z < -48.0 and z > -74.0 and d < 35.0: return base
	var pos: = Vector2(x, z); var cell: = Vector2i(floori(x / 10.0), floori(z / 10.0))
	var weighted: float = 0.0; var amount: float = 0.0; var strength: float = 0.0

	for dx in range(-2, 3):
		for dz in range(-2, 3):
			var key: = cell + Vector2i(dx, dz)
			if not grade_cells.has(key): continue
			for g in grade_cells[key]:
				var dist: float = pos.distance_to(g.p)
				if dist >= 16.0: continue
				var w: float = pow(1.0 - dist / 16.0, 3.0) * float(g.fade)
				weighted += float(g.dy) * w;amount += w
				strength = maxf(strength, (1.0 - smoothstep(5.0, 16.0, dist)) * float(g.fade))
	return base+weighted/amount*strength if amount>.0001 else base

# Apply the exact west profile after the base ravine/arena grading so a
# dry riverbank does not recreate the steep wall across the existing road.
# Restrict it to the actual road corridor, and never alter the river bed.
func finalize_west_road_grade(x:float,z:float,base:float)->float:
	if not grade_active or west_road_grade_cells.is_empty() or x>=-15. or x<-312. or z<-185. or z>-65.:return base
	# Preserve water bed itself, including shallow banks below river level.
	# Dry raised bank may lie inside the broad ravine ratio without being
	# submerged; retaining its old steep step makes the road one-way.
	var dry:float=smoothstep(realm.HELIAC_RIVER_LEVEL+.15,realm.HELIAC_RIVER_LEVEL+1.8,base)
	if dry<=.0:return base
	var pos:=Vector2(x,z);var cell:=Vector2i(floori(x/10.),floori(z/10.))
	var best:float=INF;var best_height:float=base;var best_index:float=0.
	for dx in range(-3,4):
		for dz in range(-3,4):
			for i in west_road_grade_cells.get(cell+Vector2i(dx,dz),[]):
				var a:Vector2=west_road_grade_points[i]
				var b:Vector2=west_road_grade_points[i+1]
				var ab:Vector2=b-a
				var t:float=clampf((pos-a).dot(ab)/maxf(.0001,ab.length_squared()),0.,1.)
				var dd:float=pos.distance_to(a+ab*t)
				if dd<best:
					best=dd;best_height=lerpf(west_road_grade_heights[i],west_road_grade_heights[i+1],t);best_index=float(i)+t
	if best>=20.:return base
	var fade:float=smoothstep(0.,4.,best_index)*smoothstep(0.,4.,float(west_road_grade_points.size()-1)-best_index)
	# Preserve the inner dragon lair pads away from the branch.
	var protection:float=1.
	for center in realm.LAIR_PADS:
		protection=minf(protection,smoothstep(25.,34.,pos.distance_to(center)))
	return lerpf(base,maxf(best_height,realm.HELIAC_RIVER_LEVEL+.35),(1.-smoothstep(9.,20.,best))*fade*dry*protection)


func _build_compact_paths() -> void :

	var main: = PackedVector2Array()
	for z in range(86, -209, -2): main.append(Vector2(realm.path_x(z), float(z)))
	_record_path(main)
	for i in range(prepared_outer_paths.size()):
		_poly_trail(prepared_outer_paths[i], 2.15 if i == 1 else (2.0 if i == 0 else 1.75))
	# Both Deep Forest side roads historically started 22m away from the
	# main bridge road. The real terrain at z=-96 is dry and walkable
	# (native ray/grade and physical route checks), but their map components
	# were disconnected. Drape two actual entrance tracks over the existing
	# ground: no new collider, embankment, cliff cut or terrain deformation.
	for side in [-1.0,1.0]:
		var link:=PackedVector2Array()
		for i in range(45):
			link.append(Vector2(realm.path_x(-96.)+side*22.*float(i)/44.,-96.))
		_poly_trail(link,1.75)



func _outer_grove(center: Vector2, size: Vector2, count: int) -> void :
	var transforms: Array[Transform3D] = []; var total: = Vector3.ZERO
	for i in range(count):
		var x: float = center.x + rand.randf_range( - size.x, size.x)
		var z: float = center.y + rand.randf_range( - size.y, size.y)
		if absf(x) > 389.0 or absf(z) > 389.0 or _on_trail(x, z) or realm.is_hamlet_pad(x, z) or realm.is_lord_arena_pad(x, z): continue
		var p: = Vector3(x, mesh_height(x, z), z)
		if not realm.legal_position(p): continue
		var scale: float = rand.randf_range(0.82, 1.62)
		var basis: = Basis(Vector3.UP, rand.randf_range( - PI, PI)).scaled(Vector3(scale, scale * rand.randf_range(1.15, 1.75), scale))
		transforms.append(Transform3D(basis, p));total += p
		realm.register_obstacle(Vector3(x, z, 0.64 * scale))
	if transforms.is_empty(): return
	var c: = total / float(transforms.size())
	var model: Array = tree_templates[roundi(rand.randf_range(0, tree_templates.size() - 1))]
	_multi(model[0], bark_material, transforms, "CompactOuterGroveTrunks", c, 1,model[2])
	_multi(model[1], tree_leaf_material, transforms, "CompactOuterGroveCanopy", c, 1,model[3])

func _dead_ascent_trees() -> void :

	var local_rng: = RandomNumberGenerator.new();local_rng.seed = 9812
	var mat:=ForestArt.bark_material(false);mat.albedo_color=Color(.36,.38,.42)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wood: Mesh = tree_templates[1][2]
	for side in [-1.0, 1.0]:
		var transforms: Array[Transform3D] = []
		var center: = Vector3.ZERO
		for j in range(15):
			var z: float = -155.0 - float(j) * 2.75
			var lateral: float = realm.ascent_shelf_half(z) + local_rng.randf_range(10.0, 19.0)
			var x: float = realm.path_x(z) + side * lateral
			var at: = Vector3(x, mesh_height(x, z) - 0.3, z)
			var stretch: float = local_rng.randf_range(1.28, 1.92)
			var basis: = Basis.from_euler(Vector3(local_rng.randf_range(-0.15, 0.15), local_rng.randf_range( - PI, PI), side * 0.12)).scaled(Vector3(stretch * 0.7, stretch, stretch * 0.7))
			transforms.append(Transform3D(basis, at));center += at
		_multi(wood, mat, transforms, "StormAscentDeadTreeSilhouettes", center / float(transforms.size()), 1)

func _make_ascent_road_material() -> void :


	ascent_road_material = ShaderMaterial.new()
	ascent_road_material.shader = preload("res://world/shaders/galaxy_road_v19.gdshader")
	ascent_road_material.set_shader_parameter("village_stone",0.0)
	ascent_road_material.set_shader_parameter("story_stone_realism",0.0)
	ascent_road_material.set_shader_parameter("stone", load("res://assets/pbr/lichen_rock_diff.jpg"))
	ascent_road_material.set_shader_parameter("relief", load("res://assets/pbr/cobblestone_floor_04_nor_gl.jpg"))
	ascent_road_material.set_shader_parameter("rough", load("res://assets/pbr/cobblestone_floor_04_rough.jpg"))


	ascent_mortar = ascent_road_material.duplicate()
	ascent_mortar.set_shader_parameter("substrate_strength", 0.83)


	plaza_stone_material = ascent_road_material.duplicate()
	plaza_stone_material.set_shader_parameter("substrate_strength", 1.22)
	plaza_stone_material.set_shader_parameter("village_stone", 1.0)
	plaza_stone_material.set_shader_parameter("story_stone_realism",0.0)
	plaza_stone_material.set_shader_parameter("stone", load("res://assets/pbr/cobblestone_floor_04_diff.jpg"))

func decorate() -> void :
	rand.seed = 923705
	bark_material=ForestArt.bark_material(quality=="high")
	tree_leaf_material=ForestArt.foliage_material()
	leaf_material = _mat("res://assets/world/oak_leaf_cluster_v22.png", Color(.88,.95,.81));leaf_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	ForestArt.camera_clearance(leaf_material,.70,1.65)
	stone_material = _mat("res://assets/world/gatehouse_AshMasonry.png", Color(0.59, 0.66, 0.61))
	earth_path = _mat("res://assets/sky/earth.jpg", Color(0.63, 0.48, 0.31));earth_path.vertex_color_use_as_albedo = true;earth_path.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stone_path = _mat("res://assets/world/cobble_Cobble.png", Color(0.76, 0.69, 0.58));stone_path.vertex_color_use_as_albedo = true
	low_cap = _mat("res://assets/world/mushroom_cap_organic_v22.png", Color(.72,.73,.88));low_cap.emission_enabled = true;low_cap.emission = Color(.12,.08,.19);low_cap.emission_energy_multiplier = .11
	low_cap.normal_texture=load("res://assets/world/mushroom_cap_normal_v22.png");low_cap.normal_scale=.35;low_cap.normal_enabled=quality=="high"
	low_stem = _mat("res://assets/world/mushroom_MushroomStem.png", Color(0.67, 0.72, 0.53))
	var fungi_root:Node3D=load("res://assets/world/mushroom_roadside.glb").instantiate()
	for mi in fungi_root.find_children("*","MeshInstance3D",true,false):
		if String(mi.name).contains("MushroomCap"):low_cap_mesh=mi.mesh
		elif String(mi.name).contains("MushroomStem"):low_stem_mesh=mi.mesh
	fungi_root.free()
	_make_ascent_road_material()
	for c in BRANCHES: _make_branch(c)
	_make_cobble_underlay(86.0, -27.0, false, true)
	_build_compact_paths()
	_make_cobble_underlay(-27.0, realm.HELIAC_NORTH, true)
	_make_cobble_underlay(realm.HELIAC_SOUTH, -150.0, true)
	_make_cobble_underlay(-150.0, -205.2, true)
	_stream(7.0, -39.0, 1.0)
	_stream(-79.0, -105.0, -1.0)
	for i in range(3):
		var seed:int=812+i*71
		var near:Array=ForestArt.build(seed,i==2,false);near.append_array(ForestArt.build(seed,i==2,true));tree_templates.append(near)
	_dead_ascent_trees()
	for xx in [-310.0, -215.0, -115.0, 115.0, 215.0, 310.0]:
		for zz in [-300.0, -180.0, -55.0, 70.0, 190.0, 305.0]:
			_outer_grove(Vector2(xx, zz), Vector2(42, 50), 38)
	for xx in [-48.0, 48.0]:
		for zz in [-310.0, 175.0, 295.0]:
			_outer_grove(Vector2(xx, zz), Vector2(28, 45), 30)
	for side in [-1.0, 1.0]:

		for z0 in [82.0, 59.0, 36.0]:
			_forest_patch(z0, z0 - 21.0, side, 8.5, 22.5, 22, 0)
			_forest_patch(z0, z0 - 21.0, side, 25.5, 39.8, 24, 0)
		_undergrowth(81.0, 15.0, side)

		for z0 in [12.0, -11.0, -34.0]:
			_forest_patch(z0, maxf(-45.0, z0 - 23.0), side, 22.0, 43.0, 22, 0)
		for z0 in [-79.0, -94.0]:
			_forest_patch(z0, maxf(-111.0, z0 - 16.0), side, 13.8, 27.2, 28, 0)
			_forest_patch(z0, maxf(-111.0, z0 - 16.0), side, 28.3, 46.0, 29, 0)
			_forest_patch(z0, maxf(-111.0, z0 - 16.0), side, 7.1, 13.0, 12, 0)
		_mushroom_patch(-80.0, -110.0, side)
		_undergrowth(-80.0, -110.0, side)
		_undergrowth(-4.0, -39.0, side)

		for z0 in [-50.0, -80.0, -110.0, -140.0, -170.0]:
			_forest_patch(z0, maxf(-201.0, z0 - 30.0), side, 30.0, 51.0, 20, 1)
		for z0 in [22.0, -23.0, -68.0, -113.0, -158.0]:
			_forest_patch(z0, maxf(-203.0, z0 - 45.0), side, 52.0, 91.0, 28, 2)
	_ruin(-102.0, -1.0)
	_ruin(-86.6, 1.0)
	_ruin(-28.5, -1.0)
	_route_grass_detail()
	_lair_ground_detail()
	_dragon_grove_ground_detail()
	set_quality(quality)

func _build_story_meadow()->void:
	# Guided-only small side verges in the existing safe settlement; no
	# changes to plaza, houses, paths, obstacles, world seed or sky.
	var Detail=preload("res://world/ground_detail_v24.gd")
	var mesh:Mesh=Detail.hamlet_meadow()
	var material:StandardMaterial3D=Detail.foliage_material()
	material.albedo_color=Color(.94,.95,.90)
	var seed:=RandomNumberGenerator.new();seed.seed=1225102
	for mid:float in [8.,-4.,-16.,-28.]:
		var transforms:Array[Transform3D]=[]
		for side:float in [-1.,1.]:
			for cluster in range(24):
				var z:float=mid+seed.randf_range(-5.0,5.0)
				var edge:float=maxf(realm.pavement_half(z),realm.plaza_pavement_half(z))
				var x:float=realm.path_x(z)+side*(edge+seed.randf_range(.48,4.0))
				for j in range(4):
					var p:=Vector2(x+seed.randf_range(-.45,.45),z+seed.randf_range(-.65,.65))
					var ex:float=maxf(realm.pavement_half(p.y),realm.plaza_pavement_half(p.y))
					if absf(p.x-realm.path_x(p.y))<ex+.22 or _near_branch(p.x,p.y,.35) or _on_trail(p.x,p.y):continue
					var y:float=mesh_height(p.x,p.y)
					if not realm.legal_position(Vector3(p.x,y,p.y)) or realm.lake_water_contains(p.x,p.y) or realm.ravine_water_contains(p.x,p.y):continue
					var height:float=seed.randf_range(.72,1.12)
					transforms.append(Transform3D(Basis(Vector3.UP,seed.randf()*TAU).scaled(Vector3.ONE*height),Vector3(p.x,y+.006,p.y)))
		if transforms.is_empty():continue
		var mm:=MultiMesh.new();mm.mesh=mesh;mm.transform_format=MultiMesh.TRANSFORM_3D;mm.instance_count=transforms.size();mm.set_meta("authored_transforms",transforms)
		for i in range(transforms.size()):mm.set_instance_transform(i,transforms[i])
		var node:=MultiMeshInstance3D.new();node.name="StoryHamletMeadow";node.multimesh=mm;node.material_override=material;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node);node.hide();story_meadow_groups.append({"node":node,"center":Vector2(realm.path_x(mid),mid),"count":transforms.size()})

func _update_story_meadow(camera:Vector3)->void:
	for group in story_meadow_groups:
		var node:MultiMeshInstance3D=group.node
		var low:bool=quality=="low" or (realm.mobile_scene and quality=="medium" and realm.perf_tier>=2)
		var reach:float=15. if low else (28. if quality=="medium" else 42.)
		node.visible=story_meadow_enabled and Vector2(camera.x,camera.z).distance_squared_to(group.center)<reach*reach
		var count:int=maxi(1,roundi(float(group.count)*(.26 if low else (.53 if quality=="medium" else 1.))))
		if node.multimesh.visible_instance_count!=count:node.multimesh.visible_instance_count=count

var woodland_surface_requested:=false
var woodland_surface_amount:=0.
func set_simple_canopy(enabled:bool)->void:
	simple_canopy_requested=enabled
	if enabled and canopy_wind_material==null and is_instance_valid(tree_leaf_material):
		canopy_wind_material=CanopyWind.make(tree_leaf_material)
	if not enabled:
		for g in groups:
			if g.get("canopy",false):g.node.material_override=tree_leaf_material

func update_canopy_wind_time(t:float)->void:
	if CanopyWind.permitted(realm,simple_canopy_requested):
		CanopyWind.clock(canopy_wind_material,tree_leaf_material,t,float(realm.day_night.daylight) if is_instance_valid(realm.day_night) else 1.)

func set_simple_woodland_surface(enabled:bool)->void:
	woodland_surface_requested=enabled
	update_simple_woodland_surface()

func update_simple_woodland_surface()->void:
	if terrain_material==null or not is_instance_valid(realm):return
	var desired:float=1.0 if woodland_surface_requested and realm.quality!="low" and not (realm.mobile_scene and realm.quality=="medium" and realm.perf_tier>=2) else 0.0
	if desired==woodland_surface_amount:return
	woodland_surface_amount=desired
	terrain_material.set_shader_parameter("simple_woodland_surface",desired)

func set_simple_road_daylight(amount:float)->void:
	if ascent_road_material:ascent_road_material.set_shader_parameter("simple_day_mineral",amount)
	if ascent_mortar is ShaderMaterial:ascent_mortar.set_shader_parameter("simple_day_mineral",amount)

func set_story_stone_realism(enabled:bool)->void:
	story_meadow_enabled=enabled
	if enabled and story_meadow_groups.is_empty():_build_story_meadow()
	if not enabled:
		for group in story_meadow_groups:group.node.hide()
	var amount:float=1.0 if enabled else 0.0
	if terrain_material:terrain_material.set_shader_parameter("story_meadow_surface",amount)
	if ascent_road_material:ascent_road_material.set_shader_parameter("story_stone_realism",amount)
	if ascent_mortar is ShaderMaterial:ascent_mortar.set_shader_parameter("story_stone_realism",amount)

func set_quality(level: String) -> void :
	quality = level.to_lower()
	if is_instance_valid(low_cap):low_cap.normal_enabled=quality=="high"
	if is_instance_valid(bark_material):bark_material.normal_enabled=quality=="high"

	if terrain_material: terrain_material.set_shader_parameter("detail_gain", 0.4 if quality == "low" else (0.72 if quality == "medium" else 1.0))
	if ascent_road_material: ascent_road_material.set_shader_parameter("detail_gain", 0.4 if quality == "low" else 1.0)
	if ascent_mortar is ShaderMaterial: ascent_mortar.set_shader_parameter("detail_gain", 0.4 if quality == "low" else 1.0)
	if plaza_stone_material: plaza_stone_material.set_shader_parameter("detail_gain", 0.4 if quality == "low" else 1.0)
	for g in groups:
		var n: Node3D = g.node
		if n is MultiMeshInstance3D:
			var ratio: float = 0.55 if quality == "low" else (0.82 if quality == "medium" else 1.0)
			if int(g.tier) == 2: ratio *= 0.64 if quality == "low" else 0.85 if quality == "medium" else 1.0
			if int(g.tier)==3:ratio=.37 if quality=="low" else (.67 if quality=="medium" else 1.0)
			n.multimesh.visible_instance_count = maxi(1, int(float(g.count) * ratio))
	if is_instance_valid(realm) and is_instance_valid(realm.atmosphere):
		realm.atmosphere.fog_density = 0.012 if quality == "low" else (0.009 if quality == "medium" else 0.0076)

func update_visibility(camera: Vector3) -> void :
	if not story_meadow_groups.is_empty():_update_story_meadow(camera)
	# Compute frame-invariant quality values once. The same original group
	# order, strict distance tests, hysteresis and material identities apply.
	var low:bool=quality=="low"
	var medium:bool=quality=="medium"
	var high:bool=quality=="high"
	var pressured:bool=realm.mobile_scene and medium and realm.perf_tier>=2
	var range_base:float=61.0 if low else (90.0 if medium else 122.0)
	var tier3_range:float=24.0 if low else (37.0 if medium else 53.0)
	var tier3_ratio:float=.37 if low or pressured else (.67 if medium else 1.0)
	var near_range:float=65.0 if high else 44.0
	var allow_near:bool=not low and not pressured
	var wind_allowed:bool=CanopyWind.permitted(realm,simple_canopy_requested)
	for g in groups:
		var n:Node3D=g.node
		var tier:int=int(g.tier)
		var center:Vector3=g.center
		var distance:float=range_base+40.0 if tier>0 else range_base
		var shown:bool
		if tier==3:
			var desired:int=maxi(1,int(float(g.count)*tier3_ratio))
			if n.multimesh.visible_instance_count!=desired:n.multimesh.visible_instance_count=desired
			shown=Vector2(camera.x-center.x,camera.z-center.z).length_squared()<tier3_range*tier3_range
		else:shown=absf(camera.z-center.z)<distance and absf(camera.x-center.x)<distance+26.0
		n.visible=shown
		if shown and g.get("tree_far")!=null:
			var d:float=Vector2(camera.x-center.x,camera.z-center.z).length()
			var use_near:bool=allow_near and d<near_range+(7.0 if n.multimesh.mesh==g.tree_near else -5.0)
			var wanted:Mesh=g.tree_near if use_near else g.tree_far
			if n.multimesh.mesh!=wanted:n.multimesh.mesh=wanted
		if g.get("canopy",false):
			var material:Material=canopy_wind_material if shown and n.multimesh.mesh==g.tree_near and wind_allowed else tree_leaf_material
			if n.material_override!=material:n.material_override=material
	var branch_visible:bool=absf(camera.z-clampf(camera.z,-109.0,76.0))<80.0
	var stream_visible:bool=absf(camera.z-clampf(camera.z,-105.0,8.0))<88.0
	for n in branch_meshes:n.visible=branch_visible
	for n in stream_meshes:n.visible=stream_visible
