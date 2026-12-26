extends Node3D
## Camera-relative astronomical sphere, physical photographic rock/relief or
## original photosphere simulation. One opaque mesh and one small additive halo.
## Eye/body controls directly drive subtle visible surface masks rather than
## separate floating cartoon geometry. The original dramatic moons survive
## separately in MoonConstellation.
const MOON_SHADER=preload("res://world/shaders/celestial_moon_v13.gdshader")
const SUN_SHADER=preload("res://world/shaders/celestial_sun_v13.gdshader")
const HALO_SHADER=preload("res://world/shaders/celestial_halo_v13.gdshader")
const ANGULAR_DIAMETER_DEG:=5.0
var solar:=false
var radius:=14.0
var surface:MeshInstance3D
var material:ShaderMaterial
var halo:MeshInstance3D
var halo_material:ShaderMaterial
var eye_left:Node3D
var eye_right:Node3D
var mouth:Node3D
var face_tick:=0.0

func configure(is_solar:bool,orbital_distance:float)->void:
	solar=is_solar
	name="NaturalLivingSun" if solar else "NaturalLivingMoon"
	set_meta("celestial_v13",true)
	radius=orbital_distance*tan(deg_to_rad(ANGULAR_DIAMETER_DEG*.5))
	var sphere:=SphereMesh.new()
	sphere.radius=radius;sphere.height=radius*2.0
	sphere.radial_segments=48;sphere.rings=24
	surface=MeshInstance3D.new();surface.name="SolarPhotosphere" if solar else "LunarRegolith"
	surface.mesh=sphere;surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material=ShaderMaterial.new();material.shader=SUN_SHADER if solar else MOON_SHADER
	if solar:
		material.set_shader_parameter("photosphere",load("res://assets/sky/solar_granulation_v13.jpg"))
	else:
		material.set_shader_parameter("lunar_color",load("res://assets/sky/lunar_lroc_v13.jpg"))
		material.set_shader_parameter("lunar_relief",load("res://assets/sky/lunar_lola_relief_v13.png"))
	surface.material_override=material;add_child(surface)
	halo=MeshInstance3D.new();halo.name="AtmosphericHalo"
	var quad:=QuadMesh.new();quad.size=Vector2.ONE*radius*5.0;halo.mesh=quad
	halo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Farthest side of the opaque sphere keeps transparent halo from washing
	# the photographed surface or geometry closer to the viewer.
	halo.position.z=-radius*1.03
	halo_material=ShaderMaterial.new();halo_material.shader=HALO_SHADER;halo_material.set_shader_parameter("solar",solar)
	halo.material_override=halo_material;add_child(halo)
	eye_left=Node3D.new();eye_left.name="EyeLeft";add_child(eye_left)
	eye_right=Node3D.new();eye_right.name="EyeRight";add_child(eye_right)
	mouth=Node3D.new();mouth.name="MouthPivot";add_child(mouth)

func set_atmospheric_state(altitude_y:float,day_count:int,hour:float)->void:
	if not is_instance_valid(material):return
	var warmth:=1.0-smoothstep(0.01,0.43,altitude_y)
	# Earth atmosphere introduces much weaker scattering in reflected moonlight.
	if not solar:warmth*=0.66
	material.set_shader_parameter("atmospheric_warmth",warmth)
	halo_material.set_shader_parameter("atmospheric_warmth",warmth)
	if not solar:
		# Progress true continuous synodic phase over subsequent in-game days,
		# not a crescent-to-full oscillation every few seconds.
		var lunar_age:=fposmod(float(day_count)+hour/24.0,29.53)
		var phase:=lunar_age/29.53*TAU+0.24
		material.set_shader_parameter("light_local",Vector3(sin(phase),.10,cos(phase)).normalized())
		material.set_shader_parameter("libration",0.014*sin(lunar_age/29.53*TAU))

func animate_living_face(clock:float,dt:float=0.016)->void:
	if not visible or not is_instance_valid(material):return
	# Keep controllers as real authored animation values consumed by the
	# actual material; refresh 15 Hz rather than every high-FPS physics tick.
	face_tick+=maxf(0.0,dt)
	if face_tick<.057:return
	face_tick=0.0
	var t:=clock+3.7 if solar else clock
	var closure:=pow(maxf(0.0,sin(t*.79+.33)),26.0)
	eye_left.scale.y=1.0-.96*closure
	eye_right.scale.y=eye_left.scale.y
	mouth.scale.y=.96+.12*sin(t*.63)+.03*sin(t*1.23)
	material.set_shader_parameter("eye_open",eye_left.scale.y)
	material.set_shader_parameter("gaze",Vector2(sin(t*.36)*.018,cos(t*.29)*.011))
	material.set_shader_parameter("mouth_open",mouth.scale.y)
