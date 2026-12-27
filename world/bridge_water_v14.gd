extends Node3D


var realm: Node3D
var water: MeshInstance3D
var river_material: ShaderMaterial
var wet_area: = 0.0
var river_length: = 0.0
var bridge_stats: Dictionary = {}
var colossi_lookouts: Array[Vector3] = []
var masonry: StandardMaterial3D
var mortar: Material
var slab_mat: Material
var update_clock: = 0.0

func build_water(r: Node3D) -> void :
	realm = r
	name = "HeliacRavineAndColossiPassage"
	var st: = SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step: = 2.0
	var count: = 0


	for ix in range(184):
		var x: float = -184.0 + ix * step
		for iz in range(36):
			var z: float = -98.0 + iz * step
			var p: = Vector2(x + step * 0.5, z + step * 0.5)
			if realm.ravine_ratio(p.x, p.y) > 1.44: continue
			var low: float = minf(realm.water_bed_at(x, z), minf(realm.water_bed_at(x + step, z), minf(realm.water_bed_at(x, z + step), realm.water_bed_at(x + step, z + step))))
			if low > realm.HELIAC_RIVER_LEVEL + 0.5: continue
			for q in [Vector2(x, z), Vector2(x + step, z + step), Vector2(x + step, z), Vector2(x, z), Vector2(x, z + step), Vector2(x + step, z + step)]:
				_river_vertex(st, q)
			if realm.ravine_water_contains(p.x, p.y):
				count += 1
				river_length = maxf(river_length, absf(p.x) * 2.0)
	st.index();st.generate_normals()
	water = MeshInstance3D.new();water.name = "ContinuousHeliacRavineWater"
	water.mesh = st.commit();river_material = _water_shader();water.material_override = river_material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.set_meta("wet_area", count * step * step)
	water.set_meta("length", river_length)
	wet_area = count * step * step
	add_child(water)

func _river_vertex(st: SurfaceTool, p: Vector2) -> void :
	var depth: float = clampf((realm.HELIAC_RIVER_LEVEL - realm.water_bed_at(p.x, p.y)) / 4.4, 0.0, 1.0)
	st.set_color(Color(depth, 1, 1, 1));st.set_uv(p * 0.05)
	st.add_vertex(Vector3(p.x, realm.HELIAC_RIVER_LEVEL, p.y))

