extends Node3D
## Original 6 km extension of the cliffside kingdom. Only the active 500 m
## region and its immediate neighbours exist in the scene tree.
## Existing realm assets/terrain are never altered. Native Godot mesh ground
## and concave static layer-1 physics per chunk, no player-blocking decoration.

const START_Z: float = -210.0 # existing terrain mesh ends at this exact Z
const END_Z: float = -6200.0
const CHUNK_METERS: float = 500.0
const CHUNK_COUNT: int = 12
const WALK_WIDTH: float = 190.0
const OUTER_WIDTH: float = 225.0
const SIDE_OFFSETS := [1.0,2.5,5.0,9.0,13.0,18.0,24.0,31.0,39.0,48.0,57.0,65.0,73.0,82.0,92.0,104.0,117.0,132.0,148.0,166.0,186.0,205.0,225.0]
const VILLAGES := [
	{"name":"Embermere", "z":-950.0, "style":0},
	{"name":"Moonwillow", "z":-2200.0, "style":1},
	{"name":"Gloamreach", "z":-3550.0, "style":2},
	{"name":"Ironhollow", "z":-4875.0, "style":3},
]
const CITADEL_Z: float = -6000.0
const WORLD_PATH: String = "res://assets/world/"
const COSMIC_PATH: String = "res://assets/cosmic/"

var original_realm: Node3D
var seam_x: float
var seam_y: float
var original_offset_x: float = 0.0
var original_offset_y: float = 0.0
var active_chunks: Dictionary = {}
var packed_models: Dictionary = {}
var earth_material: StandardMaterial3D
var stone_material: StandardMaterial3D
var wood_material: StandardMaterial3D
var sign_material: StandardMaterial3D
var ridge_material: StandardMaterial3D
var trail_material: StandardMaterial3D
var stream_material: StandardMaterial3D
var bark_mesh: CylinderMesh
var canopy_mesh: ArrayMesh
var groundcover_mesh: QuadMesh
var last_stream_chunk: int = -999

func build(realm: Node3D) -> void:
	original_realm = realm
	# Match the preserved route at the original legal endpoint (-202), then
	# through the last original terrain vertices (-210). Avoid asking a
	# delegating realm for path_x/road_y beyond the original legal limit.
	original_offset_x = 0.0
	original_offset_y = 0.0
	if realm.has_method("path_x"):
		original_offset_x = float(realm.path_x(-202.0)) - _original_path(-202.0)
	if realm.has_method("road_y"):
		original_offset_y = float(realm.road_y(-202.0)) - _original_road(-202.0)
	seam_x = _original_path(START_Z)
	seam_y = _original_road(START_Z)
	earth_material = _material("res://assets/sky/earth.jpg", Color(0.72, 0.86, 0.78))
	earth_material.vertex_color_use_as_albedo=true
	ridge_material = _material("res://assets/sky/rock.jpg", Color(0.58,0.68,0.78))
	ridge_material.vertex_color_use_as_albedo=true
	trail_material = _material("res://assets/sky/earth.jpg", Color(0.91,0.83,0.64))
	stream_material=StandardMaterial3D.new()
	stream_material.albedo_color=Color(0.065,0.21,0.27)
	stream_material.metallic=0.54
	stream_material.roughness=0.22
	stream_material.emission_enabled=true
	stream_material.emission=Color(0.012,0.06,0.08)
	_build_forest_meshes()
	stone_material = _material(WORLD_PATH + "cobble_Cobble.png", Color(0.78, 0.85, 0.93))
	stone_material.metallic_specular = 0.35
	wood_material = _material(WORLD_PATH + "house_Oak.png", Color(0.55, 0.44, 0.35))
	sign_material = _material(WORLD_PATH + "house_Oak.png", Color(0.35, 0.27, 0.18))

func _original_path(z: float) -> float:
	return original_offset_x + sin((z + 106.0) * 0.105) * 7.0 + sin((z + 106.0) * 0.048) * 3.0

func _original_road(z: float) -> float:
	return original_offset_y + 0.55 + minf(17.0, (-z - 105.0) * 0.174)

