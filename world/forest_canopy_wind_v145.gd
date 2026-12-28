extends RefCounted
## One shared material per existing forest system; no new meshes, instances,
## collision, atlas lookup or render submissions. Only near-canopy LODs.
const SHADER=preload("res://world/shaders/forest_canopy_wind_v145.gdshader")

static func make(original:StandardMaterial3D)->ShaderMaterial:
 var m:=ShaderMaterial.new()
 m.shader=SHADER
 m.set_shader_parameter("twig_atlas",original.albedo_texture)
 m.set_shader_parameter("leaf_tint",original.albedo_color)
 m.set_shader_parameter("daylight",1.)
 return m

static func permitted(realm:Node3D,requested:bool)->bool:
 return requested and is_instance_valid(realm) and realm.quality!="low" and not (realm.mobile_scene and realm.perf_tier>=2)

static func clock(m:ShaderMaterial,original:StandardMaterial3D,t:float,day:float)->void:
 if not is_instance_valid(m) or not is_instance_valid(original):return
 m.set_shader_parameter("wind_clock",t)
 m.set_shader_parameter("daylight",clampf(day,0.,1.))
 m.set_shader_parameter("leaf_tint",original.albedo_color)
