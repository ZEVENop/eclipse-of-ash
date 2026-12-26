extends RefCounted
## Player-only art upgrade: live original horse skeleton, animation driver,
## mount collision, rider socket and controls are never replaced.
const PATH := "res://assets/actors/player_v37/knight_warhorse.glb"
const META := "knight_warhorse_v37"
static func _matching_skin(a:Skin,b:Skin)->bool:
 if a==null or b==null or a.get_bind_count()!=b.get_bind_count():return false
 for i in a.get_bind_count():
  if a.get_bind_name(i)!=b.get_bind_name(i) or a.get_bind_bone(i)!=b.get_bind_bone(i):return false
  if not a.get_bind_pose(i).is_equal_approx(b.get_bind_pose(i)):return false
 return true
static func _load_variant(h:Node3D)->Dictionary:
 var source:=load(PATH) as PackedScene
 if source==null:return {}
 var model:=source.instantiate()
 var entries:Array=[]
 for node:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  var live:=h.visual.find_child(str(node.name),true,false) as MeshInstance3D
  if not is_instance_valid(live) or not _matching_skin(live.skin,node.skin):
   model.free();return {}
  var overrides:Array=[]
  for i in live.mesh.get_surface_count():overrides.append(live.get_surface_override_material(i))
  entries.append({"node":live,"original":live.mesh,"overrides":overrides,"variant":node.mesh})
 model.free()
 if entries.size()!=4:return {}
 return {"entries":entries,"active":false}
static func apply(h:Node3D,active:bool)->bool:
 if not is_instance_valid(h) or not is_instance_valid(h.visual):return false
 var d:Dictionary=h.get_meta(META,{})
 if d.is_empty():
  if not active:return true
  d=_load_variant(h)
  if d.is_empty():return false
  h.set_meta(META,d)
 if d.active==active:return true
 for item in d.entries:
  var live:MeshInstance3D=item.node
  if not is_instance_valid(live):return false
  live.mesh=item.variant if active else item.original
  # The old per-surface overrides are restored exactly for other classes.
  for i in live.mesh.get_surface_count():
   live.set_surface_override_material(i,null if active else item.overrides[i])
 d.active=active
 return true