func _original_cliff_height(x: float,z: float) -> float:
	var d := absf(x - _original_path(z))
	return _original_road(z) - smoothstep(2.75, 8.0, d) * (7.0 + minf(d,22.0)*0.68)

func path_x(z: float) -> float:
	if z >= START_Z:
		return _original_path(z)
	var d := START_Z - z
	# First turn curls outward away from the old keep; the wider valleys wind
	# in long shallow curves suitable for horse travel without abrupt corners.
	var f := smoothstep(0.0, 53.0, d)
	var turn := 21.0 * sin(d * 0.0104) * exp(-d / 450.0)
	var wind := 17.0 * sin(d * 0.0057) + 9.0 * sin(d * 0.0128)
	return seam_x + f * (turn + wind)

func road_y(z: float) -> float:
	if z >= START_Z:
		return _original_road(z)
	var d := START_Z - z
	var f := smoothstep(0.0, 65.0, d)
	var descent := -7.0 * smoothstep(0.0, 210.0, d)
	var hills := f * (2.6 * sin(d * 0.0065) + 1.7 * sin(d * 0.013))
	var ascent := 12.0 * smoothstep(5300.0, 5750.0, d)
	return seam_y + descent + hills + ascent

func _road_half(z: float) -> float:
	return lerpf(2.7, 4.5, smoothstep(0.0, 42.0, START_Z-z))

func _creek_x(z:float) -> float:
	return path_x(z)+76.0+19.0*sin(z*0.017)+11.0*sin(z*0.0063)

func height_at(x: float, z: float) -> float:
	if z >= START_Z:
		return _original_cliff_height(x,z)
	var d := absf(x-path_x(z))
	var y := road_y(z)
	var f:=smoothstep(0.0,65.0,START_Z-z)
	var shoulder := smoothstep(_road_half(z),18.0,d)
	# Continuous wide valleys, broad slopes and irregular ridge silhouettes.
	var hills:=4.2*sin(x*0.038+z*0.019)+3.6*cos(z*0.011-x*0.037)+2.4*sin(x*0.072-z*0.030)
	var meadow:=y+shoulder*(hills+2.2*sin(z*0.008))
	var ridge:=smoothstep(100.0,235.0,d)*(12.0+11.0*sin(z*0.009+x*0.016)+8.0*cos(z*0.017-x*0.034))
	var peaks:=smoothstep(210.0,500.0,d)*(42.0+28.0*sin(z*0.014+x*0.011)+15.0*sin(z*0.027-x*0.020))
	var wide:=meadow+ridge+peaks
	var creek:=1.35*exp(-pow((x-_creek_x(z))/6.0,2.0))*f
	# Exact inherited cliff seam; open gradually into the valley, not a dropoff.
	var inherited:=y-smoothstep(2.75,8.0,d)*(7.0+minf(d,22.0)*0.68)
	return lerpf(inherited,wide-creek,f)

func _village_near(z: float) -> Dictionary:
	for v in VILLAGES:
		if absf(z-float(v.z)) < 42.0:
			return v
	return {}

func _house_layout(v: Dictionary) -> Array[Dictionary]:
	var data: Array[Dictionary] = []
	var style := int(v.style)
	var center := float(v.z)
	var count := 3 if style == 0 or style == 1 else 4
	for i in range(count):
		var zz := center + (float(i)-float(count-1)*0.5)*9.5
		for side in [-1.0,1.0]:
			var wobble := sin(float(i*3+style))*1.4
			var offset: float = side*(10.9 + (style%2)*1.4 + wobble)
			var special: bool = i==1 and side>0.0
			var model_name := "potion_shop" if special else "house"
			var siz := 1.0 + (0.08*sin(float(i+style))) if not special else 1.24
			data.append({"x":path_x(zz)+offset, "z":zz, "scale":siz, "model":model_name, "yaw":side*PI*0.5+0.08*sin(float(i+style))})
	return data

