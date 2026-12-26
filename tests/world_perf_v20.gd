extends SceneTree
## Deterministic CPU/physics profile, no GPU or Android FPS claims.
class TerrainStub extends Node3D:
 var tree_templates:Array=[]
 func mesh_height(_x:float,_z:float)->float:return 3.0
class RealmStub extends Node3D:
 var terrain_fill:Node3D
 func _ready():
  terrain_fill=TerrainStub.new();add_child(terrain_fill)
func _initialize():call_deferred("run")
func sample(values:Array[float])->Array:
 values.sort();return [values[values.size()/2],values[mini(values.size()-1,ceili(values.size()*.95)-1)],values[-1]]
func run():
 var realm:=RealmStub.new();root.add_child(realm)
 var stream=load("res://world/expanse_stream.gd").new();root.add_child(stream);stream.build(realm)
 var mesh_times:Array[float]=[];var deco_times:Array[float]=[];var tile_times:Array[float]=[]
 var height_check:float=0.0
 var tris:=0
 for j in range(14):
  var key:=Vector2i(12+j%4,8+j/4)
  var start:=Time.get_ticks_usec()
  var mesh:Mesh=stream._tile_mesh(key,true)
  mesh_times.append(float(Time.get_ticks_usec()-start)/1000.)
  tris+=mesh.get_faces().size()/3
  var chunk:=Node3D.new();root.add_child(chunk)
  start=Time.get_ticks_usec();stream._decorate(chunk,key,true);deco_times.append(float(Time.get_ticks_usec()-start)/1000.);chunk.queue_free()
  start=Time.get_ticks_usec();stream._make_tile(key,true);tile_times.append(float(Time.get_ticks_usec()-start)/1000.)
  height_check+=stream.height_at(160*key.x-390.,160*key.y-380.)
 var tick_times:Array[float]=[]
 var p:=Vector3(251.,15.,401.)
 stream.ensure_at(p)
 for i in range(90):
  var start:=Time.get_ticks_usec();stream.tick(p+Vector3(float(i)*3.,0.,0.));tick_times.append(float(Time.get_ticks_usec()-start)/1000.)
  await process_frame
 print("WORLD_CPU mesh p50/p95/max=",sample(mesh_times)," deco=",sample(deco_times)," tile=",sample(tile_times)," tick=",sample(tick_times)," tris=",tris," height_checksum=",height_check," stats=",stream.stats())
 quit()
