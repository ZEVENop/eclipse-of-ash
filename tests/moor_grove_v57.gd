extends SceneTree
const Traversal=preload("res://world/traversal_surfaces_v19.gd")
class TerrainStub extends Node3D:
 var tree_templates:Array=[]
 func mesh_height(_x:float,_z:float)->float:return 3.
class RealmStub extends Node3D:
 var terrain_fill:Node3D
 func _ready():terrain_fill=TerrainStub.new();add_child(terrain_fill)
 func water_surface_at(_x:float,_z:float)->float:return INF
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("MOOR57_","PASS" if ok else "FAIL"," ",msg)
 if not ok:failures+=1
func run()->void:
 var r:=RealmStub.new();root.add_child(r)
 var stream:Node3D=load("res://world/expanse_stream.gd").new();r.add_child(stream);stream.build(r)
 var p:=Vector3(-3354.,0,-1321.);p.y=stream.height_at(p.x,p.z)
 stream.ensure_at(p);await physics_frame;await physics_frame
 var count:=0;var batches:=0;var consistent:=true;var safe:=true;var hit_count:=0
 for k:Vector2i in stream.tiles.keys():
  var item:Dictionary=stream.tiles[k]
  if not item.near:continue
  var sx:float=stream.ORIGIN+k.x*stream.TILE;var sz:float=stream.ORIGIN+k.y*stream.TILE
  var biome:float=.5+.5*sin(sx*.0015+sz*.0014)*cos(sz*.0021-sx*.0011)
  var grove:Array[Transform3D]=stream._moor_groves(k,biome,true)
  var far:Array[Transform3D]=stream._moor_groves(k,biome,false)
  if grove.size()!=far.size() or grove.size()>14:consistent=false
  if grove.is_empty():continue
  var n:Node3D=item.node
  var collider:=n.get_node_or_null("MoorGroveTrunkSolids") as StaticBody3D
  if not collider or collider.collision_layer!=7 or collider.get_meta("grove_count",0)!=grove.size():safe=false;continue
  batches+=1
  for i in grove.size():
   var tr:Transform3D=grove[i];var f:Transform3D=far[i];var o:Vector3=n.to_global(tr.origin)
   if not tr.basis.is_equal_approx(f.basis) or absf(tr.origin.x-f.origin.x)>.001 or absf(tr.origin.z-f.origin.z)>.001:consistent=false
   if absf(o.y-stream.height_at(o.x,o.z))>.001 or stream._pad_mask(o.x,o.z) or stream._surface_road_info(o.x,o.z).x<18.:safe=false
   var a:Vector3=o+Vector3(2.,.9,0.)
   var b:Vector3=o+Vector3(-2.,.9,0.)
   var rq:=PhysicsRayQueryParameters3D.create(a,b,7)
   var hit:Dictionary=r.get_world_3d().direct_space_state.intersect_ray(rq)
   if not hit.is_empty() and hit.collider==collider:hit_count+=1
   count+=1
 check(count>4 and batches>0,"bounded irregular copses replace empty moor silhouette")
 check(consistent,"near/far same authored horizontal roots, yaw and scale")
 check(safe,"actual terrain-root alignment and solid bark clear of roads/pads")
 check(hit_count>0,"native horizontal ray strikes rendered trunk collision")
 print("MOOR57_RESULT ",failures," trees=",count," batches=",batches," trunk_hits=",hit_count)
 r.queue_free();await process_frame;quit(failures)