func legal_position(p: Vector3) -> bool:
	if p.z > -202.0 or p.z < END_Z:
		return false
	var limit := lerpf(2.65, WALK_WIDTH, smoothstep(0.0, 115.0, START_Z-p.z))
	# Broad shoulders and walkable village yards, but no walking through houses.
	var v := _village_near(p.z)
	if not v.is_empty():
		for h in _house_layout(v):
			if absf(p.x-float(h.x)) < 2.8*float(h.scale) and absf(p.z-float(h.z)) < 3.0*float(h.scale):
				return false
	return absf(p.x-path_x(p.z)) <= limit

func get_map_pins() -> Array:
	var result: Array = [{"name":"Kingdom Road · Castle Exit", "z":-230.0}]
	for v in VILLAGES:
		result.append({"name":v.name+" · Sanctuary", "z":v.z})
	result.append({"name":"Witch Citadel","z":CITADEL_Z})
	return result

func stream(player_position: Vector3) -> void:
	# Nothing added to the original kingdom before its exit approaches.
	if player_position.z > -150.0:
		if not active_chunks.is_empty():
			_unload_all()
		last_stream_chunk=-999
		return
	var idx := clampi(floori((START_Z-player_position.z)/CHUNK_METERS),0,CHUNK_COUNT-1)
	if idx == last_stream_chunk:
		return
	last_stream_chunk=idx
	# All geometry outside these at-most-three contiguous chunks is freed.
	var wanted: Array[int] = []
	for i in range(maxi(idx-1,0),mini(idx+2,CHUNK_COUNT)):
		wanted.append(i)
	for k in active_chunks.keys():
		if not wanted.has(int(k)):
			var root: Node3D = active_chunks[k]
			remove_child(root)
			root.queue_free()
			active_chunks.erase(k)
	for i in wanted:
		if not active_chunks.has(i):
			_load_chunk(i)

func _unload_all() -> void:
	for k in active_chunks.keys():
		var n: Node3D = active_chunks[k]
		remove_child(n)
		n.queue_free()
	active_chunks.clear()

