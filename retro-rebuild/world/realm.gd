extends Node3D
## Original authored Blender assets; road topology and environmental animation.
var library: Dictionary = {}
var landmarks: Array[Node3D] = []
var lights: Array[OmniLight3D] = []
var scenery: Array[Node3D] = []
var obstacles: Array[Vector3] = []
var sun: Node3D
var moon: Node3D
var alchemist: Node3D
var storm_light: DirectionalLight3D
var rng := RandomNumberGenerator.new()
var atmosphere: Environment
var time := 0.0

func path_x(z: float) -> float:
	if z > -46.0:
		return sin(z * 0.065) * 1.6
	if z > -106.0:
		return sin((z + 46.0) * 0.07) * 3.0
	return sin((z + 106.0) * 0.105) * 7.0 + sin((z + 106.0) * 0.048) * 3.0

func road_y(z: float) -> float:
	if z > -105.0:
		return 0.3 + sin(z * 0.06) * 0.28
	return 0.55 + minf(17.0, (-z - 105.0) * 0.174)

func height_at(x: float, z: float) -> float:
	var d := absf(x - path_x(z))
	var y := road_y(z)
	if d < 2.75:
		return y
	var f := smoothstep(2.75, 8.0, d)
	if z < -112.0 or (z < -48.0 and z > -74.0):
		return y - f * (7.0 + minf(d, 22.0) * 0.68)
	return y + f * (0.3 + sin(x * 0.34 + z * 0.23) * 0.67 + cos(x * 0.21 - z * 0.31) * 0.56)

func legal_position(p: Vector3) -> bool:
	if p.z > 10.0 or p.z < -202.0:
		return false
	var d := absf(p.x - path_x(p.z))
	var limit := 11.0
	if p.z < -112.0 or (p.z < -48.0 and p.z > -74.0):
		limit = 2.65
	if d > limit:
		return false
	for o in obstacles:
		if Vector2(p.x-o.x,p.z-o.y).length() < o.z:
			return false
	return true

func model(path: String, p: Vector3, size: Vector3 = Vector3.ONE, yaw: float = 0.0, is_scenery: bool = true) -> Node3D:
	if not library.has(path):
		if not ResourceLoader.exists(path):
			return null
		var packed := load(path)
		if not packed is PackedScene:
			return null
		library[path] = packed
	var n: Node3D = library[path].instantiate()
	add_child(n)
	n.position = p
	n.scale = size
	n.rotation.y = yaw
	if is_scenery:
		scenery.append(n)
	return n

func land_model(name: String, x: float, z: float, s: float = 1.0, yaw: float = 0.0, offset: float = 0.0) -> Node3D:
	return model("res://assets/world/" + name + ".glb", Vector3(x,height_at(x,z)+offset,z), Vector3.ONE*s,yaw)

