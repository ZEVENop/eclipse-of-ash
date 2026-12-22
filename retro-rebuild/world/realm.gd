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
var quality := "medium"
var moon_light: DirectionalLight3D
var villagers: Array[Dictionary] = []
var street_props: Array[Node3D] = []
var puddles: Array[MeshInstance3D] = []
var motes: MultiMeshInstance3D
var mote_offsets: Array[Vector3] = []
var mote_phase: Array[float] = []
var detail_materials: Dictionary = {}
var normal_map: ImageTexture
var surface_amendments: Dictionary = {}
var terrain_mesh: MeshInstance3D
var terrain_fill:Node3D
const OriginalTerrain=preload("res://world/original_terrain.gd")
var ripple_shader: Shader
var kingdom:Node3D
var map_pins := [
	{"name":"Thornwick · Sanctuary","z":-10.0},
	{"name":"Heliac Bridge","z":-68.0},
	{"name":"Outer Forest","z":-84.0},
	{"name":"Deep Forest","z":-101.0},
	{"name":"Cave Entrance","z":-120.0},
	{"name":"Inner Cave","z":-141.0},
	{"name":"Obsidian Castle","z":-191.0},
	{"name":"The Embered Flagon","z":-5.5,"x":-2.0,"poi":"tavern"},
	{"name":"RIEL","z":-7.5,"x":-3.2,"poi":"riel"},
	{"name":"Alchemist","z":-13.0,"x":3.1,"poi":"shop"},
	{"name":"Blacksmith","z":-24.0,"x":-3.2,"poi":"forge"},
	{"name":"Shrine","z":-34.0,"x":3.8,"poi":"shrine"},
	{"name":"Eye Mountain","z":-86.0,"x":10.0,"poi":"mountain"},
]


func path_x(z: float) -> float:
	if is_instance_valid(kingdom) and z < -202.0:return kingdom.path_x(z)
	if z > -46.0:
		return sin(z * 0.065) * 1.6
	if z > -106.0:
		return sin((z + 46.0) * 0.07) * 3.0
	return sin((z + 106.0) * 0.105) * 7.0 + sin((z + 106.0) * 0.048) * 3.0

func road_y(z: float) -> float:
	if is_instance_valid(kingdom) and z < -202.0:return kingdom.road_y(z)
	if z > -105.0:
		return 0.3 + sin(z * 0.06) * 0.28
	return 0.55 + minf(17.0, (-z - 105.0) * 0.174)

func _cliff_weight(z:float) -> float:
	# Preserve the deep bridge gorge and the ascent shelf, feather only the safe-side transition.
	if z < -112.0 or (z < -48.0 and z > -74.0):return 1.0
	if z < -106.0:return smoothstep(0.0,6.0,-z-106.0)
	if z < -74.0 and z > -79.0:return 1.0-smoothstep(0.0,5.0,-z-74.0)
	if z < -44.0 and z >= -48.0:return smoothstep(0.0,4.0,-z-44.0)
	return 0.0

func cave_shelf_width(z:float) -> float:
	# Entrances and interior galleries are broad side pockets, but the outer ascent remains narrow.
	var depth:float=-z
	var envelope:float=smoothstep(113.0,118.0,depth)*(1.0-smoothstep(150.0,154.0,depth))
	return 2.75+envelope*(4.35+0.45*sin((depth-118.0)*0.42))