func _material(tex: String, color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color=color
	if ResourceLoader.exists(tex):
		m.albedo_texture=load(tex)
	m.roughness=0.83
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _grid_strip(z0:float,z1:float,offsets:PackedFloat32Array,road:bool,far:bool=false) -> ArrayMesh:
	# Curvilinear grid follows the actual centerline. Longitudinal spacing
	# <=4 m retains route height and horse traction at mobile triangle counts.
	var rows := ceili((z0-z1)/4.0) # identical z-edge knots; far LOD uses much wider lateral spacing
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(rows):
		var a_z:=lerpf(z0,z1,float(j)/float(rows))
		var b_z:=lerpf(z0,z1,float(j+1)/float(rows))
		for i in range(offsets.size()-1):
			var s0:=offsets[i]
			var s1:=offsets[i+1]
			var a:=_ground_vertex(a_z,s0)
			var b:=_ground_vertex(a_z,s1)
			var c:=_ground_vertex(b_z,s1)
			var d:=_ground_vertex(b_z,s0)
			for v in [a,c,b,a,d,c]:
				st.set_uv(Vector2(v.x,v.z)*(0.30 if road else (0.065 if far else 0.16)))
				var tint:=Color.WHITE
				if not road:
					var m:=0.5+0.5*sin(v.x*0.044+v.z*0.026)*cos(v.z*0.021-v.x*0.038)
					tint=Color(0.76,0.91,0.78).lerp(Color(0.96,0.82,0.79),m)
				st.set_color(tint)
				st.add_vertex(v)
	st.index()
	st.generate_normals()
	return st.commit()

func _width_factor(z:float) -> float:
	return lerpf(0.15,1.0,smoothstep(0.0,110.0,START_Z-z))

func _ground_offset(z:float,offset:float)->float:
	if absf(offset)<=1.0:
		return offset*_road_half(z)
	var d:=absf(offset)-1.0
	# LODs complete the horizon on either side without expensive colliders.
	var near_width:=_width_factor(z)*minf(d,OUTER_WIDTH-1.0)
	var far_width:=maxf(0.0,d-(OUTER_WIDTH-1.0))*maxf(0.006,smoothstep(8.0,180.0,START_Z-z))
	return signf(offset)*(_road_half(z)+near_width+far_width)

func _ground_vertex(z:float,offset:float) -> Vector3:
	var x:=path_x(z)+_ground_offset(z,offset)
	return Vector3(x,height_at(x,z)-0.04,z)

func _visual_ground(parent:Node3D,mesh:Mesh,mat:Material,title:String)->void:
	var surface:=MeshInstance3D.new()
	surface.name=title
	surface.mesh=mesh
	surface.material_override=mat
	surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(surface)

func _sample_floor(z:float,x:float,z0:float,z1:float)->float:
	# Exact triangle interpolation of the streamed mesh for ground-hugging trails/water.
	var rows:=ceili((z0-z1)/4.0)
	var f:=clampf((z0-z)/(z0-z1)*float(rows),0.0,float(rows)-0.0001)
	var j:=floori(f)
	var t:=f-float(j)
	var a_z:=lerpf(z0,z1,float(j)/rows)
	var b_z:=lerpf(z0,z1,float(j+1)/rows)
	var offsets:Array[float]=[]
	for i in range(SIDE_OFFSETS.size()-1,0,-1):
		offsets.append(-float(SIDE_OFFSETS[i]))
	for v in [-1.0,-0.5,0.0,0.5,1.0]:
		offsets.append(v)
	for i in range(1,SIDE_OFFSETS.size()):
		offsets.append(float(SIDE_OFFSETS[i]))
	for i in range(offsets.size()-1):
		var a:=_ground_vertex(a_z,offsets[i])
		var b:=_ground_vertex(a_z,offsets[i+1])
		var c:=_ground_vertex(b_z,offsets[i+1])
		var d:=_ground_vertex(b_z,offsets[i])
		var xa:=lerpf(a.x,d.x,t)
		var xb:=lerpf(b.x,c.x,t)
		if x>=xa and x<=xb:
			var u:=clampf((x-xa)/maxf(0.01,xb-xa),0.0,1.0)
			return a.y+(b.y-a.y)*u+(c.y-b.y)*t if u>=t else a.y+(d.y-a.y)*t+(c.y-d.y)*u
	return height_at(x,z)-0.04

func _trail_x(z:float,mid:float,side:float)->float:
	var t:=clampf((mid+84.0-z)/168.0,0.0,1.0)
	return path_x(z)+side*58.0*pow(sin(PI*t),1.05)

func _ribbon(parent:Node3D,z0:float,z1:float,start:float,end:float,mid:float,side:float,water:bool)->void:
	if end>=start:return
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows:=ceili((start-end)/4.0)
	for i in range(rows):
		var a_z:=lerpf(start,end,float(i)/rows)
		var b_z:=lerpf(start,end,float(i+1)/rows)
		var ax:=_creek_x(a_z) if water else _trail_x(a_z,mid,side)
		var bx:=_creek_x(b_z) if water else _trail_x(b_z,mid,side)
		var w:=2.4 if water else 1.9
		var pts:=[Vector2(ax-w,a_z),Vector2(ax+w,a_z),Vector2(bx+w,b_z),Vector2(bx-w,b_z)]
		for j in [0,2,1,0,3,2]:
			var q:Vector2=pts[j]
			st.set_uv(q*0.34)
			st.add_vertex(Vector3(q.x,_sample_floor(q.y,q.x,z0,z1)+(0.12 if water else 0.09),q.y))
	st.generate_normals()
	_visual_ground(parent,st.commit(),stream_material if water else trail_material,"ForestStream" if water else "BranchPath")

func _new_ground(parent: Node3D,mesh: ArrayMesh,mat: Material,part:String) -> void:
	var surface:=MeshInstance3D.new()
	surface.name=part
	surface.mesh=mesh
	surface.material_override=mat
	surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(surface)
	var body:=StaticBody3D.new()
	body.name=part+"Floor"
	body.collision_layer=7
	body.collision_mask=0
	var shape:=CollisionShape3D.new()
	shape.shape=mesh.create_trimesh_shape()
	body.add_child(shape)
	surface.add_child(body)

func _load_chunk(idx:int) -> void:
	var z0:=START_Z-float(idx)*CHUNK_METERS
	var z1:=maxf(END_Z,z0-CHUNK_METERS)
	var n:=Node3D.new()
	n.name="KingdomChunk_%02d"%idx
	add_child(n)
	active_chunks[idx]=n
	# road and both shoulders use the same vertex seam and independent
	# physics meshes. One strip for the road; two for the textured hills.
	_new_ground(n,_grid_strip(z0,z1,PackedFloat32Array([-1.0,-0.5,0.0,0.5,1.0]),true),stone_material,"CobblestoneRoad")
	var left:=PackedFloat32Array()
	for i in range(SIDE_OFFSETS.size()-1,-1,-1):
		left.append(-float(SIDE_OFFSETS[i]))
	_new_ground(n,_grid_strip(z0,z1,left,false),earth_material,"LeftValley")
	_new_ground(n,_grid_strip(z0,z1,PackedFloat32Array(SIDE_OFFSETS),false),earth_material,"RightValley")
	# Broad low-poly ridges finish distant sky-facing terrain with no offscreen physics.
	_visual_ground(n,_grid_strip(z0,z1,PackedFloat32Array([-1120,-860,-650,-480,-360,-280,-225]),false,true),ridge_material,"FarLeftMountains")
	_visual_ground(n,_grid_strip(z0,z1,PackedFloat32Array([225,280,360,480,650,860,1120]),false,true),ridge_material,"FarRightMountains")
	# Natural tracks branch and rejoin the main road, passing groves/ruins.
	var trail_mid:=z0-248.0
	var trail_side:float=-1.0 if idx%2==0 else 1.0
	_ribbon(n,z0,z1,trail_mid+84.0,trail_mid-84.0,trail_mid,trail_side,false)
	_ribbon(n,z0,z1,minf(z0,-325.0),z1,0.0,1.0,true)
	_forest(n,idx,z0,z1,trail_mid,trail_side)
	var ruin_z:=trail_mid+12.0
	var ruin_x:=_trail_x(ruin_z,trail_mid,trail_side)+trail_side*8.0
	_model(n,WORLD_PATH+"gatehouse.glb" if idx%3==0 else WORLD_PATH+"tower.glb",ruin_x,ruin_z,0.80,0.4)
	_model(n,WORLD_PATH+"cliff.glb",ruin_x+trail_side*10.0,ruin_z-8.0,1.5,1.0)
	var random:=RandomNumberGenerator.new()
	random.seed=93762+idx*1439
	# Distant crags and old face trees at sparse, deterministic intervals.
	for i in range(13):
		var z:=z0-17.0-float(i)*37.0
		if z<z1+4.0 or (idx==0 and z>-252.0) or not _village_near(z).is_empty() or absf(z-CITADEL_Z)<80.0:
			continue
		var side:float=1.0 if i%2==0 else -1.0
		var x:=path_x(z)+side*random.randf_range(19.0,38.0)
		_model(n,COSMIC_PATH+"face_tree.glb" if i%3==0 else WORLD_PATH+"cliff.glb",x,z,random.randf_range(1.35,2.5),random.randf_range(-PI,PI))
		if i%3==1:
			_model(n,WORLD_PATH+"foliage.glb",path_x(z)-side*random.randf_range(5.8,10.2),z+2.0,random.randf_range(1.25,2.8),random.randf_range(-PI,PI))
		if i%4==0:
			_model(n,WORLD_PATH+"mushroom.glb",path_x(z)+side*random.randf_range(6.1,9.8),z-4.0,random.randf_range(1.1,2.2),random.randf_range(-PI,PI))
	# Distinct watcher silhouette, separated by fog instead of repeated walls.
	if idx%2==0 and idx>0:
		var z:=z0-185.0
		var x:=path_x(z)+(-1.0 if idx%4==0 else 1.0)*52.0
		_model(n,COSMIC_PATH+"eye_mountain.glb",x,z,2.5,0.12)
	for v in VILLAGES:
		if float(v.z)<=z0 and float(v.z)>z1:
			_build_village(n,v)
	if CITADEL_Z<=z0 and CITADEL_Z>=z1:
		_build_citadel(n)
	if idx==0:
		_sign(n,-256.0,"KINGDOM ROAD",1.0)
	if idx%2==1:
		_sign(n,z0-70.0,"%d m TO THE WITCH CITADEL"%int(absf(CITADEL_Z-(z0-70.0))),-1.0)

func _build_forest_meshes()->void:
	if bark_mesh!=null:return
	var bark:=_material(WORLD_PATH+"house_Oak.png",Color(0.29,0.25,0.22))
	var leaves:=_material("res://assets/sky/earth.jpg",Color(0.18,0.36,0.25))
	bark_mesh=CylinderMesh.new()
	bark_mesh.top_radius=0.13
	bark_mesh.bottom_radius=0.27
	bark_mesh.height=1.0
	bark_mesh.radial_segments=7
	bark_mesh.rings=1
	bark_mesh.material=bark
	# Irregular, wispy evergreen frond silhouette rather than smooth cones.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(leaves)
	var ring_r: Array[float]=[0.54,1.0,0.63,0.27,0.025]
	var ring_y: Array[float]=[-0.47,-0.31,-0.02,0.26,0.54]
	var vn:=10
	var points:Array[Vector3]=[]
	for r in range(ring_r.size()):
		for i in range(vn+1):
			var angle:=TAU*float(i)/vn+0.11*r
			var jagged:=1.0+0.17*sin(angle*5.0+r*1.7)+0.13*cos(angle*3.0-r)
			var droop:=0.09*sin(angle*5.0+r*2.0)
			points.append(Vector3(cos(angle)*ring_r[r]*jagged+0.08*sin(r*1.8),ring_y[r]+droop*(1.0-float(r)/4.0),sin(angle)*ring_r[r]*jagged))
	for r in range(ring_r.size()-1):
		for i in range(vn):
			var a:=r*(vn+1)+i
			var b:=a+vn+1
			for k in [a,a+1,b+1,a,b+1,b]:
				st.set_uv(Vector2(float(k%(vn+1))/vn,float(k/(vn+1))/float(ring_r.size())))
				st.add_vertex(points[k])
	st.generate_normals()
	canopy_mesh=st.commit()
	groundcover_mesh=QuadMesh.new()
	groundcover_mesh.size=Vector2(1,1)

func _multi(group:Node3D,title:String,mesh:Mesh,transforms:Array[Transform3D],draw_distance:float)->void:
	if transforms.is_empty() or mesh==null:return
	var m:=MultiMesh.new()
	m.transform_format=MultiMesh.TRANSFORM_3D
	m.mesh=mesh
	m.instance_count=transforms.size()
	for i in range(transforms.size()):
		m.set_instance_transform(i,transforms[i])
	var obj:=MultiMeshInstance3D.new()
	obj.name=title
	obj.multimesh=m
	obj.visibility_range_end=draw_distance
	obj.visibility_range_end_margin=18.0
	obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	group.add_child(obj)

func _forest(parent:Node3D,idx:int,z0:float,z1:float,trail_mid:float,trail_side:float)->void:
	var rng:=RandomNumberGenerator.new()
	rng.seed=74019+idx*7829
	# 5 separate culling cells per chunk. Densest groves frame the walkable
	# branch paths; the valley floor remains continuous and physically open.
	for section in range(5):
		var top:=z0-float(section)*100.0
		var bottom:=maxf(z1,top-100.0)
		if bottom>=top:continue
		var cell:=Node3D.new()
		cell.name="ForestGrove_%d"%section
		parent.add_child(cell)
		cell.position=Vector3(path_x((top+bottom)*0.5),0,(top+bottom)*0.5)
		var trunks:Array[Transform3D]=[]
		var canopies:Array[Transform3D]=[]
		for side in [-1.0,1.0]:
			for i in range(33):
				var z:=rng.randf_range(bottom+2.0,top-2.0)
				if z>-285.0 or not _village_near(z).is_empty() or absf(z-CITADEL_Z)<65.0:continue
				var lateral:=rng.randf_range(9.0,155.0)
				if i<19:lateral=rng.randf_range(13.0,52.0)
				var x:=path_x(z)+float(side)*lateral
				if absf(x-_creek_x(z))<8.0 or absf(x-_trail_x(z,trail_mid,trail_side))<4.5:continue
				var y:=height_at(x,z)
				var h:=rng.randf_range(4.0,12.5)
				var w:=rng.randf_range(0.7,1.6)
				var yaw:=rng.randf_range(-PI,PI)
				var base:=Vector3(x,y,z)-cell.position
				trunks.append(Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3(w,h, w)),base+Vector3.UP*h*0.5))
				for j in range(3):
					var rr:=w*(2.5-float(j)*0.49)
					var ht:=h*(0.44-float(j)*0.055)
					canopies.append(Transform3D(Basis(Vector3.UP,yaw+float(j)*0.25).scaled(Vector3(rr,ht,rr)),base+Vector3.UP*h*(0.49+float(j)*0.19)))
		_multi(cell,"Trunks",bark_mesh,trunks,190.0)
		_multi(cell,"Conifers",canopy_mesh,canopies,190.0)
		# Preserve actual textured authored ferns/mushrooms along each grove's trail.
		for i in range(4):
			var z:=rng.randf_range(bottom+5.0,top-5.0)
			if z>-270.0 or not _village_near(z).is_empty():continue
			var side:float=-1.0 if i%2==0 else 1.0
			var x:=path_x(z)+side*rng.randf_range(6.0,22.0)
			_model(parent,WORLD_PATH+("mushroom.glb" if i%2==0 else "foliage.glb"),x,z,rng.randf_range(1.5,2.8),rng.randf_range(-PI,PI))

