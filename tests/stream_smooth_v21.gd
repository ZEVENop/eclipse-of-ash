extends SceneTree
class TerrainStub extends Node3D:
 var tree_templates:Array=[]
 func mesh_height(_x:float,_z:float)->float:return 3.0
class RealmStub extends Node3D:
 var terrain_fill:Node3D
 func _ready():
  terrain_fill=TerrainStub.new();add_child(terrain_fill)
var failures:=0
func _initialize():call_deferred("run")
func check(v:bool,description:String)->void:
 print(("STREAM21_PASS " if v else "STREAM21_FAIL ")+description)
 if not v:failures+=1
func run():
 var r:=RealmStub.new();root.add_child(r)
 var current:Node3D=load("res://world/expanse_stream.gd").new();root.add_child(current);current.build(r)
 var before:Node3D=null
 var old_path=OS.get_environment("V20_EXPANSE_SCRIPT")
 if not old_path.is_empty():
  before=load(old_path).new();root.add_child(before);before.build(r)
 var pos:=Vector3(-3354,22,-1321)
 for stream in [before,current]:
  if not is_instance_valid(stream):continue
  stream.ensure_at(pos)
  for i in range(9):stream.tick(pos)
  var near:Vector2i=stream._key(pos)
  var p:=pos+Vector3(150,0,0)
  # Same real neighbor transition and fully drained queue in each version.
  var times:Array[float]=[]
  for i in range(600):
   var t:=Time.get_ticks_usec()
   stream.tick(p)
   times.append((Time.get_ticks_usec()-t)/1000.)
   if stream.pending.is_empty():break
  times.sort()
  print("STREAM21_BENCH ",("BASE" if stream==before else "PACED")," ticks=",times.size()," max_ms=",times.back()," p95_ms=",times[mini(times.size()-1,int(times.size()*.95))]," completed_tiles=",stream.tiles.size()," pending=",stream.pending.size()," physical=",stream.stats().physical)
  check(stream.pending.is_empty() and stream.tiles.has(stream._key(p)) and bool(stream.tiles[stream._key(p)].near),"Fully streamed real physical terrain all tiles complete")
  if stream==current:
   check(stream.stream_job.is_empty(),"Incremental work queue completely drained")
 var key:Vector2i=current._key(pos)
 var job:Dictionary=current._new_mesh_job(key+Vector2i(3,0),true)
 for i in range(100):
  current._sample_mesh_rows(job,3,1400)
  if job.row>=job.count:break
 var paced:ArrayMesh=current._finish_mesh_job(job)
 var exact:ArrayMesh=current._tile_mesh(key+Vector2i(3,0),true)
 var arr:Array=paced.surface_get_arrays(0);var other:Array=exact.surface_get_arrays(0)
 check(arr[Mesh.ARRAY_VERTEX]==other[Mesh.ARRAY_VERTEX] and arr[Mesh.ARRAY_INDEX]==other[Mesh.ARRAY_INDEX] and arr[Mesh.ARRAY_NORMAL]==other[Mesh.ARRAY_NORMAL],"Incremental mesh exactly equals synchronous vertices, triangles and normals")
 print("STREAM21_RESULT ",failures)
 quit(failures)
