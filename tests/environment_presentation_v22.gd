extends SceneTree
## Real realm regression for the scoped lighting/material art-direction pass.
const Gem=preload("res://world/gem_lamp.gd")
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,description:String)->void:
 print(("ENV22_PASS " if ok else "ENV22_FAIL ")+description)
 if not ok:failures+=1
func run()->void:
 var r:Node3D=load("res://world/realm.gd").new()
 root.add_child(r);r.build()
 r.day_night.set_cycle_enabled(false)
 r.set_quality("medium")
 var camp:=Vector3(r.path_x(5),r.road_y(5)+1.6,5)
 r.set_time_of_day(23.0);r.update_realm(.25,camp)
 var sky:ShaderMaterial=r.day_night.sky_shader
 var quiet:float=sky.get_shader_parameter("cosmic_strength")
 check(quiet<=.3,"Ordinary village receives restrained celestial atmosphere")
 check(r.atmosphere.fog_enabled and r.atmosphere.fog_density>.004 and r.atmosphere.ambient_light_energy>.45,"Night haze and readable ambient light remain active")
 var ascent:=Vector3(r.path_x(-165),r.road_y(-165)+1.6,-165)
 r.update_realm(.25,ascent)
 var cosmic:float=sky.get_shader_parameter("cosmic_strength")
 check(cosmic>.8 and cosmic>quiet+.5,"Special ascent retains vivid celestial atmosphere")
 check(r.terrain_fill.ascent_road_material.get_shader_parameter("village_stone")==0.0 and r.terrain_fill.plaza_stone_material.get_shader_parameter("village_stone")==1.0,"Ordinary cobbles and glowing road remain distinct")
 r.set_time_of_day(12.0);r.update_realm(.25,camp)
 check(r.sun.visible and not r.moon.visible and r.day_night.is_day(),"Daytime retains actual sun and daylight cycle")
 r.set_time_of_day(23.0);r.update_realm(.25,camp)
 check(r.moon.visible and not r.sun.visible and r.moon_constellation.moons.size()==3,"Night retains real moon plus original three demonic celestial sculptures")
 var normal:=0
 var magical:=0
 for p in r.puddles:
  var strength:float=p.material_override.get_shader_parameter("astral")
  if p.position.z> -45 and strength<.01:normal+=1
  if p.position.z< -45 and strength>.99:magical+=1
 check(normal==4 and magical==4,"Four ordinary puddles have restrained water; four cursed-road puddles retain magic")
 var parent:=Node3D.new();root.add_child(parent)
 var warm:MultiMeshInstance3D=Gem.decorate(parent,Vector3.ZERO,1,1,false)
 var special:MultiMeshInstance3D=Gem.decorate(parent,Vector3.ZERO,1,1,true)
 check(warm.multimesh.instance_count==60 and special.multimesh.instance_count==60 and not bool(warm.get_meta("astral_palette",true)) and bool(special.get_meta("astral_palette",false)),"Identical sixty-gem geometry, separate warm-village and enchanted palette")
 check(Gem.light_color(0.,0.).r>Gem.light_color(0.,0.).g and Gem.light_color(0.,0.).g>Gem.light_color(0.,0.).b,"Ordinary lantern light creates warm focal points")
 check(r.retro_world.floaters.size()==3 and r.retro_world.floaters[0].node.has_node("CitadelAuthenticShell"),"All floating castle geometry/colliders retained")
 var day:Dictionary=r.day_night.sample_state()
 print("ENV22_PALETTE village=",quiet," ascent=",cosmic," night ambient=",day.ambient," fog=",day.fog_density," material variants=",r.grounded_materials.size())
 print("ENV22_RESULT ",failures)
 quit(failures)
