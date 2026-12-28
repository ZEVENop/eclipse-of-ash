extends Node


const SKY_DAY: String = "res://assets/sky/day_clouds.jpg"
const SKY_NIGHT: String = "res://assets/sky/galaxy_night.jpg"
var environment: Environment
var primary: DirectionalLight3D
var fill: DirectionalLight3D
var sky_shader: ShaderMaterial
var sky: Sky
var hour: float = 22.7
var day_count: int = 0
var cycle_seconds: float = 360.0
var daylight: float = 0.0
var twilight: float = 0.0
var solar_elevation: float = -0.35
var time: float = 0.0
var enabled: bool = true
var phase_override: bool = false
var lantern_multiplier: float = 1.0
var phase_name: String = "NIGHT"
var last_cam: = Vector3.ZERO
var sun_node: Node3D
var moon_node: Node3D
const BODY_DISTANCE: = 310.0
var solar_direction: = Vector3(0, 0.7, - 0.7).normalized()
var lunar_direction: = Vector3(0.2, 0.6, - 0.7).normalized()


var state_timer: float = 0.0
var daylight_art_v45:bool=true

func build(env: Environment, key: DirectionalLight3D, edge: DirectionalLight3D) -> void :
	environment = env
	primary = key
	fill = edge
	sky = existing_or_new_sky()
	var shader: = Shader.new()
	shader.code = "shader_type sky;\nuniform sampler2D galaxy:source_color,filter_linear_mipmap,repeat_enable;\nuniform sampler2D clouds:source_color,filter_linear_mipmap,repeat_enable;\nuniform float daylight:hint_range(0.0,1.0)=0.0;\nuniform float twilight:hint_range(0.0,1.0)=0.0;\nuniform float cosmic_strength:hint_range(0.0,1.0)=0.3;\nuniform float day_art:hint_range(0.0,1.0)=1.0;\nuniform vec3 sun_direction=vec3(-0.25,0.1,-1.0);\nvoid sky(){\n\tvec2 uv=SKY_COORDS;\n\tvec3 night=texture(galaxy,uv).rgb;\n\t// 90s-style nocturnal chiaroscuro: black celestial void, cobalt /\n\t// amethyst haze, and stars stand apart rather than one diffuse wash.\n\tnight=pow(max(night,vec3(.001)),vec3(1.10));\n\tfloat night_luma=dot(night,vec3(.22,.63,.15));\n\tvec3 starlight=vec3(pow(max(night_luma,0.),2.2))*.27;\n\tvec3 quiet_night=mix(vec3(night_luma),night,.28)*vec3(.54,.67,.85)*.52+starlight;\n\tvec3 astral_night=night*vec3(.76,.83,1.0)*.76;\n\tnight=mix(quiet_night,astral_night,cosmic_strength);\n\tvec3 clouds_rgb=texture(clouds,uv).rgb;\n\tfloat cloud_luma=dot(clouds_rgb,vec3(.22,.63,.15));\n\tvec3 day=mix(vec3(cloud_luma),clouds_rgb,.40)*vec3(.94,.95,.94)*.78;\n\t// Cold silver-blue overcast: a dark fantasy daylight palette, with readable contrast.\n\tvec3 silver_day=mix(vec3(pow(max(cloud_luma,.001),1.06)),clouds_rgb,.58)*vec3(.80,.91,1.04)*.68;\n\tday=mix(day,silver_day,day_art);\n\tfloat near_horizon=exp(-abs(EYEDIR.y)*5.6);\n\tvec2 az=EYEDIR.xz/max(length(EYEDIR.xz),0.0001);\n\tvec2 solar_az=sun_direction.xz/max(length(sun_direction.xz),0.0001);\n\tfloat solar_side=pow(max(dot(az,solar_az),0.0),2.2);\n\tfloat sun_alignment=max(dot(EYEDIR,normalize(sun_direction)),0.0);\n\tfloat disc_scatter=pow(sun_alignment,75.0);\n\tfloat outer_halo=pow(sun_alignment,9.0);\n\tvec3 dawn=vec3(0.73,0.27,0.095)*near_horizon*(0.27+0.73*solar_side);\n\tdawn+=vec3(0.20,0.075,0.17)*near_horizon*(1.0-solar_side)*0.42;\n\tvec3 horizon=mix(vec3(.040,.055,.080),mix(vec3(.49,.52,.51),vec3(.35,.43,.53),day_art),daylight);\n\tvec3 color=mix(night,day,daylight);\n\tcolor=mix(color,horizon,near_horizon*mix(.38,.27,daylight)*(1.0-.44*cosmic_strength));\n\tcolor+=dawn*twilight*0.88;\n\t// A bright, neutral midday aureole and naturally warm horizon scatter.\n\tvec3 sunlight=mix(vec3(1.0,0.94,0.83),vec3(1.0,0.42,0.15),twilight);\n\tcolor+=sunlight*outer_halo*daylight*0.10;\n\tcolor+=sunlight*disc_scatter*daylight*0.25;\n\tCOLOR=color;\n}\n"






























	sky_shader = ShaderMaterial.new()
	sky_shader.shader = shader
	var night_path: = SKY_NIGHT if ResourceLoader.exists(SKY_NIGHT) else "res://assets/sky/cosmos.jpg"
	var day_path: = SKY_DAY if ResourceLoader.exists(SKY_DAY) else night_path
	sky_shader.set_shader_parameter("galaxy", load(night_path))
	sky_shader.set_shader_parameter("clouds", load(day_path))
	sky.sky_material = sky_shader


	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	environment.sky = sky
	environment.background_mode = Environment.BG_SKY
	_apply_state()

