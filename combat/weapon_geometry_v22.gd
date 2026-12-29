extends RefCounted
## Derives exact rigid view weapons from the authored playable skinned meshes.
## Reuses native surfaces/materials; no synthetic replacement sword/axe/bow.
static func rest_point(actor:Node3D,bone:String)->Vector3:
 var sk:Skeleton3D=actor.rig.skeleton;var idx:=sk.find_bone(bone)
 if idx<0:return Vector3.ZERO
 return actor.to_local((sk.global_transform*sk.get_bone_global_rest(idx)).origin)

static func frame(actor:Node3D,kind:String)->Transform3D:
 var g:=Vector3.ZERO;var d:=Vector3.UP;var u:=Vector3.RIGHT;var v:=Vector3.BACK
 if kind in ["swordsman","dwarf"]:
  var second:=Vector3.ZERO
  for n in ["Index","Middle","Ring","Pinky"]:second+=rest_point(actor,n+"2.R")*.25
  g=rest_point(actor,"Wrist.R").lerp(second,.50)
  d=(rest_point(actor,"Index2.R")-rest_point(actor,"Pinky2.R")).normalized()
  var ref:=Vector3.UP if kind=="dwarf" or absf(d.z)>=.91 else Vector3.BACK
  u=d.cross(ref).normalized();v=u.cross(d).normalized()
  if kind=="dwarf":
   d=Vector3(.88867852,.32792605,-.32049179).normalized()
   u=(Vector3.UP-d*d.y).normalized();v=u.cross(d).normalized()
 elif kind in ["mage","elf","bow_string"]:
  var ranged_kind: String= "mage" if kind=="mage" else "elf"
  var side: String= "R" if ranged_kind=="mage" else "L"
  # Actual ranged gear now sits across the original four proximal
  # knuckles, rather than alongside the open palm. Other classes keep
  # their existing free-hand reference frames.
  if actor.visual.scene_file_path.ends_with("/player_v22/"+ranged_kind+".glb") or (ranged_kind=="elf" and actor.visual.scene_file_path.ends_with("/royal_archer.glb")):
   var knuckles:=Vector3.ZERO
   for n in ["Index","Middle","Ring","Pinky"]:knuckles+=rest_point(actor,n+"2."+side)*.25
   d=(rest_point(actor,"Index2."+side)-rest_point(actor,"Pinky2."+side)).normalized()
   u=(Vector3.RIGHT-d*d.x).normalized();v=u.cross(d).normalized()
   g=knuckles+u*(-.035 if side=="R" else .035)+v*.004
  else:
   g=rest_point(actor,"Middle1."+side)+(Vector3(0.,-.023,-.005) if side=="R" else Vector3(0.,-.025,0.))
 elif kind=="arrow":g=rest_point(actor,"Middle1.R")+Vector3(0.,-.02,-.01)
 elif kind=="shield":
  g=rest_point(actor,"LowerArm.L").lerp(rest_point(actor,"Wrist.L"),.49)+Vector3(-.05,0.,-.12)
  v=Vector3(-.48,0.,-.88).normalized();u=Vector3.UP.cross(v).normalized();d=Vector3.UP
 return Transform3D(Basis(u,d,v).orthonormalized(),g)

