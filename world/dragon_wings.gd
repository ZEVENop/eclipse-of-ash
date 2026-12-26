extends RefCounted
const Wings=preload("res://world/astral_wings.gd")
const Galaxy=preload("res://world/colossus_galaxy.gdshader")
## Broader, visibly flapping membrane span attached to the original dragon's
## skeletal shoulder area, complementing the original articulated wings.
static func attach(actor:Node3D,kind:String,size:float)->Node3D:
 var m:=ShaderMaterial.new();m.shader=Galaxy;m.set_shader_parameter("astral_atlas",load("res://assets/actors/astral_galaxy_atlas.png"))
 var primary:=Color(.35,.015,.045) if kind=="dragon" else (Color(.43,.52,.70) if kind=="dragon_frost" else Color(.025,.016,.08))
 var hot:=Color(.96,.16,.04) if kind=="dragon" else (Color(.78,.91,1.0) if kind=="dragon_frost" else Color(.20,.15,.42))
 if kind=="dragon_emerald":
  primary=Color(.035,.28,.13);hot=Color(.44,.95,.28)
 m.set_shader_parameter("tint",primary);m.set_shader_parameter("hot_tint",hot);m.set_shader_parameter("metallic_mix",.08)
 var ribs:=StandardMaterial3D.new();ribs.albedo_color=primary.darkened(.35);ribs.roughness=.65;ribs.metallic=.15;ribs.emission_enabled=true;ribs.emission=hot*.12;ribs.emission_energy_multiplier=.5
 var wings:=Wings.new();actor.add_child(wings);var h:=10.5*size
 wings.build(h,m,ribs)
 wings.position=Vector3(0,h*.60,-h*.04)
 return wings