func existing_or_new_sky() -> Sky:
	if environment and environment.sky: return environment.sky
	return Sky.new()

var story_chiaroscuro:bool=false
var simple_day_grade:=false
## Only daylight illumination on the actual ground/characters. Existing
## celestial sky shader, solar/lunar orbit, fog and night lighting unchanged.
func set_simple_day_grade(on:bool)->void:
	if simple_day_grade==on:return
	simple_day_grade=on
	_apply_state()

## In the guided story, hold a darker, readable night ground-light grade.
## The original moon, sun, stars, fog, lanterns and legacy daylight stay intact.
func set_story_chiaroscuro(enabled:bool)->void:
	if story_chiaroscuro==enabled:return
	story_chiaroscuro=enabled
	_apply_state()

func set_hour(value: float) -> void :
	hour = fposmod(value, 24.0)
	_apply_state()
	_position_living_celestials()

func set_daylight_art_v45(on:bool)->void:
	daylight_art_v45=on;_apply_state()

func get_hour() -> float:
	return hour

func set_cycle_seconds(seconds: float) -> void :
	cycle_seconds = maxf(12.0, seconds)

func set_cycle_enabled(on: bool) -> void :
	enabled = on

func get_phase_name() -> String:
	return phase_name

func is_day() -> bool:
	return daylight >= 0.65

func sample_state() -> Dictionary:
	return {"hour": hour, "day_count": day_count, "phase": phase_name, "daylight": daylight, "twilight": twilight, "solar_elevation": solar_elevation, "sun_visible": sun_node.visible if is_instance_valid(sun_node) else solar_elevation >= -0.09, "moon_visible": moon_node.visible if is_instance_valid(moon_node) else solar_elevation <= 0.12, "ambient": environment.ambient_light_energy if environment else 0.0, "primary_energy": primary.light_energy if primary else 0.0, "fog_density": environment.fog_density if environment else 0.0}

func update_cycle(dt: float, camera_position: Vector3, sun: Node3D, moon: Node3D) -> void :
	time += maxf(0.0, dt)
	if enabled:
		var next_hour: = hour + maxf(0.0, dt) * 24.0 / cycle_seconds
		day_count += floori(next_hour / 24.0)
		hour = fposmod(next_hour, 24.0)
	last_cam = camera_position
	sun_node = sun
	moon_node = moon
	state_timer += dt
	if state_timer >= 0.22:
		state_timer = 0.0
		_apply_state()
	_position_living_celestials()

