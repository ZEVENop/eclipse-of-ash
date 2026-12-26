extends SceneTree
const Traversal=preload("res://world/traversal_surfaces_v19.gd")
class TerrainStub extends Node3D:
 var tree_templates:Array=[]
 func mesh_height(_x:float,_z:float)->float:return 3.0
class RealmStub extends Node3D:
 var terrain_fill:Node3D
 var player_body:CharacterBody3D
 func _ready():
  terrain_fill=TerrainStub.new();add_child(terrain_fill)
var failures:=0
func _initialize():call_deferred("run")
func check(v:bool,msg:String)->void:
 print("GROUND24_","PASS" if v else "FAIL"," ",msg)
 if not v:failures+=1
func run()->void:
 var r:=RealmStub.new();root.add_child(r)
 r.player_body=CharacterBody3D.new();r.add_child(r.player_body);r.player_body.collision_layer=0;r.player_body.collision_mask=1
 var capsule:=CapsuleShape3D.new();capsule.height=1.65;capsule.radius=.32
 var cs:=CollisionShape3D.new();cs.shape=capsule;cs.position.y=.825;r.player_body.add_child(cs)
 var stream:Node3D=load("res://world/expanse_stream.gd").new();r.add_child(stream);stream.build(r)
 var p:=Vector3(-3354,22,-1321)
 stream.ensure_at(p);await physics_frame;await physics_frame
 var rocks:=0;var foliage:=0;var near_tiles:=0;var found:Vector3=Vector3.INF
 for item in stream.tiles.values():
  if not item.near:continue
  var tile:Node3D=item.node;near_tiles+=1
  var batch:=tile.get_node_or_null("WeatheredOutcropBatches") as MultiMeshInstance3D
  var solid:=tile.get_node_or_null("WildernessOutcropSolids") as StaticBody3D
  if batch:
   rocks+=batch.multimesh.instance_count
   check(solid!=null and solid.collision_layer==7,"Real visual outcrop batch has one structural collider")
   if solid!=null and not found.is_finite():
    for i in range(batch.multimesh.instance_count):
     var origins:PackedVector3Array=batch.get_meta("source_instance_origins",PackedVector3Array())
     if origins.size()!=batch.multimesh.instance_count:break
     var origin:Vector3=tile.to_global(origins[i])
     for offset:Vector3 in [Vector3.ZERO,Vector3(.25,0,0),Vector3(-.25,0,0),Vector3(0,0,.25),Vector3(0,0,-.25)]:
      var q:Vector3=origin+offset
      var hit:=Traversal.floor_near(r,q+Vector3.UP*4,1.,5.)
      if not hit.is_empty() and hit.collider==solid and hit.position.y>origin.y+.35:
       var land:=Traversal.landing_position(r,hit.position+Vector3.UP*.6,2.)
       if land.is_finite() and land.y>origin.y+.25:found=land;break
     if found.is_finite():break
  for name in ["WildernessGroundGrass","WildernessGroundFerns"]:
   var mm:=tile.get_node_or_null(name) as MultiMeshInstance3D
   if not mm:continue
   foliage+=mm.multimesh.instance_count
   check(mm.multimesh.instance_count<=168,"Bounded actual per-tile foliage batch")
   var okay:=true
   for i in range(mm.multimesh.instance_count):
    var origins:PackedVector3Array=mm.get_meta("source_instance_origins",PackedVector3Array())
    if origins.size()!=mm.multimesh.instance_count:okay=false;break
    var loc:Vector3=tile.to_global(origins[i])
    if stream._surface_road_info(loc.x,loc.z).x<10.19 or stream._pad_mask(loc.x,loc.z) or absf(loc.y-stream.height_at(loc.x,loc.z))>.022:okay=false;break
   check(okay,"Ground-contact foliage clear of physical roads and settlements")
 check(near_tiles==9 and rocks>0 and foliage>0,"Real 9 near tiles with rocks and foliage")
 check(found.is_finite(),"Capsule-clear elevated surface found on actual streamed rock")
 if found.is_finite():
  r.player_body.global_position=found+Vector3.UP*1.4
  for i in range(65):
   await physics_frame
   r.player_body.move_and_collide(Vector3.DOWN*.06)
  check(r.player_body.global_position.y>=found.y-.14,"Player capsule stays on physical rock instead of falling through")
 print("GROUND24_RESULT ",failures," rocks=",rocks," foliage=",foliage," land=",found)
 r.queue_free();await process_frame;quit(failures)
