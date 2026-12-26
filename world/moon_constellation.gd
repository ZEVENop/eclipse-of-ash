extends Node3D
## Three-dimensional, independently sculpted lunar demons. They complement
## the physically styled primary Moon, rather than pretending that three
## fantastical inhabited crescents/coronas are astronomical bodies.
const CONFIG:Array[Dictionary]=[
	{"path":"res://assets/cosmic/moon_crescent.glb","name":"The Silver Grinning Crescent","azimuth":-0.28,"distance":236.0,"altitude":182.0,"scale":27.7,"color":Color(.39,.62,1.0),"phase":2.8},
	{"path":"res://assets/cosmic/moon_laughing.glb","name":"The Crimson Laughing Moon","azimuth":1.90,"distance":235.0,"altitude":146.0,"scale":27.1,"color":Color(.67,.22,.13),"phase":5.6},
	{"path":"res://assets/cosmic/moon_black.glb","name":"The Black Sapphire Maw","azimuth":-2.43,"distance":268.0,"altitude":130.0,"scale":25.5,"color":Color(.13,.18,.73),"phase":8.1}
]
var moons:Array[Dictionary]=[]
var clock:=0.0
var phenomena:Node3D
const ROCK_SHADER=preload("res://world/shaders/celestial_fantasy_rock_v50.gdshader")
const CORONA_SHADER=preload("res://world/shaders/celestial_fantasy_corona_v13.gdshader")

func build()->void:
	phenomena=preload("res://world/retro_sky_effects.gd").new()
	add_child(phenomena)
	phenomena.configure()
	for source in CONFIG:
		if not ResourceLoader.exists(source.path):continue
		var root:=Node3D.new();root.name=source.name.replace(" ","");add_child(root)
		var model:Node3D=load(source.path).instantiate();root.add_child(model)
		model.scale=Vector3.ONE*float(source.scale)*.82
		var pivots:Dictionary={}
		for child in model.find_children("*","MeshInstance3D",true,false):
			var m:=child as MeshInstance3D
			if not m.mesh:continue
			m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for i in range(m.mesh.get_surface_count()):
				var original:=m.get_active_material(i)
				if not original is StandardMaterial3D:continue
				var mat:=original.duplicate() as StandardMaterial3D
				mat.disable_fog=true
				var nm:=mat.resource_name.to_lower()
				if nm.contains("deep_cobalt_galaxy") or nm.contains("ice_crystal_silver") or nm.contains("black_sapphire"):
					var rocky:=ShaderMaterial.new();rocky.shader=ROCK_SHADER
					rocky.set_shader_parameter("lunar_color",load("res://assets/sky/lunar_lroc_v13.jpg"))
					rocky.set_shader_parameter("authored_surface",mat.albedo_texture)
					rocky.set_shader_parameter("lunar_relief",load("res://assets/sky/lunar_lola_relief_v13.png"))
					var kind:int=0 if source.phase<4.0 else 1 if source.phase<7.0 else 2
					rocky.set_shader_parameter("kind",kind)
					rocky.set_shader_parameter("dark_tint",Vector3(.50,.57,.82) if kind==0 else Vector3(.35,.43,.68) if kind==1 else Vector3(.34,.40,.56))
					rocky.set_shader_parameter("light_tint",Vector3(.98,.98,1.0) if kind==0 else Vector3(.90,.86,.80))
					rocky.set_shader_parameter("is_lid",String(m.name).contains("Lid"))
					m.set_surface_override_material(i,rocky)
					continue
				if nm.contains("iris"):
					mat.emission_energy_multiplier=minf(mat.emission_energy_multiplier,.38)
					mat.roughness=.43
					mat.albedo_color=Color(.78,.71,.67)
				if nm.contains("gem_facet") or nm.contains("gold_setting") or nm.contains("diamond_facets"):
					mat.emission_energy_multiplier=minf(mat.emission_energy_multiplier,.09)
					mat.roughness=.57
					mat.albedo_color=Color(.82,.85,.87)
				if nm.contains("mouth_and_pupil"):
					mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
					mat.albedo_color=Color(.010,.008,.014)
					mat.emission_enabled=false
				if nm.contains("aubergine_lips"):
					mat.albedo_color=Color(.30,.29,.32)
					mat.roughness=.93
					mat.metallic=0.0
					mat.emission_enabled=false
				if nm.contains("crescent_moon") or nm.contains("laughing_moon"):
					mat.emission_enabled=true
					mat.emission=source.color if not nm.contains("obsidian") else Color(.20,.27,.64)
					mat.emission_texture=mat.albedo_texture
					mat.emission_energy_multiplier=.52 if nm.contains("rim") else (.19 if source.phase<4 else (.35 if nm.contains("molten") else .21))
					mat.albedo_color=Color(.92,.96,1.0) if source.phase<4 else Color(.95,.90,.86)
				if nm.contains("v10_lava_corona"):
					# Keep the eclipse meaning but replace solid horn-like spikes
					# with translucent chromospheric rim/streamer plasma.
					m.hide()
				else:m.set_surface_override_material(i,mat)
		if float(source.phase)>=4.0:
			var corona:=MeshInstance3D.new();corona.name="NaturalEclipseCorona"
			var corona_quad:=QuadMesh.new();corona_quad.size=Vector2(6.85,6.85);corona.mesh=corona_quad
			# Just behind the visible forward hemisphere: preserve an actual
			# atmospheric rim at the same apparent radius despite perspective.
			corona.position.z=-.22;corona.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var corona_mat:=ShaderMaterial.new();corona_mat.shader=CORONA_SHADER
			corona_mat.set_shader_parameter("granules",load("res://assets/sky/solar_granulation_v13.jpg"))
			corona_mat.set_shader_parameter("half_eclipse",float(source.phase)<7.0)
			corona_mat.set_shader_parameter("corona_tint",Vector3(1.0,.32,.095) if float(source.phase)<7.0 else Vector3(1.0,.22,.06))
			corona.material_override=corona_mat;model.add_child(corona)
		for tag in ["EyeLeft","EyeRight","EyeLeft_UpperLid","EyeLeft_LowerLid","EyeRight_UpperLid","EyeRight_LowerLid","EyeLeft_Iris","EyeLeft_Pupil","EyeLeft_Catchlight","EyeRight_Iris","EyeRight_Pupil","EyeRight_Catchlight","MouthPivot"]:
			var part:=model.find_child(tag,true,false)
			if part is Node3D:pivots[tag]={"node":part,"position":part.position,"scale":part.scale,"rotation":part.rotation}
		root.hide()
		moons.append({"root":root,"model":model,"data":source,"pivots":pivots})