func _apply_state() -> void :
	var orbit: float = (hour - 6.0) / 24.0 * TAU
	solar_elevation = sin(orbit)


	daylight = smoothstep(-0.2, 0.08, solar_elevation)
	twilight = exp( - pow(solar_elevation / 0.23, 2.0))
	phase_name = "DAY" if solar_elevation > 0.17 else ("SUNRISE" if hour < 12.0 else "SUNSET") if solar_elevation >= -0.2 else "NIGHT"
	lantern_multiplier = lerpf(1.0, 0.35, daylight)
	solar_direction = _orbit_direction(orbit, false)
	lunar_direction = _orbit_direction(orbit + PI, true)
	if sky_shader:
		sky_shader.set_shader_parameter("daylight", daylight)
		sky_shader.set_shader_parameter("day_art",1.0 if daylight_art_v45 else 0.0)
		sky_shader.set_shader_parameter("twilight", twilight)
		sky_shader.set_shader_parameter("sun_direction", solar_direction)
		# Ordinary settlements are quiet; the cursed ascent and aerial ruins retain the astral skies.
		var ascent:float=smoothstep(75.0,131.0,-last_cam.z)*(1.0-smoothstep(235.0,300.0,-last_cam.z))
		var altitude:float=smoothstep(23.0,67.0,last_cam.y)
		var moon_lake:float=1.0-smoothstep(34.0,78.0,Vector2(last_cam.x+68.0,last_cam.z-132.0).length())
		var astral:float=maxf(ascent,maxf(altitude,moon_lake*.78))
		sky_shader.set_shader_parameter("cosmic_strength",lerpf(.20,.93,astral))
	if environment:
		environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR




		environment.ambient_light_color = Color(0.53, 0.58, 0.69).lerp((Color(0.59,0.64,0.72) if daylight_art_v45 else Color(0.66,0.68,0.67)), daylight)
		environment.ambient_light_energy = lerpf((0.56 if story_chiaroscuro else 0.73), (0.43 if daylight_art_v45 else 0.55), daylight)
		if simple_day_grade and daylight_art_v45:
			environment.ambient_light_color=environment.ambient_light_color.lerp(Color(.69,.73,.79),daylight)
			environment.ambient_light_energy=lerpf(environment.ambient_light_energy,.66,daylight)


		environment.fog_light_color = Color(0.067, 0.085, 0.121).lerp((Color(0.34,0.40,0.49) if daylight_art_v45 else Color(0.43,0.46,0.45)), daylight)
		environment.fog_light_color = environment.fog_light_color.lerp(Color(0.46, 0.30, 0.20), twilight * 0.20)
		var fog_base: float = lerpf(0.0061, (0.0035 if daylight_art_v45 else 0.0048), daylight)
		var owner_realm: = get_parent()


		if owner_realm and "mobile_scene" in owner_realm and owner_realm.mobile_scene:
			if owner_realm.quality == "low": fog_base *= 1.65
			elif owner_realm.quality == "medium": fog_base *= 1.25
		environment.fog_density = fog_base
		environment.tonemap_exposure = lerpf((0.94 if story_chiaroscuro else 0.97), 0.92, daylight)
	if is_instance_valid(primary):
		primary.light_color = Color(0.79, 0.86, 1.0).lerp(Color(1.0, 0.94, 0.82), daylight)
		primary.light_color = primary.light_color.lerp(Color(1.0, 0.54, 0.27), twilight * 0.5)
		primary.light_energy = lerpf((0.75 if story_chiaroscuro else 0.96), (1.48 if daylight_art_v45 else 1.32), daylight)


		var key_direction: = lunar_direction.lerp(solar_direction, daylight).normalized()
		key_direction.y = maxf(0.07, key_direction.y);key_direction = key_direction.normalized()
		primary.look_at(primary.global_position - key_direction, Vector3.UP)
	if is_instance_valid(fill):


		fill.light_color = Color(0.62, 0.67, 0.77).lerp(Color(0.72, 0.76, 0.80), daylight)
		fill.light_energy = lerpf((0.28 if story_chiaroscuro else 0.43), (0.19 if daylight_art_v45 else 0.24), daylight)
		if simple_day_grade and daylight_art_v45:fill.light_energy=lerpf(fill.light_energy,.36,daylight)
	var world:=get_parent()
	if world and world.has_method("update_simple_settlement_grade"):world.update_simple_settlement_grade(daylight)
	if world and "terrain_fill" in world and is_instance_valid(world.terrain_fill):
		world.terrain_fill.set_simple_road_daylight(daylight if simple_day_grade and daylight_art_v45 else 0.)
	if is_instance_valid(sun_node) and sun_node.has_method("set_atmospheric_state"): sun_node.set_atmospheric_state(solar_direction.y, day_count, hour)
	if is_instance_valid(moon_node) and moon_node.has_method("set_atmospheric_state"): moon_node.set_atmospheric_state(lunar_direction.y, day_count, hour)

func _orbit_direction(orbital_angle: float, lunar: bool) -> Vector3:


	var x: float = cos(orbital_angle) * ( - 0.78 if not lunar else 0.72)
	var y: float = sin(orbital_angle) * (0.72 if not lunar else 0.67)
	var z: float = - sqrt(maxf(0.05, 1.0 - x * x - y * y))
	return Vector3(x, y, z).normalized()

func _position_living_celestials() -> void :
	var orbit: float = (hour - 6.0) / 24.0 * TAU
	var sun_dir: = _orbit_direction(orbit, false)
	var moon_dir: = _orbit_direction(orbit + PI, true)
	if is_instance_valid(sun_node):
		sun_node.position = last_cam + sun_dir * BODY_DISTANCE
		sun_node.visible = sun_dir.y >= - 0.045
		sun_node.look_at(last_cam, Vector3.UP, true)
	if is_instance_valid(moon_node):
		moon_node.position = last_cam + moon_dir * BODY_DISTANCE
		moon_node.visible = moon_dir.y >= - 0.055
		moon_node.look_at(last_cam, Vector3.UP, true)