func _water_shader() -> ShaderMaterial:
	var m: = ShaderMaterial.new(); var s: = Shader.new()
	s.code = "shader_type spatial;\nrender_mode cull_disabled,unshaded;\nuniform sampler2D sky:source_color,repeat_enable,filter_linear_mipmap;\nuniform float daylight=.65;\nuniform vec3 sun_dir=vec3(.5,.7,.3);\nvarying vec3 wp;\nvarying float depth;\nfloat hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}\nfloat noise2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);}\nvoid vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;depth=COLOR.r;}\nvoid fragment(){\n vec2 p=wp.xz;\n // Layered wavelets travel lengthwise with the real ravine, not a static\n // painted neon ribbon. Cross-current variation breaks the streaks.\n float t=TIME*.78;\n float warp=noise2(p*vec2(.15,.28)-vec2(t*.15,0.))*3.4;\n float a=sin(p.x*1.38+p.y*2.11-t*1.66+warp);\n float b=sin(p.x*2.94-p.y*.83-t*1.24+warp*.6);\n float c=sin(p.x*4.62+p.y*3.27-t*2.06+warp);\n float d=sin(p.x*.76-p.y*3.46-t*.86);\n vec3 n=normalize(vec3(a*.046+c*.017,1.,b*.034+d*.016));\n vec3 v=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);\n vec3 r=normalize(reflect(-v,n));\n float fresnel=.10+.86*pow(1.-clamp(dot(n,v),0.,1.),4.);\n vec2 uv=vec2(atan(r.z,r.x)/6.283185+.5,acos(clamp(r.y,-1.,1.))/3.141593);\n vec3 night=texture(sky,uv).rgb*.69+vec3(.019,.030,.062);\n vec3 day=mix(vec3(.065,.22,.18),vec3(.40,.53,.57),smoothstep(0.,.9,max(r.y,0.)));\n float shallow=1.-smoothstep(.02,.62,depth);\n vec3 base=mix(vec3(.017,.033,.083),vec3(.026,.17,.158),daylight);\n vec3 edge=mix(vec3(.027,.106,.087),vec3(.12,.27,.18),daylight);\n vec3 bottom=mix(base,edge,shallow)*(.86+.23*noise2(p*1.6)*shallow);\n vec3 water=mix(bottom,mix(night,day,daylight),fresnel*.68);\n // Bright but sparse slanted wave facets, day sun reflection and silver\n // night highlights. Their irregular advected envelopes imply current.\n float envelope=.35+.65*(.5+.5*sin(p.x*.36+p.y*.59-t*.65+warp)*cos(p.y*.42-p.x*.16+warp));\n float glint=(pow(max(0.,a*b),5.)*.095+pow(max(0.,a*c),9.)*.062+pow(max(0.,b*d),13.)*.032)*envelope;\n float foam=pow(max(0.,sin(depth*73.+a*1.2+t)),8.)*exp(-depth*22.)*(.025+.065*envelope);\n float sun=pow(max(0.,dot(r,normalize(sun_dir))),38.)*daylight*.44;\n float shadowed=1.-daylight;\n vec3 cobalt=mix(vec3(.14,.24,.76),vec3(.13,.64,.63),smoothstep(.3,.76,.5+.5*sin(warp+p.y*.17-t*.10)));\n vec3 wave_color=mix(cobalt,vec3(.40,.58,.53),daylight);\n vec3 shore_color=mix(vec3(.20,.38,.47),vec3(.50,.68,.61),daylight);\n ALBEDO=water+wave_color*glint*(.82+shadowed*1.10)+shore_color*foam+vec3(.75,.72,.56)*sun;\n EMISSION=vec3(0.);\n NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz);\n ROUGHNESS=.25+.16*abs(b);SPECULAR=.50;\n\n}\n"
















































	m.shader = s;m.set_shader_parameter("sky", load("res://assets/sky/cosmos.jpg"));return m

func build_bridges() -> void :
	masonry = realm._ascent_stone_mat()
	mortar = realm.terrain_fill.ascent_mortar
	slab_mat = realm.terrain_fill.ascent_road_material
	var heliac: Array[Vector3] = []
	for i in range(roundi(realm.HELIAC_NORTH - realm.HELIAC_SOUTH) + 1):
		var z: float = realm.HELIAC_NORTH - float(i)
		heliac.append(Vector3(realm.path_x(z), realm.road_y(z), z))
	_make_road("HeliacBridge", heliac, realm.HELIAC_HALF, 1, 1)
	var route: Array[Vector3] = realm.castle_bypass_route()
	if route.size() > 2:
		_make_road("CastleColossiDescent", route, realm.BYPASS_HALF, 3, 2)
		var path: = PackedVector2Array()
		for p in route: path.append(Vector2(p.x, p.z))
		realm.district_paths.append(path)
		_build_colossi_lookouts(route)

func _side(route: Array[Vector3], i: int) -> Vector3:
	var tangent: Vector3 = route[mini(i + 1, route.size() - 1)] - route[maxi(i - 1, 0)]
	tangent.y = 0.0;tangent = tangent.normalized()
	return tangent.cross(Vector3.UP).normalized()

func _vertex(st: SurfaceTool, p: Vector3, uv: Vector2, c: = Color.WHITE) -> void :
	st.set_uv(uv);st.set_color(c);st.add_vertex(p)
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tile: = Color.WHITE) -> void :
	var pts: = [a, b, c, d]; var uv: = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for k in [0, 2, 1, 0, 3, 2]: _vertex(st, pts[k], uv[k], tile)