func original_height(x:float,z:float) -> float:
	var d:float=absf(x-path_x(z))
	var y:float=road_y(z)
	if d < 2.75:return y
	var f:float=smoothstep(2.75,8.0,d)
	# The original road/shelf, village foundation heights and castle seam are retained.
	var inherited:float=y+f*(0.3+sin(x*0.34+z*0.23)*0.67+cos(x*0.21-z*0.31)*0.56)
	var cave_width:float=cave_shelf_width(z)
	var cliff_d:float=maxf(0.0,d-(cave_width-2.75))
	var cliff_f:float=smoothstep(2.75,8.0,cliff_d)
	var shelf_wave:float=0.12*sin(x*0.35+z*0.29)*smoothstep(2.75,5.0,d)*smoothstep(2.75,4.6,cave_width)
	var cliff:float=y+shelf_wave-cliff_f*(7.0+minf(cliff_d,22.0)*0.68)
	var steep:float=_cliff_weight(z)
	var first:float=lerpf(inherited,cliff,steep)
	if d<10.75 or z<=-202.0:return first
	# Broad, smoothly traversable hills and shallow mossy hollows beyond the old lane.
	var meadow:float=1.6+2.1*sin(x*0.085+z*0.059)+1.9*cos(z*0.046-x*0.068)+0.52*sin(x*0.21+z*0.16)
	var grass_h:float=first+smoothstep(10.75,30.0,d)*meadow
	var ravine_bank:float=cliff+smoothstep(22.0,50.0,d)*(4.8+3.3*sin(x*0.094+z*0.048)+2.4*cos(z*0.084-x*0.059))
	var broad:float=lerpf(grass_h,ravine_bank,steep)
	# Shallow side stream bed on a distant valley edge, never intersects main road.
	var side_center:float=path_x(z)+(30.5+2.0*sin(z*0.11))*(1.0 if z>-49.0 else -1.0)
	var stream_f:float=exp(-pow(absf(x-side_center)/3.6,2.0))
	broad-=stream_f*1.16*(1.0-steep)
	# Layered rocky ridges beyond the walkable hills. Heights stay varied, not a uniform skirt.
	var ridge:float=0.60*(1.0-absf(sin(z*0.061+d*0.041)))+0.27*(1.0-absf(sin(d*0.12-z*0.083)))+0.13*absf(sin(z*0.25+d*0.19))
	var mountain_f:float=smoothstep(44.0,84.0,d)*(1.0-0.64*smoothstep(142.0,190.0,d))
	var distant:float=mountain_f*(6.5+pow(ridge,1.4)*28.0+3.5*sin(x*0.043-z*0.03))
	# Keep the exact inherited terrain at the existing -210 m streamed-kingdom seam.
	var seam_f:float=1.0-smoothstep(188.0,202.0,-z)
	return lerpf(first,broad+distant,seam_f)

func height_at(x: float, z: float) -> float:
	if is_instance_valid(kingdom) and z < -202.0:return kingdom.height_at(x,z)
	if is_instance_valid(terrain_fill) and is_instance_valid(terrain_mesh) and z>=-210.0 and z<=26.0 and absf(x-path_x(z))>2.75 and absf(x-path_x(z))<64.0:
		return terrain_fill.mesh_height(x,z)+0.04
	return original_height(x,z)

func exploration_limit(z:float) -> float:
	# Broad legal village/forest slopes only; no new lateral walkability across cliff/bridge.
	if z < -112.0:return cave_shelf_width(z)-0.10
	if z < -48.0 and z > -74.0:return 2.65
	if z>=-48.0:
		var near_gorge:float=1.0-smoothstep(40.0,48.0,-z)
		return 2.65+25.35*near_gorge
	if z<=-74.0 and z>=-112.0:
		var start:float=smoothstep(74.0,79.0,-z)
		var finish:float=1.0-smoothstep(105.0,112.0,-z)
		return 2.65+22.85*start*finish
	return 11.0

func legal_position(p: Vector3) -> bool:
	if is_instance_valid(kingdom) and p.z < -202.0:return kingdom.legal_position(p)
	if p.z > 10.0 or p.z < -202.0:return false
	var d:float=absf(p.x-path_x(p.z))
	if d>exploration_limit(p.z):return false
	for o in obstacles:
		if Vector2(p.x-o.x,p.z-o.y).length()<o.z:return false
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
	l.set_meta("base_energy",energy)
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
	terrain_fill=OriginalTerrain.new()
	add_child(terrain_fill)
	terrain_fill.build_ground(self)
	terrain_mesh=terrain_fill.terrain_mesh

