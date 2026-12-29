extends Node3D
## Mobile Simple only. Reuse exact shared source mesh and active material
## for nearby residual building parts not already in native scenery batches.
## Original parent culling and all physical geometry remain authoritative.
var records:Array[Dictionary]=[]
var requested:=false
var enabled:=true
var active_count:=0
var sources:=0
var saved_submissions:=0
var realm:Node3D
const LOD=preload("res://world/skinned_surface_batches_v103.gd")

func configure(owner:Node3D)->void:
 realm=owner;name="NearbyBuildingResidualBatches"
 var bins:Dictionary={}
 var inv:=global_transform.affine_inverse()
 for root in realm.scenery:
  if not is_instance_valid(root) or root in realm.landmarks:continue
  var file:String=str(root.get_meta("static_asset_path","")).get_file()
  if file not in ["house.glb","tower.glb","gatehouse.glb","potion_shop.glb"]:continue
  var at:Vector3=root.global_position
  if at.z < -110.0 or at.z>40.0 or absf(at.x-realm.path_x(at.z))>35.0:continue
  # Two sides of the same short street segment may share a material/mesh.
  var sector:=floori((at.z+12.)/24.)
  for child in root.find_children("*","MeshInstance3D",true,false):
   var m:=child as MeshInstance3D
   if not m.visible or not m.mesh or m.mesh.get_surface_count()!=1 or m.skin or m.material_overlay:continue
   if m.visibility_range_begin!=0. or m.visibility_range_end!=0. or m.transparency!=0.:continue
   var mat:Material=m.get_active_material(0)
   if not mat is StandardMaterial3D or mat.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:continue
   if mat.uv1_triplanar and not mat.uv1_world_triplanar:continue
   if mat.uv2_triplanar and not mat.uv2_world_triplanar:continue
   if m.global_transform.basis.determinant()<=0.:continue
   var key:=str([sector,m.mesh.get_instance_id(),mat.get_instance_id(),m.cast_shadow,m.layers,m.gi_mode,m.lod_bias,m.extra_cull_margin])
   if not bins.has(key):bins[key]=[]
   bins[key].append({"node":m,"root":root,"transform":m.global_transform,"mesh":m.mesh,"mat":mat})
 for parts in bins.values():
  if parts.size()<2:continue
  # Never merge across more than a locally coherent 28m span.
  var near:=true
  for a in parts:
   for b in parts:
    if a.root.global_position.distance_to(b.root.global_position)>28.:near=false
  if not near:continue
  var src:MeshInstance3D=parts[0].node
  var origin:Vector3=inv*parts[0].root.global_position
  var mesh:=_merge(parts,inv,origin)
  if mesh==null:continue
  var batch:=MeshInstance3D.new();batch.name="LocalResidual_"+str(records.size());batch.mesh=mesh
  batch.cast_shadow=src.cast_shadow;batch.layers=src.layers;batch.gi_mode=src.gi_mode;batch.lod_bias=src.lod_bias;batch.extra_cull_margin=src.extra_cull_margin
  add_child(batch);batch.position=origin;batch.hide()
  records.append({"parts":parts,"node":batch,"active":false});sources+=parts.size();saved_submissions+=parts.size()-1
 print("RESIDUAL156_BUILD sources ",sources," groups ",records.size()," max_saved ",saved_submissions)

func _merge(parts:Array,inv:Transform3D,origin:Vector3)->ArrayMesh:
 var original:=parts[0].mesh as ArrayMesh
 if original==null or original.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES:return null
 var channels:Array=original.surface_get_arrays(0)
 var count:int=channels[Mesh.ARRAY_VERTEX].size()
 if channels[Mesh.ARRAY_INDEX]==null or channels[Mesh.ARRAY_INDEX].is_empty() or channels[Mesh.ARRAY_NORMAL]==null:return null
 for k in range(Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_INDEX):
  if channels[k]!=null and not channels[k].is_empty():return null
 var src_surfaces:Variant=original.get("_surfaces")
 if not src_surfaces is Array or src_surfaces.size()!=1:return null
 var old_lods:Dictionary=LOD._lod_arrays(src_surfaces[0],count)
 if src_surfaces[0].get("lods",[]).size()!=old_lods.size()*2:return null
 var out:Array=[];out.resize(Mesh.ARRAY_MAX)
 var vertices:=PackedVector3Array();var normals:=PackedVector3Array();var tangents:=PackedFloat32Array();var indices:=PackedInt32Array()
 var scale_min:=INF
 for i in parts.size():
  var t:Transform3D=inv*parts[i].transform;t.origin-=origin;parts[i]["instance_transform"]=t
  var scale:Vector3=t.basis.get_scale();scale_min=minf(scale_min,minf(scale.x,minf(scale.y,scale.z)))
  var nt:Basis=t.basis.inverse().transposed()
  for j in count:
   vertices.append(t*channels[Mesh.ARRAY_VERTEX][j]);normals.append((nt*channels[Mesh.ARRAY_NORMAL][j]).normalized())
   if channels[Mesh.ARRAY_TANGENT]!=null and not channels[Mesh.ARRAY_TANGENT].is_empty():
    var k:=j*4;var tangent:Vector3=(t.basis*Vector3(channels[Mesh.ARRAY_TANGENT][k],channels[Mesh.ARRAY_TANGENT][k+1],channels[Mesh.ARRAY_TANGENT][k+2])).normalized()
    tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,channels[Mesh.ARRAY_TANGENT][k+3]]))
  for k in [Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
   if channels[k]!=null and not channels[k].is_empty():
    if out[k]==null:out[k]=channels[k].duplicate()
    else:
     var dest:Variant=out[k];dest.append_array(channels[k]);out[k]=dest
  LOD._append_indices(indices,channels[Mesh.ARRAY_INDEX],i*count)
 out[Mesh.ARRAY_VERTEX]=vertices;out[Mesh.ARRAY_NORMAL]=normals;out[Mesh.ARRAY_INDEX]=indices
 if not tangents.is_empty():out[Mesh.ARRAY_TANGENT]=tangents
 var lods:Dictionary={}
 for level in old_lods:
  var joined:=PackedInt32Array()
  for i in parts.size():LOD._append_indices(joined,old_lods[level],i*count)
  # Conservative smaller instance scale preserves detail at least as long.
  lods[float(level)*scale_min]=joined
 var result:=ArrayMesh.new();result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,out,[],lods)
 if result.get_surface_count()!=1:return null
 result.surface_set_material(0,parts[0].mat);return result

func set_requested(on:bool)->void:
 requested=on;sync()

func sync()->void:
 var want:bool=enabled and requested and is_instance_valid(realm) and realm.mobile_scene and realm.quality=="medium"
 active_count=0
 for rec in records:
  var use:bool=want
  if use:
   for entry in rec.parts:
    var m:MeshInstance3D=entry.node if is_instance_valid(entry.node) else null
    if not is_instance_valid(m) or not is_instance_valid(entry.root) or not entry.root.is_visible_in_tree() or m.global_transform!=entry.transform or m.mesh!=entry.mesh or m.get_active_material(0)!=entry.mat:
     use=false;break
    if m.cast_shadow!=rec.node.cast_shadow or m.layers!=rec.node.layers or m.gi_mode!=rec.node.gi_mode or m.lod_bias!=rec.node.lod_bias:use=false;break
  if use!=bool(rec.active):
   rec.active=use;rec.node.visible=use
   for entry in rec.parts:
    if is_instance_valid(entry.node):entry.node.visible=not use
  if use:active_count+=1
