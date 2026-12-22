extends Node3D
## Original 6 km extension of the cliffside kingdom. Only the active 500 m
## region and its immediate neighbours exist in the scene tree.
## Existing realm assets/terrain are never altered. Native Godot mesh ground
## and concave static layer-1 physics per chunk, no player-blocking decoration.

const START_Z: float = -210.0 # existing terrain mesh ends at this exact Z
const END_Z: float = -6200.0
const CHUNK_METERS: float = 500.0
const CHUNK_COUNT: int = 12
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
	earth_material = _material("res://assets/sky/earth.jpg", Color(0.66, 0.76, 0.75))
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

func height_at(x: float, z: float) -> float:
	if z >= START_Z:
		return _original_cliff_height(x,z)
	var d := absf(x - path_x(z))
	var y := road_y(z)
	var shoulder := smoothstep(_road_half(z), 22.0, d)
	var hills := sin(x * 0.062 + z * 0.029) * 3.0 + cos(z * 0.018 - x * 0.042) * 3.8
	var sides := 0.55 * sin(z * 0.005) + 1.1 * sin(z * 0.017 + x * 0.05)
	var h := y + shoulder * (hills + sides + (minf(d, 95.0) - 22.0) * 0.09)
	# The original cliff faces continue at the junction, then gradually widen
	# into a stable plateau; exact seam at z=-210 uses original height formula.
	var seam_f := smoothstep(0.0, 48.0, START_Z-z)
	var inherited := y - smoothstep(2.75,8.0,d) * (7.0 + minf(d,22.0)*0.68)
	return lerpf(inherited,h,seam_f)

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
	var limit := lerpf(2.65, 12.5, smoothstep(0.0, 70.0, START_Z-p.z))
	# Broad shoulders and walkable village yards, but no walking through houses.
	var v := _village_near(p.z)
	if not v.is_empty():
		limit = 15.0
		for h in _house_layout(v):
			if absf(p.x-float(h.x)) < 2.8*float(h.scale) and absf(p.z-float(h.z)) < 3.0*float(h.scale):
				return false
	if absf(p.z-CITADEL_Z)<90.0:
		limit=15.0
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

func _grid_strip(z0:float,z1:float,offsets:PackedFloat32Array,road:bool) -> ArrayMesh:
	# Curvilinear grid follows the actual centerline. Longitudinal spacing
	# <=4 m retains route height and horse traction at mobile triangle counts.
	var rows := ceili((z0-z1)/4.0)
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
				st.set_uv(Vector2(v.x,v.z)*(0.30 if road else 0.24))
				st.add_vertex(v)
	st.index()
	st.generate_normals()
	return st.commit()

func _ground_vertex(z: float, offset: float) -> Vector3:
	# offsets inside 1.0 mean normalized road-edge positions, >1 mean
	# outer shoulder metres beyond the road edge.
	var distance := offset*_road_half(z) if absf(offset)<=1.0 else signf(offset)*(_road_half(z)+absf(offset)-1.0)
	var x:=path_x(z)+distance
	return Vector3(x,height_at(x,z)-0.04,z)

func _new_ground(parent: Node3D,mesh: ArrayMesh,mat: Material,part:String) -> void:
	var surface:=MeshInstance3D.new()
	surface.name=part
	surface.mesh=mesh
	surface.material_override=mat
	surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(surface)
	var body:=StaticBody3D.new()
	body.name=part+"Floor"
	body.collision_layer=1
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
	_new_ground(n,_grid_strip(z0,z1,PackedFloat32Array([-92.0,-70.0,-52.0,-35.0,-23.0,-15.0,-9.0,-5.0,-2.5,-1.0]),false),earth_material,"LeftValley")
	_new_ground(n,_grid_strip(z0,z1,PackedFloat32Array([1.0,2.5,5.0,9.0,15.0,23.0,35.0,52.0,70.0,92.0]),false),earth_material,"RightValley")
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
	body.name="CameraOnlyHouse"
	body.collision_layer=2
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