func _model(parent:Node3D,path:String,x:float,z:float,s:float=1.0,yaw:float=0.0,extra_y:float=0.0) -> Node3D:
	if not packed_models.has(path):
		if not ResourceLoader.exists(path):
			return null
		var res:Resource=load(path)
		if not res is PackedScene:
			return null
		packed_models[path]=res
	var obj:Node3D=packed_models[path].instantiate()
	parent.add_child(obj)
	obj.position=Vector3(x,height_at(x,z)+extra_y,z)
	obj.scale=Vector3.ONE*s
	obj.rotation.y=yaw
	# Fog obscures far props; cull their draw calls before they are visible
	# on mobile, while preserving distant castle/mountain silhouettes.
	var is_landmark:=path.ends_with("eye_mountain.glb") or path.ends_with("cathedral.glb") or path.ends_with("tower.glb")
	var draw_limit:float=270.0 if is_landmark else 155.0
	for m in obj.find_children("*","MeshInstance3D",true,false):
		var g:=m as MeshInstance3D
		g.visibility_range_end=draw_limit
		g.visibility_range_end_margin=12.0
	return obj

func _camera_proxy(h: Node3D) -> void:
	if h==null:
		return
	var body:=StaticBody3D.new()
	body.name="SolidHouse"
	body.collision_layer=3
	body.collision_mask=0
	var shape:=CollisionShape3D.new()
	var bounds:=BoxShape3D.new()
	bounds.size=Vector3(4.5,4.75,3.58)
	shape.shape=bounds
	shape.position=Vector3(0,2.375,0)
	body.add_child(shape)
	h.add_child(body)