static func build(actor:Node3D,kind:String)->Node3D:
 if not is_instance_valid(actor) or not actor.has_skeleton():return null
 var names:Dictionary={"swordsman":"Sword","dwarf":"StoneforgeWarhammer","mage":"ArcaneStaff","elf":"KaelLongbow","arrow":"ArcherArrow","shield":"KnightHeaterShield","bow_string":"KaelBowString"}
 if not names.has(kind):return null
 if actor.visual.scene_file_path.ends_with("/royal_archer.glb"):
  if kind=="elf":names[kind]="SerenLongbow"
  elif kind=="bow_string":names[kind]="RoyalBowString"
 var source:MeshInstance3D=actor.visual.find_child(names[kind],true,false)
 if not is_instance_valid(source) or not is_instance_valid(source.skin):return null
 var sk:Skeleton3D=actor.rig.skeleton
 var bind_name:String="LowerArm.L" if kind=="shield" else ("Wrist.L" if kind in ["elf","bow_string"] else "Wrist.R")
 var idx:=sk.find_bone(bind_name)
 if idx<0:return null
 var skin:Skin=source.skin;var bind:=-1
 for b in range(skin.get_bind_count()):
  if skin.get_bind_name(b)==StringName(bind_name) or skin.get_bind_bone(b)==idx:bind=b;break
 if bind<0:return null
 var transform:Transform3D=frame(actor,kind).affine_inverse()*actor.global_transform.affine_inverse()*sk.global_transform*sk.get_bone_global_rest(idx)*skin.get_bind_pose(bind)
 var normal_basis:=transform.basis.inverse().transposed()
 var mesh:=ArrayMesh.new()
 for s in range(source.mesh.get_surface_count()):
  var arrays:Array=source.mesh.surface_get_arrays(s).duplicate(true)
  var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
  for i in range(verts.size()):verts[i]=transform*verts[i]
  arrays[Mesh.ARRAY_VERTEX]=verts
  # String is a single thin long beam. Hide its triangles in the copied
  # FPP bow only; two real dynamic strands replace it during nock/draw.
  if kind=="elf" and actor.visual.find_child("KaelBowString",true,false)==null and arrays[Mesh.ARRAY_INDEX]!=null:
   var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
   var kept:=PackedInt32Array()
   for i in range(0,indices.size(),3):
    var a:Vector3=verts[indices[i]];var b:Vector3=verts[indices[i+1]];var c:Vector3=verts[indices[i+2]]
    var beam:bool=maxf(a.y,maxf(b.y,c.y))-minf(a.y,minf(b.y,c.y))>.85 and maxf(absf(a.x),maxf(absf(b.x),absf(c.x)))<.018
    if not beam:kept.append_array(PackedInt32Array([indices[i],indices[i+1],indices[i+2]]))
   arrays[Mesh.ARRAY_INDEX]=kept
  if arrays[Mesh.ARRAY_NORMAL]!=null:
   var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
   for i in range(normals.size()):normals[i]=(normal_basis*normals[i]).normalized()
   arrays[Mesh.ARRAY_NORMAL]=normals
  if arrays[Mesh.ARRAY_TANGENT]!=null:
   var tangents:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT]
   for i in range(0,tangents.size(),4):
    var tan:Vector3=(transform.basis*Vector3(tangents[i],tangents[i+1],tangents[i+2])).normalized()
    tangents[i]=tan.x;tangents[i+1]=tan.y;tangents[i+2]=tan.z
   arrays[Mesh.ARRAY_TANGENT]=tangents
  arrays[Mesh.ARRAY_BONES]=null;arrays[Mesh.ARRAY_WEIGHTS]=null
  mesh.add_surface_from_arrays(source.mesh.surface_get_primitive_type(s),arrays)
  mesh.surface_set_material(mesh.get_surface_count()-1,source.get_active_material(s))
 var root:=Node3D.new();root.name="AuthenticFPP_"+kind
 var instance:=MeshInstance3D.new();instance.mesh=mesh;instance.name=names[kind]
 instance.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 root.add_child(instance);root.set_meta("authored_weapon",names[kind]);root.set_meta("authored_aabb",mesh.get_aabb())
 return root

static func string_ends(actor:Node3D)->PackedVector3Array:
 var string:=build(actor,"bow_string")
 if not is_instance_valid(string):return PackedVector3Array([Vector3(-.15,.57,.10),Vector3(-.15,-.57,.10)])
 var m:Mesh=(string.get_child(0) as MeshInstance3D).mesh
 var points:=PackedVector3Array()
 for si in range(m.get_surface_count()):points.append_array(m.surface_get_arrays(si)[Mesh.ARRAY_VERTEX])
 var hi:float=-INF;var lo:float=INF
 for p:Vector3 in points:hi=maxf(hi,p.y);lo=minf(lo,p.y)
 var top:=Vector3.ZERO;var bottom:=Vector3.ZERO;var nt:=0;var nb:=0
 for p:Vector3 in points:
  if p.y>hi-.015:top+=p;nt+=1
  if p.y<lo+.015:bottom+=p;nb+=1
 string.free()
 return PackedVector3Array([top/maxi(nt,1),bottom/maxi(nb,1)])

