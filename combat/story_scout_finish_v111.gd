extends RefCounted
## Guided early story scouts use an alternate authored skin finish. No
## rig, mesh, pose, collision, damage or roster changes. Original override
## materials are restored on exit to legacy; all references are local.
const META="guided_scout_finish_v111"
static func apply(a:Node3D,enabled:bool)->void:
 if not is_instance_valid(a) or not is_instance_valid(a.visual):return
 if enabled==a.has_meta(META):return
 if a.rig:a.rig.begin_surface_layout_change()
 if not enabled:
  for e in a.get_meta(META,[]):
   if is_instance_valid(e.node):e.node.set_surface_override_material(e.index,e.original)
  a.remove_meta(META)
  return
 var originals:Array[Dictionary]=[]
 for n in a.visual.find_children("*","MeshInstance3D",true,false):
  if not is_instance_valid(n.mesh):continue
  for i in n.mesh.get_surface_count():
   var m:=n.get_active_material(i) as StandardMaterial3D
   if not is_instance_valid(m) or not m.resource_name in ["M_Goblin_Skin","M_Goblin_Gear"]:continue
   var v:=m.duplicate() as StandardMaterial3D
   originals.append({"node":n,"index":i,"original":n.get_surface_override_material(i),"source":m})
   if m.resource_name=="M_Goblin_Skin":
    v.albedo_texture=load("res://assets/actors/scout_weathered_skin_v111.png");v.normal_enabled=true
    v.normal_texture=load("res://assets/actors/scout_skin_pores_v111.png");v.normal_scale=.48
    v.roughness=.91;v.metallic_specular=.28
   else:
    v.albedo_color=Color(.97,.95,.94);v.roughness=.83;v.metallic_specular=.28
   v.set_meta("guided_weathered_scout",true)
   n.set_surface_override_material(i,v)
 if not originals.is_empty():a.set_meta(META,originals)
