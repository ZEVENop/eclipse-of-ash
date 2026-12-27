extends RefCounted
## Merge only compatible identical-material surfaces on one unchanged
## skinned mesh. Preserve decoded vertex channels, full indices, skin
## weights/joints, every imported LOD threshold and the same node/skin.
## Cache by mesh/group layout; per-actor material overrides remain private.
const MAX_CACHE_MESHES:=16
static var mesh_cache:Dictionary={}
static var cache_serial:int=0

static func same_material(a:Material,b:Material)->bool:
 if a==b:return true
 if not a is StandardMaterial3D or not b is StandardMaterial3D:return false
 if a.resource_name!=b.resource_name:return false
 for prop in a.get_property_list():
  if not int(prop.usage)&PROPERTY_USAGE_STORAGE:continue
  var name:String=prop.name
  if name in ["resource_name","resource_path","resource_scene_unique_id","resource_local_to_scene","script"]:continue
  if a.get(name)!=b.get(name):return false
 return true

static func _decode_indices(raw:PackedByteArray,vertices:int)->PackedInt32Array:
 var out:=PackedInt32Array()
 var step:int=2 if vertices<65536 else 4
 if raw.size()%step!=0:return out
 out.resize(raw.size()/step)
 for i in range(out.size()):
  var val:int=raw.decode_u16(i*step) if step==2 else raw.decode_u32(i*step)
  if val>=vertices:return PackedInt32Array()
  out[i]=val
 return out

static func _lod_arrays(source:Dictionary,vertices:int)->Dictionary:
 var out:Dictionary={}
 var data:Variant=source.get("lods",[])
 if not data is Array or data.size()%2!=0:return {}
 for i in range(0,data.size(),2):
  var raw:Variant=data[i+1]
  if not raw is PackedByteArray:return {}
  var indices:PackedInt32Array=_decode_indices(raw,vertices)
  if indices.is_empty() or indices.size()%3!=0:return {}
  out[float(data[i])]=indices
 return out

static func _append_indices(out:PackedInt32Array,src:PackedInt32Array,offset:int)->void:
 for i in src:out.append(i+offset)

static func _layout(mesh:ArrayMesh,mi:MeshInstance3D)->Array[Dictionary]:
 var groups:Array[Dictionary]=[]
 for i in range(mesh.get_surface_count()):
  if mesh.surface_get_primitive_type(i)!=Mesh.PRIMITIVE_TRIANGLES:return []
  # The imported ArrayMesh format already encodes which arrays exist.
  # Avoid decompressing every vertex/skin channel at EACH streamed actor
  # spawn merely to verify presence. The actual merge still decodes all
  # attributes once on a cache miss.
  var fmt:int=mesh.surface_get_format(i)
  if not (fmt&Mesh.ARRAY_FORMAT_VERTEX) or not (fmt&Mesh.ARRAY_FORMAT_INDEX):return []
  if mesh.surface_get_array_len(i)<=0 or mesh.surface_get_array_index_len(i)<=0:return []
  var custom:int=Mesh.ARRAY_FORMAT_CUSTOM0|Mesh.ARRAY_FORMAT_CUSTOM1|Mesh.ARRAY_FORMAT_CUSTOM2|Mesh.ARRAY_FORMAT_CUSTOM3
  if fmt&custom:return []
  var material:Material=mi.get_active_material(i)
  var base:Material=mesh.surface_get_material(i)
  var target:int=-1
  if material is StandardMaterial3D and material.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED:
   for g in range(groups.size()):
    var sample:int=groups[g].parts[0]
    if groups[g].format==fmt and mesh.surface_get_material(sample)==base and same_material(groups[g].material,material):
     target=g;break
  if target<0:groups.append({"parts":[i],"format":fmt,"material":material})
  else:groups[target].parts.append(i)
 return groups