func _mesh_instance(st: SurfaceTool, mat: Material, title: String, parent: Node3D, shadow: = false) -> MeshInstance3D:
	st.index();st.generate_normals()
	var mi: = MeshInstance3D.new();mi.name = title;mi.mesh = st.commit();mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi);return mi

func _road_point(route: Array[Vector3], i: int, u: float, offset: float) -> Vector3:
	return route[i] + _side(route, i) * u + Vector3.UP * offset

func _make_road(title: String, route: Array[Vector3], half: float, start_open: int, end_open: int) -> void :
	var group: = Node3D.new();group.name = title;add_child(group)
	var deck: = SurfaceTool.new();deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shell: = SurfaceTool.new();shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tiles: = SurfaceTool.new();tiles.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rail_blocks: Array[Transform3D] = []; var caps: Array[Transform3D] = []; var posts: Array[Transform3D] = []; var piers: Array[Transform3D] = []
	var body: = StaticBody3D.new();body.name = "StructuralRailAndPierColliders";body.collision_layer = 3;body.collision_mask = 0;group.add_child(body)
	var rail_count: = 0; var pier_count: = 0; var tile_count: = 0
	var cols: int = ceili(half * 2.0 / 0.83)
	for i in range(route.size() - 1):
		var a: Vector3 = route[i]; var b: Vector3 = route[i + 1]
		var l0: = _road_point(route, i, - half, 0.022); var r0: = _road_point(route, i, half, 0.022)
		var l1: = _road_point(route, i + 1, - half, 0.022); var r1: = _road_point(route, i + 1, half, 0.022)
		_quad(deck, l0, r0, r1, l1)

		for side in [-1.0, 1.0]:
			var p: Vector3 = l0 if side < 0.0 else r0; var q: Vector3 = l1 if side < 0.0 else r1
			_quad(shell, p, q, q - Vector3.UP * 0.72, p - Vector3.UP * 0.72)
		_quad(shell, l0 - Vector3.UP * 0.72, l1 - Vector3.UP * 0.72, r1 - Vector3.UP * 0.72, r0 - Vector3.UP * 0.72)

		for j in range(cols):
			# Stagger only the visible stone courses; keep exact continuous
			# dry deck and structural collision/rails independent.
			var shift0:float=(.18 if i%2==0 else -.18)+.075*sin(float(i)*2.31+float(j)*4.17) if j>0 else 0.
			var shift1:float=(.18 if i%2==0 else -.18)+.075*sin(float(i)*2.31+float(j+1)*4.17) if j+1<cols else 0.
			var u0: float = lerpf(-half,half,(float(j)+shift0)/cols) + 0.025
			var u1: float = lerpf(-half,half,(float(j+1)+shift1)/cols) - 0.025
			var p0: = _road_point(route, i, u0, 0.092).lerp(_road_point(route, i + 1, u0, 0.092), 0.034)
			var p1: = _road_point(route, i, u1, 0.092).lerp(_road_point(route, i + 1, u1, 0.092), 0.034)
			var p2: = _road_point(route, i + 1, u1, 0.092).lerp(_road_point(route, i, u1, 0.092), 0.034)
			var p3: = _road_point(route, i + 1, u0, 0.092).lerp(_road_point(route, i, u0, 0.092), 0.034)
			var shade: float = 0.67 + 0.3 * fposmod(sin(float(i * 37 + j * 19) * 12.9898) * 43758.5453, 1.0)
			_quad(tiles, p0, p1, p2, p3, Color(shade, 1, 1, 1))
			var corners: = [p0, p1, p2, p3]
			for k in range(4):
				var p: Vector3 = corners[k]; var q: Vector3 = corners[(k + 1) % 4]
				_quad(tiles, p, q, q - Vector3.UP * 0.065, p - Vector3.UP * 0.065, Color(shade * 0.53, 0.23, 1, 1))
			tile_count += 1

		if i >= start_open and i < route.size() - 1 - end_open:
			for side in [-1.0, 1.0]:
				var p: = _road_point(route, i, float(side) * (half - 0.11), 0.0)
				var q: = _road_point(route, i + 1, float(side) * (half - 0.11), 0.0)
				var mid: Vector3 = (p + q) * 0.5
				var len_: float = Vector2(q.x - p.x, q.z - p.z).length() + 0.25
				var yaw: = atan2(q.x - p.x, q.z - p.z)
				var basis: = Basis(Vector3.UP, yaw)
				for layer in range(3):
					rail_blocks.append(Transform3D(basis * Basis.from_scale(Vector3(0.52, 0.36, len_)), mid + Vector3.UP * (0.19 + float(layer) * 0.34)))
				caps.append(Transform3D(basis * Basis.from_scale(Vector3(0.64, 0.18, len_)), mid + Vector3.UP * 1.16))
				if i % 4 == 0:
					posts.append(Transform3D(basis * Basis.from_scale(Vector3(0.79, 1.44, 0.79)), p + Vector3.UP * 0.72))
					caps.append(Transform3D(basis * Basis.from_scale(Vector3(0.9, 0.2, 0.9)), p + Vector3.UP * 1.5))
				_box_collider(body, Vector3(0.62, 1.52, len_ + 0.07), mid + Vector3.UP * 0.69, yaw)
				rail_count += 1
		if i % 5 == 0 or i == route.size() - 2:
			var ground: float = realm.water_bed_at(a.x, a.z)
			var reach: float = a.y - ground - 0.31
			if reach > 0.5:
				var yaw: = atan2(b.x - a.x, b.z - a.z)
				var basis: = Basis(Vector3.UP, yaw)

				piers.append(Transform3D(basis * Basis.from_scale(Vector3(2.08, reach + 0.3, 1.86)), Vector3(a.x, ground + reach * 0.5 - 0.08, a.z)))
				piers.append(Transform3D(basis * Basis.from_scale(Vector3(2.75, 0.42, 2.44)), Vector3(a.x, a.y - 0.48, a.z)))
				piers.append(Transform3D(basis * Basis.from_scale(Vector3(2.65, 0.45, 2.22)), Vector3(a.x, ground + 0.09, a.z)))
				_box_collider(body, Vector3(2.08, reach + 0.3, 1.86), Vector3(a.x, ground + reach * 0.5 - 0.08, a.z), yaw)
				pier_count += 1
	var road_mesh: = _mesh_instance(deck, mortar, "ContinuousDryDeck", group)
	_mesh_instance(shell, masonry, "SolidMasonryDeckFascia", group, true)
	_mesh_instance(tiles, slab_mat, "IndividualDarkGalaxyStoneSlabs", group).set_meta("tile_count", tile_count)
	var floor_body: = StaticBody3D.new();floor_body.name = "ActualBridgeDeckCollision";floor_body.collision_layer = 7;floor_body.collision_mask = 0;group.add_child(floor_body)
	var shape: ConcavePolygonShape3D = road_mesh.mesh.create_trimesh_shape();shape.backface_collision = true
	var collider: = CollisionShape3D.new();collider.shape = shape;floor_body.add_child(collider)
	_batch(group, rail_blocks, masonry, "ContinuousParapetStoneCourses")
	_batch(group, caps, masonry, "ParapetCaps")
	_batch(group, posts, masonry, "MasonryRailPosts")
	_batch(group, piers, masonry, "GroundAnchoredSupportingPiers")
	bridge_stats[title] = {"segments": route.size() - 1, "rail_segments": rail_count, "piers": pier_count, "slabs": tile_count}
	if title=="CastleColossiDescent":_build_southern_landing(group,route,half)