func _box(parent:Node3D,pos:Vector3,size:Vector3,mat:Material) -> void:
	var m:=MeshInstance3D.new()
	var mesh:=BoxMesh.new()
	mesh.size=size
	m.mesh=mesh
	m.material_override=mat
	m.position=pos
	parent.add_child(m)

func _sign(parent:Node3D,z:float,title:String,side:float=1.0) -> void:
	var prop:=Node3D.new()
	parent.add_child(prop)
	var x:=path_x(z)+side*5.8
	prop.position=Vector3(x,height_at(x,z),z)
	_box(prop,Vector3(0,1.0,0),Vector3(0.14,2.0,0.16),wood_material)
	_box(prop,Vector3(0,1.72,0),Vector3(2.8,0.62,0.14),sign_material)
	for s in [-1.0,1.0]:
		var label:=Label3D.new()
		label.text=title
		label.font_size=38
		label.outline_size=6
		label.modulate=Color(0.95,0.78,0.42)
		label.outline_modulate=Color(0.04,0.02,0.08)
		label.pixel_size=0.008
		label.position=Vector3(0.0,1.72,s*0.075)
		label.rotation.y=0.0 if s>0.0 else PI
		prop.add_child(label)

func _build_village(parent:Node3D,v:Dictionary) -> void:
	var root:=Node3D.new()
	root.name=str(v.name)+"_Settlement"
	parent.add_child(root)
	var z:=float(v.z)
	var style:=int(v.style)
	_sign(root,z+33.0,str(v.name).to_upper(),1.0)
	_sign(root,z-33.0,str(v.name).to_upper(),-1.0)
	for h in _house_layout(v):
		var obj:=_model(root,WORLD_PATH+str(h.model)+".glb",float(h.x),float(h.z),float(h.scale),float(h.yaw))
		_camera_proxy(obj)
	# Four distinct village silhouettes with reused authored models.
	match style:
		0:
			_model(root,WORLD_PATH+"tower.glb",path_x(z-24.0)-17.0,z-24.0,1.45,PI/2)
			_model(root,WORLD_PATH+"tower.glb",path_x(z-24.0)+17.0,z-24.0,1.1,-PI/2)
		1:
			_model(root,COSMIC_PATH+"face_tree.glb",path_x(z)+22.0,z,2.15,0.2)
			_model(root,WORLD_PATH+"mushroom.glb",path_x(z)-19.0,z-4.0,4.6,PI/3)
			_model(root,WORLD_PATH+"mushroom.glb",path_x(z)-21.0,z-15.0,3.4,PI/3)
		2:
			_model(root,WORLD_PATH+"gatehouse.glb",path_x(z+27.0)-19.0,z+27.0,1.1,PI/2)
			_model(root,COSMIC_PATH+"eye_mountain.glb",path_x(z-22.0)+32.0,z-22.0,2.0,0.0)
		3:
			_model(root,WORLD_PATH+"cathedral.glb",path_x(z-12.0)+25.0,z-12.0,0.82,0.0)
			_model(root,WORLD_PATH+"tower.glb",path_x(z+18.0)-17.0,z+18.0,1.6,0.0)
	for i in range(3):
		var zz:=z-23.0+float(i)*21.0
		var light:=OmniLight3D.new()
		light.light_color=Color(0.20,0.68,0.90) if style==1 or style==2 else Color(1.0,0.57,0.24)
		light.light_energy=0.95
		light.omni_range=12.0
		light.shadow_enabled=false
		light.distance_fade_enabled=true
		light.distance_fade_begin=15.0
		light.distance_fade_length=12.0
		light.position=Vector3(path_x(zz)+6.8,height_at(path_x(zz)+6.8,zz)+2.55,zz)
		root.add_child(light)

func _build_citadel(parent:Node3D) -> void:
	var root:=Node3D.new()
	root.name="WitchCitadel"
	parent.add_child(root)
	_sign(root,CITADEL_Z+37.0,"WITCH CITADEL",1.0)
	# Keep the road navigable; the original cathedral is reused unmodified,
	# placed clear of the road rather than as an invisible blocking wall.
	_model(root,WORLD_PATH+"cathedral.glb",path_x(CITADEL_Z)+25.0,CITADEL_Z,1.7,0.0)
	_model(root,WORLD_PATH+"gatehouse.glb",path_x(CITADEL_Z+18.0),CITADEL_Z+18.0,1.35,0.0)
	for i in range(4):
		var side:float=-1.0 if i%2==0 else 1.0
		var zz:=CITADEL_Z-float(i/2)*25.0
		_model(root,WORLD_PATH+"tower.glb",path_x(zz)+side*(17.0+float(i%2)*8.0),zz,1.6,0.0)
	_model(root,COSMIC_PATH+"eye_mountain.glb",path_x(CITADEL_Z-42.0)-43.0,CITADEL_Z-42.0,2.3,0.0)
	_sign(root,CITADEL_Z-67.0,"THE BLACK WATCH",1.0)