func make_environment() -> void:
	var env := WorldEnvironment.new()
	atmosphere=Environment.new()
	atmosphere.background_mode=Environment.BG_SKY
	var sky:=Sky.new()
	var pano:=PanoramaSkyMaterial.new()
	pano.panorama=load("res://assets/sky/cosmos.jpg")
	pano.energy_multiplier=1.16
	sky.sky_material=pano
	atmosphere.sky=sky
	atmosphere.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	atmosphere.ambient_light_color=Color(0.31,0.24,0.61)
	atmosphere.ambient_light_energy=0.63
	atmosphere.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	atmosphere.tonemap_exposure=1.08
	atmosphere.fog_enabled=true
	atmosphere.fog_light_color=Color(0.085,0.060,0.27)
	atmosphere.fog_density=0.009
	atmosphere.fog_sky_affect=0.0
	env.environment=atmosphere
	add_child(env)
	var blue:=DirectionalLight3D.new()
	blue.rotation_degrees=Vector3(-51,-35,0)
	blue.light_color=Color(0.59,0.73,1.0)
	blue.light_energy=1.55
	blue.shadow_enabled=true
	blue.directional_shadow_max_distance=34.0
	add_child(blue)
	moon_light=blue
	var edge:=DirectionalLight3D.new()
	edge.rotation_degrees=Vector3(-35,144,0)
	edge.light_color=Color(0.43,0.25,0.92)
	edge.light_energy=0.68
	add_child(edge)
	storm_light=DirectionalLight3D.new()
	storm_light.rotation_degrees=Vector3(-60,25,0)
	storm_light.light_color=Color(0.65,0.72,1.0)
	storm_light.light_energy=0.0
	add_child(storm_light)

func water_material(pond: bool) -> ShaderMaterial:
	if ripple_shader == null:
		ripple_shader=Shader.new()
		ripple_shader.code="""shader_type spatial;
render_mode cull_disabled;
uniform bool puddle = false;
void fragment(){
    vec2 uv=UV;
    vec2 xy=(uv-vec2(0.5))*2.0;
    float border=dot(xy,xy)+0.065*sin(xy.x*13.0)*sin(xy.y*15.0);
    if(puddle && border>1.0){discard;}
    float t=TIME;
    float a=sin(uv.x*57.0+uv.y*25.0+t*1.65);
    float b=sin(uv.y*75.0-uv.x*14.0-t*1.04+sin(uv.x*19.0)*1.4);
    float c=sin(uv.x*103.0+uv.y*91.0+t*2.45);
    float r=clamp(a*b*0.7+c*0.18,0.0,1.0);
    vec3 n=normalize(NORMAL+vec3(a*0.062,b*0.04,c*0.044));
    float fresnel=pow(1.0-clamp(abs(dot(n,normalize(VIEW))),0.0,1.0),3.0);
    vec3 base=mix(vec3(0.018,0.038,0.095),vec3(0.035,0.19,0.19),fresnel);
    vec3 sheen=mix(vec3(0.075,0.26,0.62),vec3(0.045,0.66,0.39),smoothstep(-0.25,0.9,a));
    float glint=pow(r,4.0)*(0.52+0.48*fresnel);
    ALBEDO=base+sheen*glint*0.43;
    EMISSION=base*0.23+sheen*glint*0.18;
    ROUGHNESS=0.24+0.17*abs(b);
    SPECULAR=0.72;
    NORMAL=n;
}
"""
	var mat:=ShaderMaterial.new()
	mat.shader=ripple_shader
	mat.set_shader_parameter("puddle",pond)
	return mat

func make_river(z: float) -> void:
	var water:=MeshInstance3D.new()
	var m:=PlaneMesh.new()
	m.size=Vector2(70,18)
	water.mesh=m
	water.material_override=water_material(false)
	add_child(water)
	water.position=Vector3(path_x(z),road_y(z)-5.8,z)

func make_puddle(z:float,side:float,stretch:float) -> void:
	var p:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(stretch,stretch*0.54)
	p.mesh=plane
	p.material_override=water_material(true)
	p.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	p.position=Vector3(path_x(z)+side*1.55,road_y(z)+0.075,z)
	p.rotation.y=0.38*side
	puddles.append(p)