func _build_southern_landing(group:Node3D,route:Array[Vector3],half:float)->void:
	# The old deck ended with a 30cm step up when approached from the
	# southern earth trail. Build a real continuous stone apron, matching
	# its exact last cross section and conforming to underlying terrain
	# at its far lip. The original parapets, piers and route are unchanged.
	var end:int=route.size()-1
	var forward:Vector3=route[end]-route[end-1]
	forward.y=0.;forward=forward.normalized()
	var axis:Vector3=_side(route,end)
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var length:float=4.0
	var cols:int=8
	var rows:int=8
	var grid:Array[PackedVector3Array]=[]
	for i in range(rows+1):
		var t:float=float(i)/rows
		var line:=PackedVector3Array()
		for j in range(cols+1):
			var u:float=lerpf(-half,half,float(j)/cols)
			var start:Vector3=_road_point(route,end,u,.022)
			var p:Vector3=start+forward*length*t
			var finish:Vector3=start+forward*length
			var floor:float=realm.terrain_fill.mesh_height(finish.x,finish.z)+.012
			p.y=lerpf(start.y,floor,t)
			# Keep the whole apron above the real floor without creating a
			# second abrupt lip; the last row exactly meets the earth.
			p.y=maxf(p.y,realm.terrain_fill.mesh_height(p.x,p.z)+.012) if i>0 else start.y
			line.append(p)
		grid.append(line)
	for i in range(rows):
		for j in range(cols):
			_quad(st,grid[i][j],grid[i][j+1],grid[i+1][j+1],grid[i+1][j])
	var render:=_mesh_instance(st,mortar,"SouthLandingStoneApron",group)
	var body:=StaticBody3D.new();body.name="SouthLandingApronCollision";body.collision_layer=7;body.collision_mask=0;group.add_child(body)
	var shape:ConcavePolygonShape3D=render.mesh.create_trimesh_shape();shape.backface_collision=true
	var c:=CollisionShape3D.new();c.shape=shape;body.add_child(c)


