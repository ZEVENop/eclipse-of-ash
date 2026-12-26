extends RefCounted
## Existing original panes remain distinct: amber/gold, cobalt, plum, ruby.
## One reused local leaded texture, no transparency or light-node cost.
static func style(m:StandardMaterial3D,label:String)->void:
 var palette:=Color(1.,.74,.35)
 if label.contains("sapphire"):palette=Color(.43,.67,1.)
 elif label.contains("violet"):palette=Color(.79,.49,1.)
 elif label.contains("ruby"):palette=Color(1.,.35,.29)
 var tex:Texture2D=load("res://assets/world/gothic_leaded_glass_v22.png")
 m.albedo_texture=tex
 m.albedo_color=palette.lightened(.22)
 m.emission_enabled=true
 m.emission_texture=tex
 m.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
 m.emission=palette
 m.emission_energy_multiplier=1.15
 m.roughness=.40
 m.metallic=.08
 m.cull_mode=BaseMaterial3D.CULL_DISABLED