func make_noise_normal() -> ImageTexture:
	# A small, tileable original procedural detail normal for damp masonry.
	var img:=Image.create(64,64,false,Image.FORMAT_RGB8)
	for y in range(64):
		for x in range(64):
			var u:float=float(x)*TAU/64.0
			var v:float=float(y)*TAU/64.0
			var dx:float=cos(u*7.0+sin(v*5.0))*0.13+cos(u*13.0-v*9.0)*0.055
			var dy:float=cos(v*8.0+sin(u*3.0))*0.13+sin(v*11.0+u*6.0)*0.05
			var n:=Vector3(dx,dy,1.0).normalized()
			img.set_pixel(x,y,Color(n.x*0.5+0.5,n.y*0.5+0.5,n.z*0.5+0.5))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func stone_finish(n:Node3D,wet:bool=false) -> void:
	if not n:return
	for obj in n.find_children("*","MeshInstance3D",true,false):
		if not obj is MeshInstance3D:continue
		var mesh_instance:=obj as MeshInstance3D
		if not mesh_instance.mesh:continue
		for idx in range(mesh_instance.mesh.get_surface_count()):
			var original:=mesh_instance.get_active_material(idx)
			if not original is StandardMaterial3D:continue
			var name_lower:String=original.resource_name.to_lower()
			if not (name_lower.contains("stone") or name_lower.contains("masonry") or name_lower.contains("limestone") or name_lower.contains("cobble") or name_lower.contains("cliffrock") or name_lower.contains("moss")):continue
			var key:String=str(original.get_instance_id())+str(wet)
			if not surface_amendments.has(key):
				var upgraded:=original.duplicate() as StandardMaterial3D
				upgraded.roughness=0.62 if wet else 0.84
				upgraded.metallic=0.0
				upgraded.metallic_specular=0.46 if wet else 0.22
				upgraded.normal_enabled=true
				upgraded.normal_texture=normal_map
				upgraded.normal_scale=0.22 if wet else 0.12
				upgraded.albedo_color=Color(0.84,0.91,0.97) if wet else Color(0.83,0.9,0.85)
				surface_amendments[key]=upgraded
			mesh_instance.set_surface_override_material(idx,surface_amendments[key])

func camera_house_proxy(h:Node3D) -> void:
	if not h:return
	# Camera mask 2 only; no movement collider on the road or doorway.
	var body:=StaticBody3D.new()
	body.name="CameraHouseWall"
	body.collision_layer=3
	body.collision_mask=0
	var shape:=CollisionShape3D.new()
	var bounds:=BoxShape3D.new()
	bounds.size=Vector3(4.50,4.75,3.58)
	shape.shape=bounds
	body.add_child(shape)
	h.add_child(body)
	shape.position=Vector3(0,2.375,0)

func street_material(kind:String) -> StandardMaterial3D:
	if detail_materials.has(kind):return detail_materials[kind]
	var material:=StandardMaterial3D.new()
	match kind:
		"iron":
			material.albedo_color=Color(0.14,0.16,0.19)
			material.metallic=0.52
			material.roughness=0.72
		"wood":
			material.albedo_color=Color(0.28,0.18,0.10)
			if ResourceLoader.exists("res://assets/sky/rock.jpg"):material.albedo_texture=load("res://assets/sky/rock.jpg")
			material.roughness=0.94
		"amber":
			material.albedo_color=Color(1.0,0.58,0.20)
			material.emission_enabled=true
			material.emission=Color(1.0,0.35,0.07)
			material.emission_energy_multiplier=1.4
		"emerald":
			material.albedo_color=Color(0.08,0.68,0.41)
			material.emission_enabled=true
			material.emission=Color(0.02,0.65,0.25)
			material.emission_energy_multiplier=0.8
		"cloth":
			material.albedo_color=Color(0.31,0.06,0.36)
			material.cull_mode=BaseMaterial3D.CULL_DISABLED
			material.roughness=0.99
		"gold":
			material.albedo_color=Color(0.5,0.34,0.09)
			material.metallic=0.22
			material.roughness=0.65
		_:
			material.albedo_color=Color(0.2,0.2,0.23)
	detail_materials[kind]=material
	return material

func prop_box(parent:Node3D,p:Vector3,size:Vector3,mat:String,angle:float=0.0)->MeshInstance3D:
	var inst:=MeshInstance3D.new()
	var geo:=BoxMesh.new()
	geo.size=size
	inst.mesh=geo
	inst.material_override=street_material(mat)
	inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	inst.position=p
	inst.rotation.z=angle
	return inst

