extends SceneTree
const Roster=preload("res://world/monster_roster_v13.gd")
var failures:=0
func _initialize():call_deferred("run")
func run():
 var paths:Array=[]
 for r in Roster.all_records():
  if int(r.number) in [29,30,31,48]:continue
  paths.append([int(r.number),str(r.id),str(r.authored_model)])
 paths.append([51,"survival_crypt_zombie","res://assets/actors/survival_crypt_zombie.glb"])
 var base_sum:=0
 var coarse_sum:=0
 var all_lod_surfaces:=0
 var all_surfaces:=0
 for row in paths:
  var id:String=row[1]
  var path:String=row[2]
  var ps:=load(path) as PackedScene
  if not is_instance_valid(ps):
   print("MONSTER_LOD_FAIL missing imported scene ",id);failures+=1;continue
  var n:=ps.instantiate()
  root.add_child(n)
  var full:=0
  var coarse:=0
  var lod_surfaces:=0
  var surfaces:=0
  for m:MeshInstance3D in n.find_children("*","MeshInstance3D",true,false):
   var mesh:=m.mesh as ArrayMesh
   if not mesh:continue
   var surf:Array=mesh.get("_surfaces")
   for q:Dictionary in surf:
    surfaces+=1
    var ic:int=int(q.get("index_count",0))
    var tri:int=ic/3
    full+=tri
    if q.has("lods") and q.lods.size()>=2:
     var data:PackedByteArray=q.lods[-1]
     var stride:int=q.index_data.size()/maxi(ic,1)
     var reduced:int=data.size()/maxi(stride,1)/3
     if reduced>0 and reduced<tri:lod_surfaces+=1;coarse+=reduced
     else:coarse+=tri
    else:coarse+=tri
  if full<=0 or (full>=3000 and lod_surfaces==0):
   print("MONSTER_LOD_FAIL no LOD on substantial asset ",id," full=",full);failures+=1
  print("MONSTER_LOD_PASS ",id," surfaces=",surfaces," lod_surfaces=",lod_surfaces," tris=",full," farthest_available=",coarse)
  base_sum+=full;coarse_sum+=coarse;all_lod_surfaces+=lod_surfaces;all_surfaces+=surfaces
  n.free();await process_frame
 print("MONSTER_LOD_RESULT failures=",failures," surfaces=",all_surfaces," lod_surfaces=",all_lod_surfaces," full=",base_sum," coarse=",coarse_sum)
 quit(failures)
