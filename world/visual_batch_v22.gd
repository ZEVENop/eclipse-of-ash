extends RefCounted
## Material- and render-state-exact batching of fixed, single-surface parts.
## Visual only: source transforms/shapes and all physics bodies stay intact.
## No triangle reduction, UV changes, extra shader reads or texture atlas.
static func merge(parent:Node3D,candidates:Array,label:String)->Array[Dictionary]:
 var groups:Dictionary={}
 var result:Array[Dictionary]=[]
 var inv:=parent.global_transform.affine_inverse()
 for node in candidates:
  if not node is MeshInstance3D:continue
  var m:=node as MeshInstance3D
  if not m.mesh or m.skin or m.material_overlay or not m.visible or m.mesh.get_surface_count()!=1:continue
  var material:Material=m.get_active_material(0)
  if not material is StandardMaterial3D or material.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:continue
  var arrays:Array=m.mesh.surface_get_arrays(0)
  if arrays.size()!=Mesh.ARRAY_MAX or arrays[Mesh.ARRAY_VERTEX]==null:continue
  # SurfaceTool requires compatible vertex channels. The originals have
  # exact authored normals/UVs/tangents; do not invent missing attributes.
  var signature:=0
  for i in range(arrays.size()):
   if arrays[i]!=null and not arrays[i].is_empty():signature|=(1<<i)
  if m.mesh is ArrayMesh and m.mesh.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:continue
  var key:="%d:%d:%d:%d:%s"%[material.get_instance_id(),m.cast_shadow,m.layers,signature,str(m.gi_mode)]
  if not groups.has(key):groups[key]={"material":material,"shadow":m.cast_shadow,"layers":m.layers,"gi":m.gi_mode,"nodes":[]}
  groups[key].nodes.append(m)
 for data in groups.values():
  if data.nodes.size()<2:continue
  var st:=SurfaceTool.new()
  st.begin(Mesh.PRIMITIVE_TRIANGLES)
  st.set_material(data.material)
  for m in data.nodes:
   st.append_from(m.mesh,0,inv*m.global_transform)
  st.set_material(data.material)
  var merged:=MeshInstance3D.new()
  merged.name=label+"_"+str(result.size())
  merged.mesh=st.commit()
  if not merged.mesh:
   merged.free();continue
  merged.cast_shadow=data.shadow
  merged.layers=data.layers
  merged.gi_mode=data.gi
  parent.add_child(merged)
  for node in data.nodes:node.hide()
  result.append({"node":merged,"originals":data.nodes,"saved":data.nodes.size()-1})
 return result

static func set_enabled(records:Array,enabled:bool)->void:
 for rec in records:
  if not is_instance_valid(rec.node):continue
  rec.node.visible=enabled
  for m in rec.originals:
   if is_instance_valid(m):m.visible=not enabled
