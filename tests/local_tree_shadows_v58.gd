extends SceneTree
var failures:=0
class TerrainStub extends Node3D:
 var tree_templates:Array=[]
 func mesh_height(_x:float,_z:float)->float:return 3.
class RealmStub extends Node3D:
 var terrain_fill:Node3D
 var mobile_scene:bool=true
 var perf_tier:int=0
 func _ready():terrain_fill=TerrainStub.new();add_child(terrain_fill)
 func water_surface_at(_x:float,_z:float)->float:return INF
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("TREE58_","PASS" if ok else "FAIL"," ",msg)
 if not ok:failures+=1
func run()->void:
 var r:=RealmStub.new();root.add_child(r)
 var s:Node3D=load("res://world/expanse_stream.gd").new();r.add_child(s);s.build(r)
 var p:=Vector3(-3354.,0.,-1321.);p.y=s.height_at(p.x,p.z);s.ensure_at(p);await physics_frame
 var chosen:=Vector3.INF
 for item in s.tiles.values():
  if not bool(item.near):continue
  var n:Node3D=item.node
  for t:Transform3D in n.get_meta("native_living_tree_roots",[]):
   chosen=n.position+t.origin
   break
  if chosen.is_finite():break
 check(chosen.is_finite(),"real tree from deterministic native terrain")
 if chosen.is_finite():
  s._update_tree_shadows(chosen)
  var c:int=s.shadow_tree_count
  var wood:MultiMeshInstance3D=s.tree_shadow_wood
  var leaf:MultiMeshInstance3D=s.tree_shadow_leaf
  check(c>0 and c<=14 and wood.multimesh.instance_count==c and leaf.multimesh.instance_count==c,"mobile medium bounded two shared native shadow batches")
  check(wood.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and leaf.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,"actual directional shadow-only geometry no duplicate scene visibility")
  check(wood.multimesh.mesh==s.trunk_far and leaf.multimesh.mesh==s.leaf_far,"original real bark and leaf mesh silhouettes")
  var roots:PackedVector3Array=wood.get_meta("native_shadow_roots",PackedVector3Array())
  var valid:=roots.size()==c
  for a in roots:
   if Vector2(a.x-chosen.x,a.z-chosen.z).length()>26.01 or absf(a.y-s.height_at(a.x,a.z))>.02:valid=false
  check(valid,"all selected roots within mobile shadow radius and exact terrain floor")
  r.perf_tier=2;s._update_tree_shadows(chosen)
  check(s.shadow_tree_count==0 and not wood.visible and not leaf.visible,"adaptive mobile pressure clears actual extra shadows")
  r.perf_tier=0;s._update_tree_shadows(chosen)
  s.set_quality("low")
  check(s.shadow_tree_count==0 and not wood.visible and not leaf.visible,"low quality no new shadow batches visible")
 print("TREE58_RESULT ",failures)
 r.queue_free();await process_frame;quit(failures)