static func _build(mesh:ArrayMesh,groups:Array[Dictionary])->ArrayMesh:
 var surfaces:Variant=mesh.get("_surfaces")
 if not surfaces is Array or surfaces.size()!=mesh.get_surface_count():return null
 var result:=ArrayMesh.new()
 result.custom_aabb=mesh.custom_aabb
 result.lightmap_size_hint=mesh.lightmap_size_hint
 for group in groups:
  var out:Array=[];out.resize(Mesh.ARRAY_MAX)
  var arrays:Array[Dictionary]=[]
  var thresholds:Array[float]=[]
  var offset:int=0
  for idx:int in group.parts:
   var a:Array=mesh.surface_get_arrays(idx)
   var n:int=a[Mesh.ARRAY_VERTEX].size()
   var lod:Dictionary=_lod_arrays(surfaces[idx],n)
   if surfaces[idx].get("lods",[]).size()!=lod.size()*2:return null
   for key in lod:
    var d:float=float(key)
    if not thresholds.has(d):thresholds.append(d)
   arrays.append({"a":a,"offset":offset,"lod":lod})
   for k in range(Mesh.ARRAY_INDEX):
    if a[k]==null or a[k].is_empty():continue
    if out[k]==null:out[k]=a[k].duplicate()
    else:
     var dest:Variant=out[k];dest.append_array(a[k]);out[k]=dest
   offset+=n
  var full:=PackedInt32Array()
  for item in arrays:_append_indices(full,item.a[Mesh.ARRAY_INDEX],item.offset)
  out[Mesh.ARRAY_INDEX]=full
  thresholds.sort()
  var merged_lods:Dictionary={}
  for threshold in thresholds:
   var joined:=PackedInt32Array()
   for item in arrays:
    var pick:PackedInt32Array=item.a[Mesh.ARRAY_INDEX]
    var selected:float=-INF
    for level in item.lod:
     if float(level)<=threshold and float(level)>selected:
      selected=float(level);pick=item.lod[level]
    _append_indices(joined,pick,item.offset)
   merged_lods[threshold]=joined
  var flags:int=0
  if int(group.format)&Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS:flags|=Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
  result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,out,[],merged_lods,flags)
  if result.get_surface_count()==0:return null
  result.surface_set_material(result.get_surface_count()-1,mesh.surface_get_material(group.parts[0]))
 return result

static func prepare(root:Node3D,allowed_names:Array[String]=[])->Array[Dictionary]:
 var records:Array[Dictionary]=[]
 for raw in root.find_children("*","MeshInstance3D",true,false):
  var mi:=raw as MeshInstance3D
  if not allowed_names.is_empty() and not str(mi.name) in allowed_names:continue
  var mesh:=mi.mesh as ArrayMesh
  if not mesh or not mi.skin or mi.material_overlay or mesh.get_blend_shape_count()!=0 or mesh.get_surface_count()<2:continue
  var groups:=_layout(mesh,mi)
  if groups.is_empty() or groups.size()>=mesh.get_surface_count():continue
  var key:String=str(mesh.get_instance_id())+":"
  var grouped_materials:Array[Material]=[]
  for group in groups:
   key+=str(group.parts)+";"
   grouped_materials.append(group.material)
  cache_serial+=1
  var entry:Dictionary=mesh_cache.get(key,{})
  var merged:ArrayMesh=entry.get("derived")
  if not is_instance_valid(merged) or entry.get("source")!=mesh:
   merged=_build(mesh,groups)
   if not merged or merged.get_surface_count()!=groups.size():continue
   # Retain source alongside derived resource so a streamed-away actor
   # cannot release/reload it under a fresh object ID every visit.
   entry={"source":mesh,"derived":merged,"last":cache_serial}
   mesh_cache[key]=entry
  else:entry.last=cache_serial
  # Bounded LRU. Live MeshInstances own their derived references, so cache
  # eviction cannot remove geometry from the world or break animation.
  while mesh_cache.size()>MAX_CACHE_MESHES:
   var oldest:String=""
   var age:int=9223372036854775807
   for k in mesh_cache:
    if int(mesh_cache[k].last)<age:oldest=k;age=int(mesh_cache[k].last)
   if oldest.is_empty():break
   mesh_cache.erase(oldest)
  var originals:Array[Material]=[]
  for i in range(mesh.get_surface_count()):originals.append(mi.get_surface_override_material(i))
  var record:Dictionary={"node":mi,"original":mesh,"merged":merged,"overrides":originals,"materials":grouped_materials,"groups":groups,"saved":mesh.get_surface_count()-merged.get_surface_count()}
  records.append(record)
  apply_record(record,true)
 return records

static func apply_record(record:Dictionary,enabled:bool)->void:
 var node:MeshInstance3D=record.node
 if not is_instance_valid(node):return
 node.mesh=record.merged if enabled else record.original
 var materials:Array=record.materials if enabled else record.overrides
 for i in range(node.mesh.get_surface_count()):node.set_surface_override_material(i,materials[i])

static func set_enabled(records:Array,enabled:bool)->void:
 for record in records:apply_record(record,enabled)
