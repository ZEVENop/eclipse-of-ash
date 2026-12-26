extends RefCounted
## Exact batching of only direct, stationary opaque procedural props.
## No spatial expansion beyond a single small landmark, no mesh/material LOD,
## no collision, seat, light, label, spark, or animated flame modification.
## Preserve indexed topology, explicit normal/tangent transform and all UVs.
static func _arrays_for(m:MeshInstance3D)->Array:
 if not m.mesh or m.mesh.get_surface_count()!=1 or not m.mesh is PrimitiveMesh:return []
 if m.skin or m.material_overlay or not m.visible:return []
 if not m.mesh is BoxMesh and not m.mesh is CylinderMesh and not m.mesh is SphereMesh:return []
 var material:Material=m.get_active_material(0)
 if not material is StandardMaterial3D or material.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:return []
 if material.uv1_triplanar and not material.uv1_world_triplanar:return []
 if material.uv2_triplanar and not material.uv2_world_triplanar:return []
 if m.transform.basis.determinant()<=0.0:return []
 var a:Array=m.mesh.surface_get_arrays(0)
 if a.size()!=Mesh.ARRAY_MAX or a[Mesh.ARRAY_VERTEX]==null or a[Mesh.ARRAY_NORMAL]==null:return []
 for i in range(Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_INDEX):
  if a[i]!=null and not a[i].is_empty():return []
 return a

static func _key(m:MeshInstance3D,a:Array)->String:
 var signature:=0
 for i in range(a.size()):
  if a[i]!=null and not a[i].is_empty():signature|=1<<i
 return "%s:%s:%s:%s:%s"%[m.get_active_material(0).get_instance_id(),m.cast_shadow,m.layers,m.gi_mode,signature]

static func _combine(parts:Array)->Array:
 var vertices:=PackedVector3Array()
 var normals:=PackedVector3Array()
 var tangents:=PackedFloat32Array()
 var colors:=PackedColorArray()
 var uv:=PackedVector2Array()
 var uv2:=PackedVector2Array()
 var indices:=PackedInt32Array()
 for entry in parts:
  var m:MeshInstance3D=entry.node
  var a:Array=entry.arrays
  var t:Transform3D=m.transform
  var nt:Basis=t.basis.inverse().transposed()
  var base:int=vertices.size()
  var count:int=a[Mesh.ARRAY_VERTEX].size()
  for j in range(count):
   vertices.append(t*a[Mesh.ARRAY_VERTEX][j])
   normals.append((nt*a[Mesh.ARRAY_NORMAL][j]).normalized())
   if a[Mesh.ARRAY_TANGENT]!=null and not a[Mesh.ARRAY_TANGENT].is_empty():
    var k:=j*4
    var tangent:Vector3=(t.basis*Vector3(a[Mesh.ARRAY_TANGENT][k],a[Mesh.ARRAY_TANGENT][k+1],a[Mesh.ARRAY_TANGENT][k+2])).normalized()
    tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,a[Mesh.ARRAY_TANGENT][k+3]]))
  if a[Mesh.ARRAY_COLOR]!=null:colors.append_array(a[Mesh.ARRAY_COLOR])
  if a[Mesh.ARRAY_TEX_UV]!=null:uv.append_array(a[Mesh.ARRAY_TEX_UV])
  if a[Mesh.ARRAY_TEX_UV2]!=null:uv2.append_array(a[Mesh.ARRAY_TEX_UV2])
  if a[Mesh.ARRAY_INDEX]!=null and not a[Mesh.ARRAY_INDEX].is_empty():
   for idx in a[Mesh.ARRAY_INDEX]:indices.append(base+idx)
  else:
   for j in range(count):indices.append(base+j)
 var combined:Array=[]
 combined.resize(Mesh.ARRAY_MAX)
 combined[Mesh.ARRAY_VERTEX]=vertices
 combined[Mesh.ARRAY_NORMAL]=normals
 combined[Mesh.ARRAY_INDEX]=indices
 if not tangents.is_empty():combined[Mesh.ARRAY_TANGENT]=tangents
 if not colors.is_empty():combined[Mesh.ARRAY_COLOR]=colors
 if not uv.is_empty():combined[Mesh.ARRAY_TEX_UV]=uv
 if not uv2.is_empty():combined[Mesh.ARRAY_TEX_UV2]=uv2
 return combined

static func build(parent:Node3D,label:String)->Array[Dictionary]:
 var groups:Dictionary={}
 for raw in parent.get_children():
  if not raw is MeshInstance3D:continue
  var m:=raw as MeshInstance3D
  var a:=_arrays_for(m)
  if a.is_empty():continue
  var key:=_key(m,a)
  if not groups.has(key):groups[key]=[]
  groups[key].append({"node":m,"arrays":a})
 var result:Array[Dictionary]=[]
 for parts in groups.values():
  if parts.size()<2:continue
  var base:MeshInstance3D=parts[0].node
  var arrays:=_combine(parts)
  var mesh:=ArrayMesh.new()
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
  if mesh.get_surface_count()!=1:continue
  mesh.surface_set_material(0,base.get_active_material(0))
  var batch:=MeshInstance3D.new()
  batch.name=label+"_"+str(result.size())
  batch.mesh=mesh
  batch.cast_shadow=base.cast_shadow
  batch.layers=base.layers
  batch.gi_mode=base.gi_mode
  parent.add_child(batch)
  var originals:Array[MeshInstance3D]=[]
  for entry in parts:
   var m:MeshInstance3D=entry.node
   m.hide()
   originals.append(m)
  result.append({"node":batch,"originals":originals,"saved":parts.size()-1})
 return result