func update_moons(dt:float,camera:Vector3,hour:float,solar_elevation:float)->void:
	clock+=dt
	var night:=solar_elevation<-.12
	if is_instance_valid(phenomena):phenomena.tick(dt,camera,night)
	var phase:float=fposmod(hour-22.7+12.0,24.0)-12.0
	for m in moons:
		var source:Dictionary=m.data
		var root:Node3D=m.root
		root.visible=night
		if not night:continue
		# Distinct azimuths and modest phase-dependent drift leave a big,
		# open portion of sky around the original giant ringed moon.
		var a:float=float(source.azimuth)+phase*.043+sin(clock*.055+float(source.phase))*.035
		var h:float=float(source.altitude)+14.0*sin(phase*.16+float(source.phase)) + 1.3*sin(clock*.16)
		root.global_position=camera+Vector3(sin(a)*float(source.distance),h,-cos(a)*float(source.distance))
		root.look_at(camera,Vector3.UP,true)
		root.rotate_object_local(Vector3.FORWARD,.055*sin(clock*.12+float(source.phase)))
		_animate(m)

func _animate(m:Dictionary)->void:
	var source:Dictionary=m.data
	var p:Dictionary=m.pivots
	var t:=clock+float(source.phase)
	var closure:=pow(maxf(0.0,sin(t*.78)),32.0)
	var gaze:=Vector3(sin(t*.38)*.013,cos(t*.31)*.009,0.0)
	for eye in ["EyeLeft","EyeRight"]:
		if not p.has(eye):continue
		var state:Dictionary=p[eye];var n:Node3D=state.node
		n.scale=state.scale*Vector3(1.0,1.0-.96*closure,1.0)
		for suffix in ["_UpperLid","_LowerLid"]:
			var key:String=eye+suffix
			if not p.has(key):continue
			var lid:Dictionary=p[key]
			lid.node.position=lid.position+Vector3(0,-.095*closure if suffix=="_UpperLid" else .075*closure,0)
		for suffix in ["_Iris","_Pupil","_Catchlight"]:
			var key:String=eye+suffix
			if p.has(key):p[key].node.position=p[key].position+gaze
	if p.has("MouthPivot"):
		var mouth:Dictionary=p.MouthPivot
		var laugh:float=.94+.10*sin(t*.92)+.035*pow(maxf(0,sin(t*.50)),6)*sin(t*7)
		mouth.node.scale=mouth.scale*Vector3(1.0+.018*sin(t*.92),laugh,1.0)