func prop_cylinder(parent:Node3D,p:Vector3,top:float,bottom:float,h:float,mat:String)->MeshInstance3D:
	var inst:=MeshInstance3D.new()
	var geo:=CylinderMesh.new()
	geo.top_radius=top
	geo.bottom_radius=bottom
	geo.height=h
	geo.radial_segments=8
	inst.mesh=geo
	inst.material_override=street_material(mat)
	inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(inst)
	inst.position=p
	return inst

func make_lantern(x:float,z:float,emerald:bool=false) -> void:
	var prop:=Node3D.new()
	add_child(prop)
	prop.position=Vector3(x,height_at(x,z),z)
	var side:=signf(x-path_x(z))
	prop_box(prop,Vector3(0,1.44,0),Vector3(0.10,2.88,0.10),"iron")
	prop_box(prop,Vector3(-side*0.29,2.83,0),Vector3(0.66,0.09,0.1),"iron")
	prop_box(prop,Vector3(-side*0.54,2.57,0),Vector3(0.055,0.45,0.055),"iron")
	var mid:=Vector3(-side*0.54,2.25,0)
	prop_cylinder(prop,mid,0.15,0.17,0.38,"emerald" if emerald else "amber")
	prop_cylinder(prop,mid+Vector3(0,0.25,0),0.10,0.22,0.15,"iron")
	prop_cylinder(prop,mid-Vector3(0,0.25,0),0.20,0.14,0.11,"iron")
	for sx in [-1.0,1.0]:
		for sz in [-1.0,1.0]:
			prop_box(prop,mid+Vector3(sx*0.125,0,sz*0.125),Vector3(0.026,0.44,0.026),"iron")
	light_at(prop.position+mid,Color(0.15,1.0,0.40) if emerald else Color(1.0,0.53,0.16),1.35,5.6)
	street_props.append(prop)
	scenery.append(prop)

func make_market_props(x:float,z:float,with_banner:bool) -> void:
	var prop:=Node3D.new()
	add_child(prop)
	prop.position=Vector3(x,height_at(x,z),z)
	var side:=signf(x-path_x(z))
	# Small bevelled-silhouette cask, iron straps, wooden cargo crate.
	prop_cylinder(prop,Vector3(0,0.27,0),0.36,0.28,0.54,"wood")
	prop_cylinder(prop,Vector3(0,0.66,0),0.30,0.36,0.28,"wood")
	for yy in [0.12,0.43,0.76]:prop_cylinder(prop,Vector3(0,yy,0),0.365 if yy==0.43 else 0.318,0.365 if yy==0.43 else 0.318,0.05,"iron")
	prop_box(prop,Vector3(side*0.6,0.31,0.66),Vector3(0.55,0.62,0.55),"wood")
	prop_box(prop,Vector3(side*0.6,0.31,0.36),Vector3(0.07,0.76,0.04),"iron",0.67)
	if with_banner:
		prop_box(prop,Vector3(0,1.55,-0.45),Vector3(0.075,3.1,0.075),"iron")
		prop_box(prop,Vector3(-side*0.22,2.85,-0.45),Vector3(0.56,0.055,0.06),"gold")
		var banner:=MeshInstance3D.new()
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var a:=Vector3(-0.49,2.8,-0.45)
		var b:=Vector3(0.05,2.8,-0.45)
		var c:=Vector3(0.05,1.75,-0.48)
		var d:=Vector3(-0.49,1.75,-0.42)
		var e:=Vector3(-0.22,1.52,-0.45)
		for v in [a,b,c,a,c,d,d,c,e]:st.add_vertex(v)
		st.generate_normals()
		banner.mesh=st.commit()
		banner.material_override=street_material("cloth")
		prop.add_child(banner)
		if side<0: banner.rotation.y=PI
	street_props.append(prop)
	scenery.append(prop)

func make_sign(z:float,title:String,side:float=1.0) -> void:
	var prop:=Node3D.new()
	add_child(prop)
	prop.position=Vector3(path_x(z)+side*3.55,height_at(path_x(z)+side*3.55,z),z)
	prop_box(prop,Vector3(0,0.85,0),Vector3(0.13,1.7,0.14),"wood")
	prop_box(prop,Vector3(0,1.48,0),Vector3(1.32,0.46,0.10),"wood")
	var label:=Label3D.new()
	label.text=title
	label.font_size=34
	label.outline_size=6
	label.modulate=Color(0.95,0.78,0.42)
	label.outline_modulate=Color(0.04,0.02,0.08)
	label.pixel_size=0.0035
	prop.add_child(label)
	label.position=Vector3(0,1.49,0.067)
	scenery.append(prop)

