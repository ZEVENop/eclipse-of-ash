extends RefCounted
## Appearance-only Simple Knight refinement of the seven existing giant
## Mossvale clusters. Existing original transforms, collision and small
## mushrooms survive. Split a mixed static batch only when necessary.
const MODEL="res://assets/world/mossvale_mature/mature_mushroom.glb"
var realm:Node3D
var requested:=false
var active:=false
var meshes:Dictionary={}
var cap:StandardMaterial3D
var stem:StandardMaterial3D
var mixed_count:=0
var giant_surfaces:=0
func setup(r:Node3D)->void:
 realm=r
func _load_meshes()->bool:
 if not meshes.is_empty():return true
 var packed:=load(MODEL) as PackedScene
 if packed==null:return false
 var tmp:=packed.instantiate()
 for raw in tmp.find_children("*","MeshInstance3D",true,false):
  var mi:=raw as MeshInstance3D
  if mi.mesh==null or mi.mesh.get_surface_count()!=1:continue
  var kind:="cap" if str(mi.name).to_lower().contains("cap") else "stem"
  var mat:=mi.get_active_material(0) as StandardMaterial3D
  if mat==null:continue
  var copy:=mi.mesh.duplicate() as Mesh
  var local:=mat.duplicate() as StandardMaterial3D
  local.roughness=.78 if kind=="cap" else .85
  local.metallic=0.
  local.metallic_specular=.18
  local.albedo_color=Color(.66,.60,.76) if kind=="cap" else Color(.76,.67,.58)
  if kind=="cap":
   local.emission_enabled=true
   local.emission_texture=local.albedo_texture
   local.emission=Color(.16,.075,.24)
   local.emission_energy_multiplier=.30
   cap=local
  else:stem=local
  copy.surface_set_material(0,local);meshes[kind]=copy
 tmp.free()
 return meshes.has("cap") and meshes.has("stem")
func _set_transforms(mm:MultiMesh,ts:Array)->void:
 mm.instance_count=ts.size()
 for i in range(ts.size()):mm.set_instance_transform(i,ts[i])
func _apply(on:bool)->void:
 if on==active:return
 if on and not _load_meshes():return
 for rec:Dictionary in realm.mossvale_giant_records:
  var kind:String=rec.kind
  if rec.has("single"):
   var mi:MeshInstance3D=rec.single
   if not is_instance_valid(mi):continue
   mi.mesh=meshes[kind] if on else rec.old_mesh
   mi.set_surface_override_material(0,mi.mesh.surface_get_material(0) if on else rec.old_override)
   continue
  var original:MultiMeshInstance3D=rec.node
  if not is_instance_valid(original):continue
  var mm:=original.multimesh
  if rec.small.is_empty():
   mm.mesh=meshes[kind] if on else rec.old_mesh
   continue
  if on:
   # Keep every real small mushroom as its original resource and transform.
   _set_transforms(mm,rec.small)
   var detail:MultiMeshInstance3D=rec.get("detail")
   if not is_instance_valid(detail):
    detail=MultiMeshInstance3D.new()
    detail.name="MossvaleMature_"+kind+"_"+str(mixed_count)
    detail.multimesh=MultiMesh.new()
    detail.multimesh.transform_format=MultiMesh.TRANSFORM_3D
    detail.multimesh.mesh=meshes[kind]
    _set_transforms(detail.multimesh,rec.giant)
    detail.layers=original.layers;detail.cast_shadow=original.cast_shadow
    realm.add_child(detail);detail.transform=original.transform
    rec.detail=detail
    realm.scenery_batches.append({"node":detail,"small":true,"shadow":rec.shadow,"mossvale_detail_only":true})
    mixed_count+=1
   detail.visible=original.visible
  else:
   _set_transforms(mm,rec.all)
   if is_instance_valid(rec.get("detail")):rec.detail.hide()
 active=on
func set_requested(on:bool)->void:
 requested=on
 tick()
func tick()->void:
 if not is_instance_valid(realm):return
 # Lower quality retains exactly the original low-cost mesh; mobile pressure
 # also falls back instead of letting this cosmetic detail hurt input.
 var wanted:bool=requested and realm.quality!="low" and not (realm.mobile_scene and realm.quality=="medium" and realm.perf_tier>=3)
 _apply(wanted)
 if not active:return
 var normals:bool=realm.quality=="high" or (realm.quality=="medium" and not realm.mobile_scene)
 if cap!=null:
  cap.normal_enabled=normals
  var night:float=1.-realm.day_night.daylight if is_instance_valid(realm.day_night) else 0.
  cap.emission_energy_multiplier=lerpf(.10,.40,night)
 if stem!=null:stem.normal_enabled=normals
func counts()->Dictionary:
 var great:=0;var small:=0;var single:=0
 for rec:Dictionary in realm.mossvale_giant_records:
  if rec.has("single"):great+=1;single+=1
  else:great+=rec.giant.size();small+=rec.small.size()
 return {"giant_surfaces":great,"retained_small_surfaces":small,"single_surfaces":single,"mixed_batch_count":mixed_count,"active":active}
