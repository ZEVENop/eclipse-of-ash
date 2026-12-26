extends SceneTree
func _initialize():call_deferred("run")
func diff(a:Transform3D,b:Transform3D)->float:
 return maxf(a.origin.distance_to(b.origin),maxf(a.basis.x.distance_to(b.basis.x),maxf(a.basis.y.distance_to(b.basis.y),a.basis.z.distance_to(b.basis.z))))
func run():
 var r=load("res://world/realm.gd").new();root.add_child(r);r.build()
 var before:Dictionary={}
 for row in r.road_visual_rows:
  for n in row.find_children("*","MeshInstance3D",true,false):
   var id:int=n.mesh.get_instance_id()
   if not before.has(id):before[id]=[]
   before[id].append(n.global_transform)
 var terrain_ref:Mesh=r.terrain_mesh.mesh
 var heights:Array[float]=[]
 for z in range(-180,25,5):heights.append(r.height_at(r.path_x(z),z))
 preload("res://world/pbr_polish.gd").apply(r)
 var visual_count:=0
 var max_error:float=0.0
 var transform_parity:bool=true
 for n in r.find_children("CobbleRoadSector*","MultiMeshInstance3D",true,false):
  var id:int=n.multimesh.mesh.get_instance_id()
  for i in range(n.multimesh.instance_count):
   var target:Transform3D=n.global_transform*n.multimesh.get_instance_transform(i)
   var found:int=-1
   var minimum:float=INF
   if before.has(id):
    for j in range(before[id].size()):
     var e:float=diff(before[id][j],target)
     if e<minimum:minimum=e;found=j
   if found<0:transform_parity=false
   else:
    before[id].remove_at(found)
    max_error=maxf(max_error,minimum)
    transform_parity=transform_parity and minimum<.0001
   visual_count+=1
 for arr in before.values():transform_parity=transform_parity and arr.is_empty()
 var same_heights:bool=terrain_ref==r.terrain_mesh.mesh
 for z in range(-180,25,5):
  var idx:int=(z+180)/5
  same_heights=same_heights and absf(heights[idx]-r.height_at(r.path_x(z),z))<.00001
 var s:Dictionary=r.road_visual_stats
 var ok:bool=transform_parity and same_heights and s.instances==s.original_meshes and s.batch_calls<s.original_meshes and visual_count==s.instances
 print("ROAD_BATCH_REGRESSION ","PASS" if ok else "FAIL"," transform_parity=",transform_parity," max_transform_error=",max_error," height_parity=",same_heights," stats=",s," visual_count=",visual_count)
 quit(0 if ok else 1)
