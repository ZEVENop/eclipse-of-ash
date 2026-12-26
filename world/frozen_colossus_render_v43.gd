extends RefCounted
## Only the already-frozen, wholly basalt statue uses this static exact
## skin bake. No live actor, bones, held blade, head or wing is replaced.
## Every visible source returns immediately when the duel starts.
static func bake(actor:Node3D,material:Material)->Dictionary:
 var verts:=PackedVector3Array();var normals:=PackedVector3Array();var uv:=PackedVector2Array();var indices:=PackedInt32Array()
 var sources:Array[MeshInstance3D]=[]
 var actor_inv:=actor.global_transform.affine_inverse()
 var old_draws:=0
 for mi:MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
  if not mi.visible or not mi.mesh or mi.material_override!=material or mi.has_meta("frozen_render43"):continue
  var sk:Skeleton3D=mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin else null
  var skin:Skin=mi.skin if is_instance_valid(sk) else null
  if skin:sk.force_update_all_bone_transforms()
  var poses:Array[Transform3D]=[]
  if skin:
   for bind in skin.get_bind_count():
    var bone:=skin.get_bind_bone(bind)
    if bone<0:bone=sk.find_bone(str(skin.get_bind_name(bind)))
    poses.append(sk.get_bone_global_pose(bone)*skin.get_bind_pose(bind) if bone>=0 else Transform3D.IDENTITY)
  var rigid:=actor_inv*mi.global_transform
  var sk_to_actor:=actor_inv*sk.global_transform if skin else Transform3D.IDENTITY
  var rigid_normal:=rigid.basis.inverse().transposed()
  var sk_normal:=sk_to_actor.basis.inverse().transposed()
  var used:=false
  for surface in mi.mesh.get_surface_count():
   var ar:Array=mi.mesh.surface_get_arrays(surface)
   if ar.is_empty() or ar[Mesh.ARRAY_VERTEX]==null:continue
   var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX]
   if v.is_empty():continue
   var n:PackedVector3Array=ar[Mesh.ARRAY_NORMAL] if ar[Mesh.ARRAY_NORMAL]!=null else PackedVector3Array()
   var tex:PackedVector2Array=ar[Mesh.ARRAY_TEX_UV] if ar[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
   var ind:PackedInt32Array=ar[Mesh.ARRAY_INDEX] if ar[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
   var bones:PackedInt32Array=ar[Mesh.ARRAY_BONES] if ar[Mesh.ARRAY_BONES]!=null else PackedInt32Array()
   var weights:PackedFloat32Array=ar[Mesh.ARRAY_WEIGHTS] if ar[Mesh.ARRAY_WEIGHTS]!=null else PackedFloat32Array()
   var stride:int=bones.size()/v.size()
   var offset:=verts.size();verts.resize(offset+v.size());normals.resize(offset+v.size());uv.resize(offset+v.size())
   for i in v.size():
    var p:=rigid*v[i];var norm:=n[i] if i<n.size() else Vector3.UP
    var nn:Vector3=rigid_normal*norm
    if skin and stride>0 and weights.size()==bones.size():
     var acc:=Vector3.ZERO;var normal_acc:=Vector3.ZERO;var weight:=0.
     for k in stride:
      var ix:=i*stride+k;var bind:=bones[ix];var w:=weights[ix]
      if w<=.000001 or bind<0 or bind>=poses.size():continue
      var t:=poses[bind]
      acc+=(t*v[i])*w;normal_acc+=(t.basis*norm)*w;weight+=w
     if weight>.000001:
      p=sk_to_actor*(acc/weight);nn=sk_normal*(normal_acc/weight)
    verts[offset+i]=p
    # Imported giant skin bind matrices use tiny bone basis scales.
    # Normalize the actual nonzero vector, rather than discarding valid
    # small-length normals and turning the whole posed body green/up.
    var length:=nn.length()
    normals[offset+i]=nn/length if nn.is_finite() and length>1.e-20 else Vector3.UP
    uv[offset+i]=tex[i] if i<tex.size() else Vector2.ZERO
   var count:=ind.size() if not ind.is_empty() else v.size()
   for tri in range(0,count-2,3):
    var i0:=ind[tri] if not ind.is_empty() else tri
    var i1:=ind[tri+1] if not ind.is_empty() else tri+1
    var i2:=ind[tri+2] if not ind.is_empty() else tri+2
    if i0<0 or i1<0 or i2<0 or maxi(i0,maxi(i1,i2))>=v.size():continue
    var aa:=verts[offset+i0];var bb:=verts[offset+i1];var cc:=verts[offset+i2]
    if not aa.is_finite() or not bb.is_finite() or not cc.is_finite() or (bb-aa).cross(cc-aa).length_squared()<.000000001:continue
    indices.append_array(PackedInt32Array([offset+i0,offset+i1,offset+i2]))
   used=true;old_draws+=1
  if used:sources.append(mi)
 if indices.is_empty():return {}
 var data:Array=[];data.resize(Mesh.ARRAY_MAX);data[Mesh.ARRAY_VERTEX]=verts;data[Mesh.ARRAY_NORMAL]=normals;data[Mesh.ARRAY_TEX_UV]=uv;data[Mesh.ARRAY_INDEX]=indices
 var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data);mesh.surface_set_material(0,material)
 return {"mesh":mesh,"sources":sources,"original_surfaces":old_draws,"triangles":indices.size()/3}
