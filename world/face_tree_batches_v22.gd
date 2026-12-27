extends Node3D
## Render repeated original living trees in short corridor sectors.
## Exact imported meshes/materials are instanced, including the real moving
## eyeball and lid transforms. Individual face pivots still animate normally.
var groups:Array[Dictionary]=[]
var enabled:=true
var saved_submissions:=0
var source_submissions:=0
var static_refresh:=true

func build(realm:Node3D)->void:
 name="LivingFaceTreeDrawBatches"
 var bins:Dictionary={}
 var inverse:=global_transform.affine_inverse()
 for tree in realm.landmarks:
  if not is_instance_valid(tree) or str(tree.get_meta("static_asset_path","")).get_file()!="face_tree.glb":continue
  # A 26m stretch includes both sides of the path, preserving per-sector
  # camera/frustum culling instead of one giant network-wide MultiMesh.
  var sector:=floori(tree.global_position.z/26.0)
  var origin:=Vector3(realm.path_x((float(sector)+.5)*26.0),0,(float(sector)+.5)*26.0)
  for item in tree.find_children("*","MeshInstance3D",true,false):
   var m:=item as MeshInstance3D
   if not m.mesh or m.skin or m.material_overlay or not m.visible:continue
   var materials:Array[Material]=[]
   var key:="%d:%d:%d:%d"%[sector,m.mesh.get_instance_id(),m.cast_shadow,m.layers]
   var safe:=true
   for i in range(m.mesh.get_surface_count()):
    var material:Material=m.get_active_material(i)
    if not material is StandardMaterial3D or material.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:safe=false;break
    materials.append(material);key+=":"+str(material.get_instance_id())
   if not safe or materials.is_empty():continue
   if not bins.has(key):
    bins[key]={"origin":origin,"mesh":m.mesh,"materials":materials,"shadow":m.cast_shadow,"layers":m.layers,"members":[],"moving":not str(m.name).contains("_Combined")}
   bins[key].members.append({"mesh":m,"tree":tree})
 for b in bins.values():
  if b.members.size()<2:continue
  var local_mesh:Mesh=b.mesh.duplicate() as Mesh
  for i in range(b.materials.size()):local_mesh.surface_set_material(i,b.materials[i])
  var mm:=MultiMesh.new()
  mm.transform_format=MultiMesh.TRANSFORM_3D
  mm.mesh=local_mesh
  mm.instance_count=b.members.size()
  var batch:=MultiMeshInstance3D.new()
  batch.name="FaceTreeSector_"+str(groups.size())
  batch.multimesh=mm
  batch.cast_shadow=b.shadow
  batch.layers=b.layers
  batch.position=b.origin
  add_child(batch)
  var aabb:=AABB()
  var first:=true
  for i in range(b.members.size()):
   var source:MeshInstance3D=b.members[i].mesh
   var tr:Transform3D=batch.global_transform.affine_inverse()*source.global_transform
   mm.set_instance_transform(i,tr)
   var box:AABB=tr*source.mesh.get_aabb()
   aabb=box if first else aabb.merge(box)
   first=false
   source.hide()
  # Blink motion is entirely contained within the expanded authored bounds.
  batch.custom_aabb=aabb.grow(1.0)
  b["batch"]=batch
  groups.append(b)
  source_submissions+=b.members.size()*b.materials.size()
  saved_submissions+=(b.members.size()-1)*b.materials.size()
 print("FACE_TREE_BATCH22 source=",source_submissions," saved=",saved_submissions," groups=",groups.size())

func sync(refresh_static:bool=false)->void:
 if not enabled:return
 for b in groups:
  if not refresh_static and not static_refresh and not b.moving:continue
  var vis:MultiMeshInstance3D=b.batch
  var mm:MultiMesh=vis.multimesh
  var inv:=vis.global_transform.affine_inverse()
  var count:=0
  for rec in b.members:
   if not is_instance_valid(rec.tree) or not is_instance_valid(rec.mesh) or not rec.tree.is_visible_in_tree():continue
   mm.set_instance_transform(count,inv*rec.mesh.global_transform)
   count+=1
  if mm.visible_instance_count!=count:mm.visible_instance_count=count
  vis.visible=count>0
 static_refresh=false

func set_enabled(on:bool)->void:
 if enabled==on:return
 enabled=on
 for b in groups:
  b.batch.visible=on
  for rec in b.members:
   if is_instance_valid(rec.mesh):rec.mesh.visible=not on
 if on:sync(true)


## Existing imported native LOD indices only. Preserve every close
## tree and all independent eye/lid transforms; opt in on mobile.
func update_mobile_lod(viewer:Vector3,quality:String,mobile:bool,perf_tier:int)->void:
 for group in groups:
  var n:MultiMeshInstance3D=group.batch
  if not is_instance_valid(n):continue
  var desired:float=1.
  if enabled and mobile and quality!="high":
   var distance:float=INF
   for rec in group.members:
    if not is_instance_valid(rec.tree) or not rec.tree.is_visible_in_tree():continue
    var d:Vector3=rec.tree.global_position-viewer
    distance=minf(distance,Vector2(d.x,d.z).length())
   # Hysteresis prevents oscillation as player nears a living face tree.
   var boundary:float=19. if quality=="low" else (24. if perf_tier>=1 else 30.)
   if n.lod_bias<.99:boundary-=3.
   if distance>boundary:desired=.15 if quality=="low" else (.42 if perf_tier>=1 else .65)
  if not is_equal_approx(n.lod_bias,desired):n.lod_bias=desired