static func _arm_part(bone:String)->String:
 var side:String="R" if bone.ends_with(".R") else ("L" if bone.ends_with(".L") else "")
 if side.is_empty():return ""
 if bone.begins_with("UpperArm") or bone.begins_with("Shoulder"):return "upper_"+side
 if bone.begins_with("LowerArm"):return "lower_"+side
 if bone.begins_with("Wrist") or bone.begins_with("Index") or bone.begins_with("Middle") or bone.begins_with("Ring") or bone.begins_with("Pinky") or bone.begins_with("Thumb"):return "hand_"+side
 return ""

static func _segment_frame(actor:Node3D,from:String,to:String)->Transform3D:
 var start:=rest_point(actor,from);var finish:=rest_point(actor,to)
 var d:Vector3=(finish-start).normalized()
 var u:Vector3=d.cross(Vector3.BACK if absf(d.z)<.91 else Vector3.UP).normalized()
 return Transform3D(Basis(u,d,u.cross(d).normalized()),start)

# Independent local bone transforms: bake only the original authored
# sword-idle finger curl, never mutate the live hero's playing animation.
static func _grip_binds(actor: Node3D, skin: Skin, kind: String) -> Dictionary:
 var sk: Skeleton3D = actor.rig.skeleton
 var clip: Animation
 for candidate in actor.rig.available:
  if str(candidate).to_lower().replace("|", "_").ends_with("idle_sword" if kind=="swordsman" else "idle_neutral"):
   clip = actor.rig.player.get_animation(candidate)
   break
 if not clip: return {}
 var rotations: Dictionary = {}
 for t in range(clip.get_track_count()):
  if clip.track_get_type(t) != Animation.TYPE_ROTATION_3D: continue
  var name: String = str(clip.track_get_path(t)).get_slice(":", 1)
  if not name.ends_with(".L" if kind=="elf" else ".R") or not (name.begins_with("Index") or name.begins_with("Middle") or name.begins_with("Ring") or name.begins_with("Pinky") or name.begins_with("Thumb")): continue
  var id: int = sk.find_bone(name)
  if id >= 0: rotations[id] = clip.rotation_track_interpolate(t, 0.1)
 var globals: Dictionary = {}
 for id in range(sk.get_bone_count()):
  var transform: Transform3D = sk.get_bone_rest(id)
  if rotations.has(id):
   transform.basis = Basis(rotations[id]).scaled(transform.basis.get_scale())
  var parent: int = sk.get_bone_parent(id)
  if parent >= 0:
   if not globals.has(parent): return {}
   transform = globals[parent] * transform
  globals[id] = transform
 var binds: Dictionary = {}
 for b in range(skin.get_bind_count()):
  var id: int = sk.find_bone(skin.get_bind_name(b))
  if id < 0: id = skin.get_bind_bone(b)
  if globals.has(id):
   binds[b] = actor.global_transform.affine_inverse() * sk.global_transform * globals[id] * skin.get_bind_pose(b)
 return binds

