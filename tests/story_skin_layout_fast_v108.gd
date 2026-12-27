extends SceneTree
const Batch=preload("res://world/skinned_surface_batches_v103.gd")
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("LAYOUT108_PASS " if ok else "LAYOUT108_FAIL ")+msg)
 if not ok:failures+=1
# Original C54 decoded geometry eligibility and grouping, independently
# repeated here to prove the metadata-only query has the same output.
func reference(mesh:ArrayMesh,mi:MeshInstance3D)->Array[Dictionary]:
 var groups:Array[Dictionary]=[]
 for i in range(mesh.get_surface_count()):
  if mesh.surface_get_primitive_type(i)!=Mesh.PRIMITIVE_TRIANGLES:return []
  var a:Array=mesh.surface_get_arrays(i)
  if a.size()!=Mesh.ARRAY_MAX or a[Mesh.ARRAY_VERTEX]==null or a[Mesh.ARRAY_INDEX]==null:return []
  for j in range(Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM3+1):
   if a[j]!=null and not a[j].is_empty():return []
  var fmt:int=mesh.surface_get_format(i)
  var material:Material=mi.get_active_material(i)
  var base:Material=mesh.surface_get_material(i)
  var target:int=-1
  if material is StandardMaterial3D and material.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED:
   for g in groups.size():
    var sample:int=groups[g].parts[0]
    if groups[g].format==fmt and mesh.surface_get_material(sample)==base and Batch.same_material(groups[g].material,material):
     target=g;break
  if target<0:groups.append({"parts":[i],"format":fmt,"material":material})
  else:groups[target].parts.append(i)
 return groups
func sample(meshes:Array[MeshInstance3D],fast:bool)->int:
 var start:int=Time.get_ticks_usec()
 for _i in range(40):
  for m in meshes:
   if fast:Batch._layout(m.mesh,m)
   else:reference(m.mesh,m)
 return Time.get_ticks_usec()-start
func run():
 var meshes:Array[MeshInstance3D]=[]
 for name in ["b05_25","b05_26","b05_28"]:
  # exact sky roster, resolved by path to avoid mistaken substitute assets
  var source:PackedScene
  for file in DirAccess.get_files_at("res://assets/actors"):
   if file.begins_with(name+"_") and file.ends_with(".glb"):source=load("res://assets/actors/"+file);break
  if not source:continue
  var model:Node3D=source.instantiate();root.add_child(model)
  for m in model.find_children("*","MeshInstance3D",true,false):
   if m.mesh is ArrayMesh and m.skin and m.mesh.get_surface_count()>1:meshes.append(m)
 var horse:Node3D=load("res://assets/actors/horse_rigged.glb").instantiate();root.add_child(horse)
 for name in ["RiderSaddle","IronChamfron","RiderReins"]:meshes.append(horse.find_child(name,true,false))
 var exact:=true;var count:=0
 for m in meshes:
  var old:=reference(m.mesh,m);var now:=Batch._layout(m.mesh,m)
  if old!=now:exact=false
  count+=m.mesh.get_surface_count()
 check(meshes.size()>=6 and count>40 and exact,"Actual authored mesh layout identical to reference decoding")
 # Non-indexed and custom-attribute meshes remain rejected.
 var arr:Array=[];arr.resize(Mesh.ARRAY_MAX);arr[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3.ZERO,Vector3.UP,Vector3.RIGHT])
 var no_idx:=ArrayMesh.new();no_idx.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
 var invalid:=MeshInstance3D.new();invalid.mesh=no_idx;root.add_child(invalid)
 check(Batch._layout(no_idx,invalid).is_empty() and reference(no_idx,invalid).is_empty(),"Non-indexed mesh rejected by both")
 arr[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2])
 arr[Mesh.ARRAY_CUSTOM0]=PackedByteArray([255,0,0,255,0,255,0,255,0,0,255,255])
 var custom:=ArrayMesh.new();custom.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr,[],{},Mesh.ARRAY_CUSTOM_RGBA8_UNORM<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
 invalid.mesh=custom
 check(custom.get_surface_count()==1 and Batch._layout(custom,invalid).is_empty() and reference(custom,invalid).is_empty(),"Indexed custom-attribute mesh rejected by both")

 var old_a:=sample(meshes,false);var fast_a:=sample(meshes,true);var fast_b:=sample(meshes,true);var old_b:=sample(meshes,false)
 print("LAYOUT108_BENCH meshes ",meshes.size()," surfaces ",count," original_usec ",old_a," ",old_b," fast_usec ",fast_a," ",fast_b)
 check(fast_a<old_a and fast_b<old_b,"Repeated native eligibility checks faster without geometry decompression")
 print("LAYOUT108_RESULT ",failures);quit(failures)
