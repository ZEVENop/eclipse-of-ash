extends SceneTree
const Batch=preload("res://world/skinned_surface_batches_v103.gd")
const Crew=preload("res://world/sky_crew_v19.gd")
class MockRetro extends Node3D:
 var floaters:Array[Dictionary]=[]
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("CACHE106_PASS " if ok else "CACHE106_FAIL ")+msg)
 if not ok:failures+=1
func run():
 Batch.mesh_cache.clear()
 var world:=MockRetro.new();root.add_child(world)
 for p in [Vector3(0,70,0),Vector3(65,70,0),Vector3(400,70,0)]:
  var castle:=Node3D.new();world.add_child(castle);castle.position=p;world.floaters.append({"node":castle})
 var crew:=Crew.new();world.add_child(crew);crew.build(world);crew.set_process(false)
 var first:Dictionary={};var repeat_exact:=true;var max_size:=0
 for cycle in range(6):
  for view in [Vector3(0,55,15),Vector3(400,55,15)]:
   for i in range(12):crew.update_crew(.31,view,view)
   max_size=maxi(max_size,Batch.mesh_cache.size())
   for a in crew.get_children():
    var role:String=a.get_meta("citadel_role","")
    for rec in a.get_meta("ambient_skin_batches",[]):
     var key:String=role+":"+str(rec.node.name)
     if first.has(key) and first[key]!=rec.merged:repeat_exact=false
     else:first[key]=rec.merged
 print("CACHE106_STREAM cache ",Batch.mesh_cache.size()," max ",max_size," layouts ",first.size())
 check(first.size()==3 and repeat_exact and max_size<=6,"Repeated actual sky crew streaming reuses same mesh resources")
 var source:Node3D=load("res://assets/actors/horse_rigged.glb").instantiate();root.add_child(source)
 var reins:MeshInstance3D=source.find_child("RiderReins",true,false)
 var retained:Array[MeshInstance3D]=[]
 var bound:=true
 for i in range(22):
  var holder:=Node3D.new();root.add_child(holder)
  var mi:=MeshInstance3D.new();mi.name="RiderReins";mi.mesh=reins.mesh.duplicate();mi.skin=reins.skin;holder.add_child(mi)
  var records:Array=Batch.prepare(holder)
  if records.size()!=1 or mi.mesh.get_surface_count()!=1:bound=false
  if i==0:retained.append(mi)
  else:holder.queue_free()
  await process_frame
  if Batch.mesh_cache.size()>Batch.MAX_CACHE_MESHES:bound=false
 check(bound and Batch.mesh_cache.size()==Batch.MAX_CACHE_MESHES,"LRU bounded under 22 distinct valid real tack mesh resources")
 check(is_instance_valid(retained[0]) and retained[0].mesh.get_surface_count()==1,"Eviction never removes live actor geometry")
 var retained_sources:=true
 for entry in Batch.mesh_cache.values():
  if not is_instance_valid(entry.source) or not is_instance_valid(entry.derived):retained_sources=false
 check(retained_sources,"Cache retains source identity and derived resources for stable reuse")
 print("CACHE106_RESULT ",failures)
 world.queue_free();source.queue_free();await process_frame;quit(failures)