func add_villager(z:float,side:float,variant:int) -> void:
	var x:float=path_x(z)+side*3.58
	var scale_factor:float=0.84+0.055*variant
	var citizen_path:="res://assets/actors/villager.glb" if ResourceLoader.exists("res://assets/actors/villager.glb") else "res://assets/actors/wizard.glb"
	var n:=model(citizen_path,Vector3(x,height_at(x,z),z),Vector3.ONE*scale_factor,side*PI/2)
	if not n:return
	n.name="FriendlyVillager_%d"%variant
	# No combat actor, health, pursuit, colliders or route obstacle; visual citizens only.
	for child in n.find_children("*","MeshInstance3D",true,false):
		if child.name.contains("Potion bottle") or child.name.contains("Staff") or child.name.contains("spellstone") or child.name.contains("Gnarled"):child.hide()
		if child is MeshInstance3D and child.mesh:
			for idx in range(child.mesh.get_surface_count()):
				var orig:Material=child.get_active_material(idx)
				if orig is StandardMaterial3D:
					var nm:String=orig.resource_name.to_lower()
					if nm.contains("wool") or nm.contains("velvet"):
						var copy:=orig.duplicate() as StandardMaterial3D
						var palette:=[Color(0.78,0.95,0.82),Color(0.9,0.65,0.75),Color(0.75,0.76,1.0),Color(0.95,0.86,0.65)]
						copy.albedo_color=palette[variant%4]
						child.set_surface_override_material(idx,copy)
	var driver=load("res://combat/rig_driver.gd").new().bind(n)
	villagers.append({"node":n,"x":x,"z":z,"side":side,"phase":float(variant)*1.73,"pace":0.72 if variant%2==0 else 0.2,"scale":scale_factor,"rig":driver})

func build_cave() -> void:
	# Traverse the existing ascent centerline, not a replacement level.
	# Entrance -112..-128; inner cave -128..-155. The entire 5.3 m corridor remains open.
	for i in range(8):
		var z:float=-114.5-float(i)*5.3
		for side in [-1.0,1.0]:
			var x:float=path_x(z)+side*(12.1+0.38*sin(float(i)*1.1))
			var side_wall:=model("res://assets/world/cliff.glb",Vector3(x,road_y(z)-4.2,z),Vector3(1.05,1.52,1.38),side*0.05)
			stone_finish(side_wall)
		if i<7:
			# Overlap the original rock vault only inside the broadened cave. No collision in the walking pocket.
			var roof:=model("res://assets/world/cliff.glb",Vector3(path_x(z)+7.8,road_y(z)+9.2,z),Vector3(0.65,1.97,1.18),0)
			if roof:roof.rotation.z=PI/2.0
		if i%2==0:
			light_at(Vector3(path_x(z)+2.0,road_y(z)+2.4,z),Color(0.14,0.70,0.50),1.1,7)
			land_model("mushroom",path_x(z)-5.2,z,1.3,0,0.0)

func make_motes() -> void:
	motes=MultiMeshInstance3D.new()
	motes.name="DriftingAstralMotes"
	var mult:=MultiMesh.new()
	mult.transform_format=MultiMesh.TRANSFORM_3D
	mult.use_colors=true
	var geo:=SphereMesh.new()
	geo.radius=0.034
	geo.height=0.068
	geo.radial_segments=5
	geo.rings=2
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo=true
	mat.albedo_color=Color(1.0,1.0,1.0)
	geo.material=mat
	mult.mesh=geo
	mult.instance_count=64
	motes.multimesh=mult
	motes.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(motes)
	for i in range(64):
		mote_offsets.append(Vector3(rng.randf_range(-8,8),rng.randf_range(0.4,6.0),rng.randf_range(-15,15)))
		mote_phase.append(rng.randf_range(0,TAU))
		mult.set_instance_color(i,Color(0.28,0.86,0.63) if i%4==0 else (Color(0.92,0.6,0.28) if i%5==0 else Color(0.48,0.56,0.98)))
	motes.custom_aabb=AABB(Vector3(-14,-10,-17),Vector3(28,28,34))