func light_at(p: Vector3, color: Color, energy: float, distance: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color=color
	l.light_energy=energy
	l.omni_range=distance
	l.omni_attenuation=1.4
	l.shadow_enabled=false
	add_child(l)
	l.position=p
	lights.append(l)
	return l

func _material(tex: String, color: Color, rough: float=0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color=color
	if ResourceLoader.exists(tex):
		m.albedo_texture=load(tex)
	m.roughness=rough
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func make_terrain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sx:=2.0
	var sz:=2.0
	for iz in range(112):
		for ix in range(38):
			var x: float=-38.0+ix*sx
			var z: float=14.0-iz*sz
			var a:=Vector3(x,height_at(x,z)-0.04,z)
			var b:=Vector3(x+sx,height_at(x+sx,z)-0.04,z)
			var c:=Vector3(x+sx,height_at(x+sx,z-sz)-0.04,z-sz)
			var d:=Vector3(x,height_at(x,z-sz)-0.04,z-sz)
			for v in [a,c,b,a,d,c]:
				st.set_uv(Vector2(v.x,v.z)*0.24)
				st.add_vertex(v)
	st.generate_normals()
	var terrain:=MeshInstance3D.new()
	terrain.mesh=st.commit()
	terrain.material_override=_material("res://assets/sky/earth.jpg",Color(0.74,0.79,0.86))
	add_child(terrain)

func make_environment() -> void:
	var env := WorldEnvironment.new()
	atmosphere=Environment.new()
	atmosphere.background_mode=Environment.BG_SKY
	var sky:=Sky.new()
	var pano:=PanoramaSkyMaterial.new()
	pano.panorama=load("res://assets/sky/cosmos.jpg")
	pano.energy_multiplier=1.25
	sky.sky_material=pano
	atmosphere.sky=sky
	atmosphere.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color=Color(0.25,0.33,0.93)
	atmosphere.ambient_light_energy=0.49
	atmosphere.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	atmosphere.tonemap_exposure=1.12
	atmosphere.fog_enabled=true
	atmosphere.fog_light_color=Color(0.07,0.055,0.29)
	atmosphere.fog_density=0.009
	atmosphere.fog_sky_affect=0.0
	env.environment=atmosphere
	add_child(env)
	var blue:=DirectionalLight3D.new()
	blue.rotation_degrees=Vector3(-51,-35,0)
	blue.light_color=Color(0.42,0.58,1.0)
	blue.light_energy=1.75
	blue.shadow_enabled=true
	blue.directional_shadow_max_distance=34.0
	add_child(blue)
	var edge:=DirectionalLight3D.new()
	edge.rotation_degrees=Vector3(-35,144,0)
	edge.light_color=Color(0.25,0.36,1.0)
	edge.light_energy=0.55
	add_child(edge)
	storm_light=DirectionalLight3D.new()
	storm_light.rotation_degrees=Vector3(-60,25,0)
	storm_light.light_color=Color(0.65,0.72,1.0)
	storm_light.light_energy=0.0
	add_child(storm_light)

func make_river(z: float) -> void:
	var water:=MeshInstance3D.new()
	var m:=PlaneMesh.new()
	m.size=Vector2(70,18)
	water.mesh=m
	var mat:=ShaderMaterial.new()
	var shader:=Shader.new()
	shader.code="""shader_type spatial;
render_mode unshaded,cull_disabled;
void fragment(){
float q=sin(UV.x*70.0+sin(UV.y*40.0+TIME*0.9)*3.0+TIME*1.2);
float v=sin(UV.y*95.0+UV.x*12.0-TIME*1.4);
ALBEDO=mix(vec3(0.013,0.022,0.11),vec3(0.10,0.55,0.75),pow(max(0.0,q*v),5.0)*0.75);
}"""
	mat.shader=shader
	water.material_override=mat
	add_child(water)
	water.position=Vector3(path_x(z),road_y(z)-5.8,z)

func build() -> void:
	rng.seed=708
	make_environment()
	make_terrain()
	make_river(-61)
	# Original stone meshes, each bevelled and irregular.
	for i in range(52):
		var z:=8.0-i*4.0
		var x:=path_x(z)
		var yaw:=atan2(path_x(z-2)-path_x(z+2),-4.0)+PI
		if z < -48 and z > -74:
			continue
		var p:=Vector3(x,road_y(z)-0.08,z)
		var road:=model("res://assets/world/cobble.glb",p,Vector3(1.36,0.75,1.07),yaw)
		if road:
			road.rotation.x=atan2(road_y(z+2)-road_y(z-2),4.0)
	for z in [-51.5,-60.5,-69.5]:
		var bx:=path_x(z)
		model("res://assets/world/bridge.glb",Vector3(bx,road_y(z)-3.0,z),Vector3.ONE)
	# Village on either side of the main road. Face the lane, not the player.
	for i in range(6):
		var z: float=1.0-i*7.0
		for side in [-1.0,1.0]:
			var x: float=path_x(z)+side*(6.0+rng.randf_range(-0.3,0.7))
			if i==2 and side==1.0:
				land_model("potion_shop",x,z,1.35,PI/2)
				alchemist=model("res://assets/actors/wizard.glb",Vector3(x-1.55,road_y(z),z-0.4),Vector3.ONE,PI/2,false)
				light_at(Vector3(x-2,road_y(z)+1.6,z),Color(0.12,0.92,0.47),1.8,6.0)
				continue
			var h:=land_model("house",x,z,rng.randf_range(0.86,1.20),-side*PI/2.0+rng.randf_range(-0.12,0.12))
			obstacles.append(Vector3(x,z,2.3))
			if i%2==0:
				light_at(Vector3(x-side*2.0,road_y(z)+2.2,z+0.3),Color(1.0,0.52,0.18),2.0,7.0)
	for z in [-13.0,-33.0,-45.0,-81.0,-175.0,-188.0]:
		for side in [-1.0,1.0]:
			var x: float=path_x(z)+side*(12.0 if z==-13.0 else (5.6 if z>-100 else 6.0))
			land_model("tower",x,z,1.05 if z>-100 else 1.35,PI)
			if z>-100: obstacles.append(Vector3(x,z,1.8))
	# The ruined stone arch frames the first bridge; the keep is a distinct destination.
	for g_z in [-44.0,-175.0]:
		var gate:=model("res://assets/world/gatehouse.glb",Vector3(path_x(g_z),road_y(g_z),g_z),Vector3.ONE,0)
		if gate: landmarks.append(gate)
	var keep:=model("res://assets/world/cathedral.glb",Vector3(path_x(-205),road_y(-205)-0.7,-205),Vector3.ONE,0)
	if keep:landmarks.append(keep)
	# Monumental mushroom grove: oversized caps, natural green undergrowth.
	for i in range(7):
		var z:float=-85.0-i*3.8
		var side:float=-1 if i%2==0 else 1
		land_model("mushroom",path_x(z)+side*8,z,2.6+i%3*0.75,i*0.7)
	# Foreground mushrooms and textured ground growth.
	for i in range(56):
		var z:=rng.randf_range(-106,4)
		if z<-48 and z>-74: continue
		var x:=path_x(z)+ (1.0 if i%2==0 else -1.0)*rng.randf_range(3.1,11)
		land_model("mushroom",x,z,rng.randf_range(0.35,0.85),rng.randf_range(-PI,PI))
		if i%2==0: land_model("foliage",x+0.2,z+0.5,rng.randf_range(0.6,1.35),rng.randf_range(-PI,PI))
	# Face trees frame forest road, eye mountains watch from the skyline.
	for i in range(12):
		var z: float=-71.0-i*3.6
		var side:=1.0 if i%2==0 else -1.0
		var x:=path_x(z)+side*rng.randf_range(7,12)
		var tree:=model("res://assets/cosmic/face_tree.glb",Vector3(x,height_at(x,z),z),Vector3.ONE*rng.randf_range(0.64,1.0),side*0.25)
		if tree: landmarks.append(tree)
		if i%3==0:light_at(Vector3(x,road_y(z)+1.5,z),Color(0.12,0.66,0.58),1.7,7)
	for i in range(3):
		var z: float=-86-i*42
		var x: float=path_x(z)+(-1.0 if i%2==0 else 1.0)*24.0
		var mountain:=model("res://assets/cosmic/eye_mountain.glb",Vector3(x,road_y(z)-6,z),Vector3.ONE*1.5)
		if mountain:landmarks.append(mountain)
	# Cliff-wall silhouette and fortress cluster.
	for i in range(15):
		var z:float=-112-i*5.1
		var side:float=-1 if i%2==0 else 1
		var x:float=path_x(z)+side*rng.randf_range(8,13)
		land_model("cliff",x,z,rng.randf_range(1.1,1.8),rng.randf_range(-PI,PI),-1.1)
	for i in range(5):
		var z:float=-198.0+(i%2)*4
		var x:float=path_x(z)+(i-2)*7.0
		land_model("tower",x,z,1.65 if i==2 else 1.4,PI)
	sun=model("res://assets/cosmic/sun.glb",Vector3(-11,18,-57),Vector3.ONE*2.25,0,false)
	moon=model("res://assets/cosmic/moon.glb",Vector3(24,24,-111),Vector3.ONE*2.5,0,false)
	if sun:
		landmarks.append(sun)
		animate_flame(sun)
	var old_tree:=model("res://assets/cosmic/face_tree.glb",Vector3(-10.3,0.3,-26),Vector3.ONE*1.0,0.25)
	if old_tree:landmarks.append(old_tree)
	if moon: landmarks.append(moon)

func update_realm(dt: float, camera_pos: Vector3) -> void:
	time+=dt
	var blink:=1.0-0.95*pow(maxf(0.0,sin(time*0.74)),50)
	for m in landmarks:
		if not is_instance_valid(m):continue
		for label in ["Eye_L","Eye_R","Eye","EyePivot","Eye_Left","Eye_Right","EyeLeft","EyeRight","MountainEye","TreeEyeLeft","TreeEyeRight"]:
			var n:=m.find_child(label,true,false)
			if n is Node3D:
				n.scale.y=blink
				var amount:float=(1.0-blink)*(0.65 if label=="MountainEye" else (0.20 if label.begins_with("Tree") else 0.12))
				var upper:=m.find_child(label+"_UpperLid",true,false)
				var lower:=m.find_child(label+"_LowerLid",true,false)
				if upper is Node3D:upper.position.y=-amount
				if lower is Node3D:lower.position.y=amount*0.65
		var mouth:=m.find_child("MouthPivot",true,false)
		if mouth is Node3D:mouth.scale.y=0.92+0.18*sin(time*0.65)
	if sun:
		sun.rotation.y=sin(time*0.15)*0.045
	if moon:
		moon.position.y=26.0+sin(time*0.16)*0.9
	for i in range(lights.size()):
		var l:=lights[i]
		l.visible=l.position.distance_to(camera_pos)<24.0
		if l.visible and i%2==0:l.light_energy=1.8+sin(time*5.0+i)*0.25
	# Draw distance for the high-detail model library, not the sky landmarks.
	for n in scenery:
		n.visible=absf(n.position.z-camera_pos.z)<(100.0 if n in landmarks else 64.0)

func animate_flame(n:Node3D) -> void:
	for child in n.find_children("*","MeshInstance3D",true,false):
		if not ("Corona" in child.name and ("Solar" in child.name or "Ember" in child.name)):continue
		var source:Material=child.get_active_material(0)
		if not source is StandardMaterial3D:continue
		var shader:=Shader.new()
		shader.code="""shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D flame:source_color,repeat_enable;
void fragment(){
vec2 sc=UV+vec2(sin(UV.y*12.0+TIME*1.2)*0.025,-TIME*0.065);
vec3 t=texture(flame,sc).rgb;
float p=0.82+0.18*sin(TIME*5.0+UV.x*22.0+UV.y*14.0);
ALBEDO=t*p*1.32;
EMISSION=t*0.5*p;
}"""
		var mat:=ShaderMaterial.new()
		mat.shader=shader
		mat.set_shader_parameter("flame",source.albedo_texture)
		child.set_surface_override_material(0,mat)
