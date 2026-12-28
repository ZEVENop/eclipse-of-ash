extends RefCounted
## Refinish only the existing living-tree bark/moss surfaces. Original
## mesh instances, sector batches, motion, collision, and eye resources
## remain intact. Low and pressured mobile restore original materials.
var realm:Node3D
var requested:=false
var active:=false
var detail_normals:=false
var source_records:Array[Dictionary]=[]
var batch_records:Array[Dictionary]=[]
var replacements:Dictionary={}

func wanted(m:Material)->bool:
 if not m is StandardMaterial3D:return false
 var n:=str(m.resource_name).to_lower()
 return n.contains("ancient_furrowed_bark") or n.contains("twilit_moss")

func replacement(old:StandardMaterial3D)->StandardMaterial3D:
 if replacements.has(old):return replacements[old]
 var n:=str(old.resource_name).to_lower()
 var fresh:=old.duplicate() as StandardMaterial3D
 fresh.albedo_color=Color.WHITE
 fresh.albedo_texture=load("res://assets/cosmic/mature_face_bark/mature_moss_color.jpg") if n.contains("moss") else load("res://assets/cosmic/mature_face_bark/mature_bark_color.jpg")
 fresh.roughness=.94
 fresh.metallic=0.
 fresh.normal_texture=load("res://assets/cosmic/mature_face_bark/mature_bark_normal.jpg")
 fresh.normal_scale=.64
 fresh.normal_enabled=false
 replacements[old]=fresh
 return fresh

func setup(r:Node3D)->void:
 realm=r
 for tree in r.landmarks:
  if not is_instance_valid(tree) or str(tree.get_meta("static_asset_path","")).get_file()!="face_tree.glb":continue
  for item in tree.find_children("*","MeshInstance3D",true,false):
   var n:=item as MeshInstance3D
   if not n.mesh or n.material_override!=null:continue
   for i in n.mesh.get_surface_count():
    var old:Material=n.get_active_material(i)
    if wanted(old):source_records.append({"n":n,"surface":i,"old":n.get_surface_override_material(i),"new":replacement(old)})
 if not is_instance_valid(r.face_tree_draw_batches):return
 for group in r.face_tree_draw_batches.groups:
  var n:MultiMeshInstance3D=group.batch
  if not is_instance_valid(n) or not n.multimesh or not n.multimesh.mesh:continue
  var mesh:Mesh=n.multimesh.mesh
  for i in mesh.get_surface_count():
   var old:Material=mesh.surface_get_material(i)
   if wanted(old):batch_records.append({"mesh":mesh,"surface":i,"old":old,"new":replacement(old)})

func set_requested(on:bool)->void:
 requested=on
 tick()

func tick()->void:
 if not is_instance_valid(realm):return
 var on:bool=requested and realm.quality!="low" and (not realm.mobile_scene or realm.perf_tier<3)
 var use_normals:bool=on and (not realm.mobile_scene or realm.quality=="high")
 if detail_normals!=use_normals:
  detail_normals=use_normals
  for m in replacements.values():m.normal_enabled=use_normals
 if active==on:return
 active=on
 for d in source_records:
  if is_instance_valid(d.n):d.n.set_surface_override_material(d.surface,d.new if on else d.old)
 for d in batch_records:d.mesh.surface_set_material(d.surface,d.new if on else d.old)