func _box_collider(parent: StaticBody3D, dims: Vector3, at: Vector3, yaw: float) -> void :
	var c: = CollisionShape3D.new()
	var box: = BoxShape3D.new();box.size = dims;c.shape = box;parent.add_child(c);c.position = at;c.rotation.y = yaw
func _batch(parent: Node3D, list: Array[Transform3D], mat: Material, title: String) -> void :
	if list.is_empty(): return
	var cube: = BoxMesh.new();cube.size = Vector3.ONE
	var mm: = MultiMesh.new();mm.transform_format = MultiMesh.TRANSFORM_3D;mm.mesh = cube
	mm.instance_count = list.size()
	for i in range(list.size()): mm.set_instance_transform(i, list[i])
	var node: = MultiMeshInstance3D.new();node.name = title;node.multimesh = mm;node.material_override = mat
	parent.add_child(node)

func _build_colossi_lookouts(route: Array[Vector3]) -> void :


	var targets: Array[Vector2] = [Vector2(52.0, -290.0), Vector2(-34.0, -290.0)]
	var names: Array[String] = ["Cursed Galaxy Monster Approach", "Cursed Demon Knight Approach"]
	for index in range(2):
		var target: Vector2 = targets[index]
		var best: float = INF; var closest: = Vector3.ZERO
		for p in route:
			var distance: float = Vector2(p.x, p.z).distance_to(target)
			if distance < best: best = distance;closest = p
		colossi_lookouts.append(closest)


		realm.map_pins.append({"name": names[index], "x": closest.x, "z": closest.z, "poi": "camp"})
		var sign: = Label3D.new();sign.text = names[index].to_upper();sign.font_size = 42;sign.pixel_size = 0.007
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED;sign.modulate = Color(0.81, 0.74, 0.96)
		add_child(sign);sign.position = closest + Vector3(0, 2.3, 0)

func update_water(dt: float) -> void :
	if not river_material: return
	update_clock += dt
	if update_clock < 0.25: return
	update_clock = 0.0
	if is_instance_valid(realm.day_night):
		river_material.set_shader_parameter("daylight", realm.day_night.daylight)
		river_material.set_shader_parameter("sun_dir", realm.day_night.solar_direction)
