@tool
extends EditorScenePostImport
## Editor only. Rebuild the two index buffers on the original single-surface meshes.
## UV2 contains an export vertex identifier so import may reorder vertices safely.
func _post_import(scene: Node) -> Object:
 var file=FileAccess.open(get_source_file(),FileAccess.READ)
 file.seek(12)
 var size=file.get_32()
 file.seek(20)
 var header:Dictionary=JSON.parse_string(file.get_buffer(size).get_string_from_utf8())
 var groups:Dictionary=header.get("extras",{}).get("eb_lods",{})
 if groups.is_empty():return scene
 var done:=0
 for m in scene.find_children("*","MeshInstance3D",true,false):
  if not groups.has(str(m.name)):continue
  var original:ArrayMesh=m.mesh
  var data:Array=original.surface_get_arrays(0)
  var codes:PackedVector2Array=data[Mesh.ARRAY_TEX_UV2]
  var remap:=PackedInt32Array()
  remap.resize(65536);remap.fill(-1)
  for vertex in codes.size():
   var idx:int=roundi(codes[vertex].x*255.)+roundi(codes[vertex].y*255.)*256
   if idx<0 or idx>=65536:
    push_error("Invalid environment vertex tag in "+str(m.name))
    return null
   remap[idx]=vertex
  var lods:Dictionary={}
  var full:PackedInt32Array=data[Mesh.ARRAY_INDEX]
  var last:=full.size()
  for k in 2:
   var raw:=Marshalls.base64_to_raw(groups[str(m.name)][k])
   var indices:=raw.to_int32_array()
   if indices.size()>=last:continue
   for j in indices.size():
    var to:int=remap[indices[j]]
    if to<0:
     push_error("Failed to remap LOD of "+str(m.name))
     return null
    indices[j]=to
   var bias:float=1.65 if get_source_file().ends_with("cathedral.glb") else (1.22 if get_source_file().ends_with("gatehouse.glb") else 1.)
   lods[[.029,.064][k]*bias]=indices
   last=indices.size()
  data[Mesh.ARRAY_TEX_UV2]=null
  var mesh:=ArrayMesh.new()
  mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],lods)
  mesh.surface_set_material(0,original.surface_get_material(0))
  mesh.surface_set_name(0,original.surface_get_name(0))
  mesh.resource_name=original.resource_name
  m.mesh=mesh
  done+=1
 if done!=groups.size():
  push_error("Missing architectural mesh in "+get_source_file())
  return null
 print("ECLIPSE_LOD ",get_source_file()," ",done)
 return scene