static func arms(actor:Node3D,kind:String,drink:bool=false)->Dictionary:
 # Copy only actual arm/hand triangles from the playable authored body
 # using their dominant skin bones. Preserve material, UVs, normals and
 # vertex colour, rather than placing generic polygon gloves on the model.
 if not is_instance_valid(actor) or not actor.has_skeleton():return {}
 var body:MeshInstance3D=actor.visual.find_child("ForgedHeroBody",true,false)
 if not is_instance_valid(body):body=actor.visual.find_child("Medieval_Body",true,false)
 if not is_instance_valid(body) or not is_instance_valid(body.skin):return {}
 var sk:Skeleton3D=actor.rig.skeleton;var skin:Skin=body.skin
 var parts:Dictionary={}
 var frames:Dictionary={}
 var lengths:Dictionary={}
 for side in ["L","R"]:
  frames["upper_"+side]=_segment_frame(actor,"UpperArm."+side,"LowerArm."+side)
  frames["lower_"+side]=_segment_frame(actor,"LowerArm."+side,"Wrist."+side)
  var hand_kind:String=("swordsman" if drink else ("arrow" if kind=="elf" else kind)) if side=="R" else "elf"
  frames["hand_"+side]=frame(actor,hand_kind)
  lengths["upper_"+side]=rest_point(actor,"UpperArm."+side).distance_to(rest_point(actor,"LowerArm."+side))
  lengths["lower_"+side]=rest_point(actor,"LowerArm."+side).distance_to(rest_point(actor,"Wrist."+side))
  for label in ["upper_","lower_","hand_"]:parts[label+side]=ArrayMesh.new()
 var wrist_samples:Dictionary={"L":[],"R":[]}
 var count:int=skin.get_bind_count()
 var binds:Array[Transform3D]=[];binds.resize(count)
 var bone_parts:=PackedStringArray();bone_parts.resize(count)
 var bind_normals:Array[Basis]=[];bind_normals.resize(count)
 var bind_names:=PackedStringArray();bind_names.resize(count)
 var valid_binds:=PackedByteArray();valid_binds.resize(count)
 var curled_binds:Array[Transform3D]=[];curled_binds.resize(count)
 var curled_normals:Array[Basis]=[];curled_normals.resize(count)
 var curled_valid:=PackedByteArray();curled_valid.resize(count)
 var actor_to_skel:Transform3D=actor.global_transform.affine_inverse()*sk.global_transform
 var local_frames:Dictionary={}
 for tag in frames:local_frames[tag]=(frames[tag] as Transform3D).affine_inverse()
 var curled_tag:String="hand_R" if drink else ("hand_L" if kind=="elf" else "hand_R")
 var measure_wrists:bool=kind in ["mage","elf"]
 var curled: Dictionary = _grip_binds(actor, skin, "swordsman" if drink else kind) if drink or kind in ["swordsman","mage","elf"] else {}
 for b:int in curled:
  if b<0 or b>=count:continue
  curled_binds[b]=curled[b];curled_normals[b]=curled_binds[b].basis.inverse().transposed();curled_valid[b]=1
 for b in range(skin.get_bind_count()):
  var idx:=skin.get_bind_bone(b)
  if idx<0:idx=sk.find_bone(skin.get_bind_name(b))
  if idx<0:continue
  binds[b]=actor_to_skel*sk.get_bone_global_rest(idx)*skin.get_bind_pose(b)
  bind_normals[b]=binds[b].basis.inverse().transposed();valid_binds[b]=1
  bind_names[b]=str(sk.get_bone_name(idx))
  bone_parts[b]=_arm_part(sk.get_bone_name(idx))
 for surface in range(body.mesh.get_surface_count()):
  var ar:Array=body.mesh.surface_get_arrays(surface)
  if ar[Mesh.ARRAY_BONES]==null or ar[Mesh.ARRAY_WEIGHTS]==null:continue
  var verts:PackedVector3Array=ar[Mesh.ARRAY_VERTEX]
  var normals:PackedVector3Array=ar[Mesh.ARRAY_NORMAL]
  var bones:PackedInt32Array=ar[Mesh.ARRAY_BONES];var weights:PackedFloat32Array=ar[Mesh.ARRAY_WEIGHTS]
  var uv:PackedVector2Array=ar[Mesh.ARRAY_TEX_UV] if ar[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
  var colors:PackedColorArray=ar[Mesh.ARRAY_COLOR] if ar[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
  var stride:int=bones.size()/maxi(verts.size(),1)
  if stride<=0:continue
  var tags:=PackedStringArray();tags.resize(verts.size())
  var pos:=PackedVector3Array();pos.resize(verts.size())
  var norm:=PackedVector3Array();norm.resize(verts.size())
  for i in range(verts.size()):
   var strongest:float=-1.;var bind_id:int=0
   var vertex_offset:=i*stride
   for j in range(vertex_offset,vertex_offset+stride):
    var w:float=weights[j]
    if w>strongest:strongest=w;bind_id=bones[j]
   if bind_id<0 or bind_id>=count or valid_binds[bind_id]==0:continue
   tags[i]=bone_parts[bind_id]
   var trans:Transform3D=binds[bind_id]
   pos[i]=trans*verts[i]
   norm[i]=(bind_normals[bind_id]*normals[i]).normalized() if normals.size()>i else Vector3.UP
   if tags[i] == curled_tag and not curled.is_empty():
    var wp := Vector3.ZERO
    var wn := Vector3.ZERO
    var sum := 0.0
    for j in range(vertex_offset,vertex_offset+stride):
     var wt: float = weights[j]
     var bid: int = bones[j]
     if wt <= 0.00001 or bid<0 or bid>=count or curled_valid[bid]==0: continue
     var weighted: Transform3D = curled_binds[bid]
     wp += (weighted * verts[i]) * wt
     if normals.size()>i: wn += (curled_normals[bid] * normals[i]) * wt
     sum += wt
    if sum > 0.00001:
     pos[i] = wp / sum
     if wn.length_squared()>0.00001: norm[i] = wn.normalized()
   if measure_wrists and tags[i].begins_with("hand_"):
    var side:String=tags[i].get_slice("_",1)
    # The cloth sleeve meets the real visible wrist rim, not the joint
    # pivot (which lies slightly inside the hand). Keep the same weapon
    # pose and close the observed narrow first-person cuff seam.
    if bind_names[bind_id]=="Wrist."+side:
     wrist_samples[side].append(pos[i])
  var indices:PackedInt32Array=ar[Mesh.ARRAY_INDEX] if ar[Mesh.ARRAY_INDEX]!=null else PackedInt32Array(range(verts.size()))
  var builders:Dictionary={}
  for i in range(0,indices.size(),3):
   var p0:int=indices[i];var p1:int=indices[i+1];var p2:int=indices[i+2]
   var tag:String=tags[p0] if tags[p0]==tags[p1] or tags[p0]==tags[p2] else (tags[p1] if tags[p1]==tags[p2] else "")
   if tag.is_empty() or not frames.has(tag) or (drink and tag!="hand_R"):continue
   if not builders.has(tag):
    var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(body.get_active_material(surface));builders[tag]=st
   var tool:SurfaceTool=builders[tag]
   var local:Transform3D=local_frames[tag]
   for j in [p0,p1,p2]:
    tool.set_normal((local.basis*norm[j]).normalized())
    if uv.size()>j:tool.set_uv(uv[j])
    if colors.size()>j:tool.set_color(colors[j])
    tool.add_vertex(local*pos[j])
  for tag in builders:
   var st:SurfaceTool=builders[tag]
   st.index()
   if uv.size()>0:st.generate_tangents()
   st.commit(parts[tag])
 var result:Dictionary={}
 for part in parts:
  var mesh:ArrayMesh=parts[part]
  if mesh.get_surface_count()==0:continue
  var n:=MeshInstance3D.new();n.name="Authentic_"+part;n.mesh=mesh;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  if lengths.has(part):n.set_meta("segment_length",lengths[part])
  elif part.begins_with("hand_"):
   var side:String=part.get_slice("_",1)
   var seam:Vector3=rest_point(actor,"Wrist."+side)
   if kind in ["mage","elf"] and not wrist_samples[side].is_empty():
    seam=Vector3.ZERO
    for point:Vector3 in wrist_samples[side]:seam+=point
    seam/=float(wrist_samples[side].size())
   n.set_meta("wrist_offset",(local_frames[part] as Transform3D)*seam)
  result[part]=n
 return result
