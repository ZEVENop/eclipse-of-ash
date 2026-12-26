extends SceneTree
class TerrainStub extends Node3D:
 var tree_templates:Array=[]
 func mesh_height(_x:float,_z:float)->float:return 3.0
class RealmStub extends Node3D:
 var terrain_fill:Node3D
 func _ready():
  terrain_fill=TerrainStub.new();add_child(terrain_fill)
var failures:=0
func check(v:bool,msg:String):
 print(("STREAM20_PASS " if v else "STREAM20_FAIL ")+msg)
 if not v:failures+=1
func _initialize():call_deferred("run")
func run():
 var r:=RealmStub.new();root.add_child(r)
 var stream=load("res://world/expanse_stream.gd").new();root.add_child(stream);stream.build(r)
 var rng:=RandomNumberGenerator.new();rng.seed=3020
 var max_delta:=0.0;var correct:=true;var count:=0
 for path in stream.paths:
  for j in range(0,path.size(),9):
   var a:Vector2=path[j]+Vector2(rng.randf_range(-35,35),rng.randf_range(-35,35))
   var original:Vector2=stream._road_info(a.x,a.y)
   var narrowed:Vector2=stream._surface_road_info(a.x,a.y)
   var original_height:float=stream._height_with_road_info(a.x,a.y,original)
   var narrowed_height:float=stream._height_with_road_info(a.x,a.y,narrowed)
   max_delta=maxf(max_delta,absf(original_height-narrowed_height))
   correct=correct and absf(minf(22.,original.x)-narrowed.x)<.001;count+=1
 check(correct and max_delta<.0001,"Road/carved terrain parity across %d route-near samples, max height delta %.8f"%[count,max_delta])
 var p:=Vector3(250.,15.,401.)
 stream.ensure_at(p)
 check(stream.tiles.has(stream._key(p)) and stream.tiles[stream._key(p)].near,"Explicit teleport immediately guarantees physical tile")
 await physics_frame;await physics_frame
 var key:Vector2i=stream._key(p)
 var tile:Node3D=stream.tiles[key].node
 var mesh:Mesh=tile.get_child(0).mesh
 var arrays:Array=mesh.surface_get_arrays(0)
 check(mesh.get_faces().size()==3200*3 and arrays[Mesh.ARRAY_NORMAL].size()==41*41,"Exact full physical triangle grid and smooth normals")
 for i in range(8):
  var x:float=p.x+rng.randf_range(-2,2);var z:float=p.z+rng.randf_range(-.8,.8)
  var h:float=stream.height_at(x,z)
  var hit:Dictionary=stream.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x,h+10,z),Vector3(x,h-10,z),4))
  check(not hit.is_empty() and absf(hit.position.y-h)<.025,"Real physics agrees with sampled terrain on landing")
 var near_center:=key+Vector2i(1,0)
 stream._make_tile(near_center,true)
 var first:Mesh=stream.tiles[near_center].node.get_child(0).mesh
 stream._make_tile(near_center,false)
 stream._make_tile(near_center,true)
 check(first==stream.tiles[near_center].node.get_child(0).mesh and stream.cache_hits>0,"Recently crossed terrain reuses exact geometry on backtrack")
 for i in range(26):
  stream.tick(p+Vector3(i*11,0,0))
  var tile_key:Vector2i=stream._key(p+Vector3(i*11,0,0))
  if stream._valid(tile_key):check(stream.tiles.has(tile_key) and stream.tiles[tile_key].near,"Current terrain remains physical during cross-tile movement")
  await process_frame
 check(stream.tile_geometry_cache.size()<=stream.TILE_CACHE_LIMIT and stream.tiles.size()<=49,"Geometry LRU and active scene tiles bounded")
 print("STREAM20_RESULT ",failures," ",stream.stats())
 quit(failures)