func set_quality(level:String) -> void:
	quality=level.to_lower()
	if not ["low","medium","high"].has(quality):quality="medium"
	if moon_light:
		moon_light.shadow_enabled=quality!="low"
		moon_light.directional_shadow_max_distance=18.0 if quality=="low" else (34.0 if quality=="medium" else 48.0)
	if motes and motes.multimesh:
		motes.multimesh.visible_instance_count=18 if quality=="low" else (36 if quality=="medium" else 64)
	for material in surface_amendments.values():
		if is_instance_valid(material):material.normal_enabled=quality!="low"
	if is_instance_valid(terrain_fill):terrain_fill.set_quality(quality)

func get_map_pins() -> Array:
	var pins:Array=map_pins.duplicate(true)
	if is_instance_valid(kingdom):pins.append_array(kingdom.get_map_pins())
	return pins

func build() -> void:
	rng.seed=708
	normal_map=make_noise_normal()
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
		var segment_a:=Vector3(path_x(z+2),road_y(z+2),z+2)
		var segment_b:=Vector3(path_x(z-2),road_y(z-2),z-2)
		var segment_scale:float=segment_a.distance_to(segment_b)*1.035/4.0
		var road:=model("res://assets/world/cobble.glb",p,Vector3(1.36,0.75,segment_scale),yaw)
		if road:
			road.rotation.x=atan2(road_y(z-2)-road_y(z+2),Vector2(segment_b.x-segment_a.x,segment_b.z-segment_a.z).length())
			stone_finish(road,true)
	for z in [-51.5,-60.5,-69.5]:
		var bx:=path_x(z)
		var bridge:=model("res://assets/world/bridge.glb",Vector3(bx,road_y(z)-3.0,z),Vector3.ONE)
		stone_finish(bridge,true)
	# Village on either side of the main road. Face the lane, not the player.
	for i in range(6):
		var z: float=1.0-i*7.0
		for side in [-1.0,1.0]:
			var x: float=path_x(z)+side*(6.0+rng.randf_range(-0.3,0.7))
			if i==2 and side==1.0:
				var shop:=land_model("potion_shop",x,z,1.35,PI/2)
				if shop:solid_proxy(shop,Vector3(4.12,1.80,2.72),Vector3(0,0.9,0))
				alchemist=model("res://assets/actors/mage.glb",Vector3(x-1.55,road_y(z),z-0.4),Vector3.ONE,PI/2,false)
				light_at(Vector3(x-2,road_y(z)+1.6,z),Color(0.12,0.92,0.47),1.8,6.0)
				continue
			var h:=land_model("house",x,z,rng.randf_range(0.86,1.20),side*PI/2.0+rng.randf_range(-0.12,0.12))
			stone_finish(h)
			camera_house_proxy(h)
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
		if gate:
			landmarks.append(gate)
			stone_finish(gate)
	var keep:=model("res://assets/world/cathedral.glb",Vector3(path_x(-205),road_y(-205)-0.7,-205),Vector3.ONE,0)
	if keep:
		landmarks.append(keep)
		stone_finish(keep)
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
		if z<-113.0 and z>-155.0:x=path_x(z)+side*maxf(14.4,absf(x-path_x(z)))
		land_model("cliff",x,z,rng.randf_range(1.1,1.8),rng.randf_range(-PI,PI),-1.1)
	for i in range(5):
		var z:float=-198.0+(i%2)*4
		var x:float=path_x(z)+(i-2)*7.0
		land_model("tower",x,z,1.65 if i==2 else 1.4,PI)
	# Safe town visual population and unobstructed street dressings.
	for idx in range(4):
		add_villager(-4.0-float(idx)*8.2,-1.0 if idx%2==0 else 1.0,idx)
	for idx in range(5):
		var street_z:float=0.0-float(idx)*8.3
		var side:float=-1.0 if idx%2==0 else 1.0
		make_lantern(path_x(street_z)+side*3.82,street_z,idx==2)
		make_market_props(path_x(street_z+1.75)-side*4.4,street_z+1.75,idx%2==0)
	for z in [3.2,-7.6,-18.4,-31.1,-82.2,-96.4,-126.5,-139.3]:
		make_puddle(z,1.0 if int(absf(z))%2==0 else -1.0,1.8+0.35*sin(z))
	make_sign(2.1,"THORNWICK")
	make_sign(-40.5,"HELIAC BRIDGE",-1)
	make_sign(-80.3,"OUTER FOREST",1)
	make_sign(-105.5,"CAVERN",-1)
	build_cave()
	make_motes()
	set_quality(quality)
	sun=model("res://assets/cosmic/sun.glb",Vector3(-11,18,-57),Vector3.ONE*2.25,0,false)
	moon=model("res://assets/cosmic/moon.glb",Vector3(24,24,-111),Vector3.ONE*2.5,0,false)
	if sun:
		landmarks.append(sun)
		animate_flame(sun)
	var old_tree:=model("res://assets/cosmic/face_tree.glb",Vector3(-10.3,0.3,-26),Vector3.ONE*1.0,0.25)
	if old_tree:landmarks.append(old_tree)
	if moon: landmarks.append(moon)
	if is_instance_valid(terrain_fill):terrain_fill.decorate()

