extends SceneTree
const Traversal=preload("res://world/traversal_surfaces_v19.gd")
class TerrainStub extends Node3D:
 var tree_templates:Array=[]
 func mesh_height(_x:float,_z:float)->float:return 3.0
class RealmStub extends Node3D:
 var terrain_fill:Node3D
 var player_body:CharacterBody3D
 func _ready():terrain_fill=TerrainStub.new();add_child(terrain_fill)
var failures:=0
func _initialize():call_deferred("run")
func check(v:bool,msg:String)->void:
 print("BOULDER61_","PASS" if v else "FAIL"," ",msg)
 if not v:failures+=1
func run()->void:
 var r:=RealmStub.new();root.add_child(r)
 r.player_body=CharacterBody3D.new();r.add_child(r.player_body);r.player_body.collision_layer=0;r.player_body.collision_mask=1
 var stream:Node3D=load("res://world/expanse_stream.gd").new();r.add_child(stream);stream.build(r)
 var m:Mesh=stream.rock_mesh;var mat:StandardMaterial3D=stream.rock
 var tris:int=m.get_faces().size()/3
 check(tris==320 and m.get_surface_count()==1,"actual 320-triangle photogrammetric mobile mesh replaces sphere")
 check(mat!=null and mat.albedo_texture!=null and mat.normal_enabled and mat.normal_texture!=null and mat.roughness_texture!=null,"native imported scan color normal and roughness maps")
 var bounds:AABB=m.get_aabb();check(absf(bounds.size.x-2.)<.005 and absf(bounds.size.y-1.49)<.005 and absf(bounds.size.z-2.)<.005,"legacy rock footprint preserved")
 var q:=Vector3(-3354.,stream.height_at(-3354.,-1321.),-1321.);stream.ensure_at(q);await physics_frame;await physics_frame
 var hits:=0;var tested:=0
 for entry in stream.tiles.values():
  if not entry.near:continue
  var tile:Node3D=entry.node;var batch:=tile.get_node_or_null("WeatheredOutcropBatches") as MultiMeshInstance3D;var solid:=tile.get_node_or_null("WildernessOutcropSolids") as StaticBody3D
  if batch==null or solid==null:continue
  check(batch.multimesh.mesh==m and batch.material_override==mat,"shared imported rock mesh material bound to actual native batch")
  var origins:PackedVector3Array=batch.get_meta("source_instance_origins",PackedVector3Array())
  for o in origins:
   var p:Vector3=tile.to_global(o);tested+=1
   var result:=Traversal.floor_near(r,p+Vector3.UP*5.,.5,6.)
   if not result.is_empty() and result.collider==solid and result.position.y>p.y+.12:hits+=1
 check(tested>0 and hits>=int(tested*.75),"majority of rocks have precise elevated native collider at anchor")
 print("BOULDER61_RESULT ",failures," tris=",tris," hits=",hits," tested=",tested," size=",bounds.size)
 r.queue_free();await process_frame;quit(failures)
