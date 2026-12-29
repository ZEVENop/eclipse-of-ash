extends RefCounted
## Apply only the two verified mobile geometry/material derivatives. The
## original live actor, skeleton, animation library, collision state and
## roster are never replaced. Legacy restores the same mesh resources.
const PATHS:Dictionary={
 "res://assets/actors/b02_11_goblin_shaman.glb":"res://assets/actors/astra_v163/b02_11_goblin_shaman.glb",
 "res://assets/actors/b02_13_armored_hobgoblin.glb":"res://assets/actors/astra_v163/b02_13_armored_hobgoblin.glb",
}
static var _cache:Dictionary={}
static func _skin_equal(a:Skin,b:Skin)->bool:
 if a==null or b==null or a.get_bind_count()!=b.get_bind_count():return false
 for i in a.get_bind_count():
  if a.get_bind_name(i)!=b.get_bind_name(i) or a.get_bind_bone(i)!=b.get_bind_bone(i) or a.get_bind_pose(i)!=b.get_bind_pose(i):return false
 return true
static func apply(actor:Node3D,enabled:bool)->bool:
 var key:String=str(actor.get_meta("model_source",""))
 if not PATHS.has(key) or not is_instance_valid(actor.visual):return false
 var saved:Dictionary=actor.get_meta("astra_original_meshes",{})
 if not enabled:
  if saved.is_empty():return false
  for path in saved:
   var n:=actor.visual.get_node_or_null(path) as MeshInstance3D
   if is_instance_valid(n):n.mesh=saved[path]
  actor.remove_meta("astra_original_meshes")
  return true
 if not saved.is_empty():return true
 if not _cache.has(key):
  var pack:=load(PATHS[key]) as PackedScene
  if pack==null:return false
  var tmp:Node=pack.instantiate()
  var resources:Dictionary={}
  for n:MeshInstance3D in tmp.find_children("*","MeshInstance3D",true,false):
   if n.mesh!=null and n.skin!=null:resources[tmp.get_path_to(n)]={"mesh":n.mesh,"skin":n.skin,"transform":n.transform}
  tmp.free()
  if resources.size()!=(2 if key.contains("shaman") else 3):return false
  _cache[key]=resources
 var candidate:Dictionary=_cache[key]
 for path in candidate:
  var n:=actor.visual.get_node_or_null(path) as MeshInstance3D
  if n==null or n.mesh==null or not _skin_equal(n.skin,candidate[path].skin) or n.transform!=candidate[path].transform or n.material_override!=null:return false
  for i in n.mesh.get_surface_count():
   if n.get_surface_override_material(i)!=null:return false
  saved[path]=n.mesh
 actor.set_meta("astra_original_meshes",saved)
 for path in candidate:
  var n:=actor.visual.get_node(path) as MeshInstance3D
  n.mesh=candidate[path].mesh
 return true