func update_realm(dt: float, camera_pos: Vector3) -> void:
	time+=dt
	if is_instance_valid(terrain_fill):terrain_fill.update_visibility(camera_pos)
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
	var nearby:Array[Dictionary]=[]
	var light_range:float=16.0 if quality=="low" else (24.0 if quality=="medium" else 31.0)
	var max_lights:int=4 if quality=="low" else (7 if quality=="medium" else 11)
	for l in lights:
		var difference:float=l.position.distance_to(camera_pos)
		l.visible=false
		if difference<light_range:nearby.append({"light":l,"distance":difference})
	nearby.sort_custom(func(a,b):return a.distance<b.distance)
	for i in range(mini(max_lights,nearby.size())):
		var l:OmniLight3D=nearby[i].light
		l.visible=true
		var base:float=l.get_meta("base_energy",1.25)
		l.light_energy=base*(0.94+0.06*sin(time*4.2+l.position.z))
	# Quality-bound culling preserves landmark silhouettes and limits draw calls.
	var draw:float=44.0 if quality=="low" else (64.0 if quality=="medium" else 92.0)
	for n in scenery:
		n.visible=absf(n.position.z-camera_pos.z)<(100.0 if n in landmarks else draw)
	for p in puddles:
		p.visible=p.position.distance_to(camera_pos)<(13.0 if quality=="low" else 24.0)
	for v in villagers:
		var n:Node3D=v.node
		if not is_instance_valid(n):continue
		n.visible=absf(n.position.z-camera_pos.z)<(16.0 if quality=="low" else 27.0)
		if n.visible:
			var z:float=v.z+sin(time*0.43+v.phase)*v.pace
			n.position.z=z
			n.position.x=path_x(z)+v.side*3.58
			n.position.y=height_at(n.position.x,z)+0.012*sin(time*3.2+v.phase)
			n.rotation.y=v.side*PI/2+sin(time*0.5+v.phase)*0.16
			if v.rig and v.rig.is_skeletal():
				var stride:float=cos(time*0.43+v.phase)*v.pace*0.43
				n.rotation.y=0.0 if stride<0 else PI
				v.rig.locomotion(absf(stride))
	if motes:
		var cloud_center:=Vector3(camera_pos.x,road_y(camera_pos.z),camera_pos.z)
		motes.position=cloud_center
		for i in range(motes.multimesh.visible_instance_count):
			var ph:float=mote_phase[i]
			var base:Vector3=mote_offsets[i]
			var p:Vector3=base+Vector3(sin(time*0.65+ph)*0.6,sin(time*1.05+ph)*0.34,cos(time*0.5+ph)*0.9)
			var f:float=0.78+0.33*sin(time*2.0+ph)
			motes.multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*f),p))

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


func solid_proxy(parent:Node3D,dimensions:Vector3,center:Vector3)->void:
	var body:=StaticBody3D.new()
	body.name="SolidShopOrProp"
	body.collision_layer=3
	body.collision_mask=0
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=dimensions
	shape.shape=box
	parent.add_child(body)
	body.add_child(shape)
	shape.position=center
