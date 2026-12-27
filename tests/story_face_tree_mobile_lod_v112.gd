extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("FACE112_PASS " if ok else "FACE112_FAIL ")+msg)
 if not ok:failures+=1
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 var r:Node3D=g.realm;var tree_batches:Node3D=r.face_tree_draw_batches
 var groups:Array=tree_batches.groups;var snapshots:Array=[]
 for q in groups:snapshots.append({"node":q.batch,"mesh":q.batch.multimesh.mesh,"count":q.batch.multimesh.instance_count,"origin":q.batch.position,"bounds":q.batch.custom_aabb})
 var choice:Dictionary=groups[0];var viewer:Vector3=choice.members[0].tree.global_position+Vector3.UP*1.4
 # Explicit mobile render profile on actual existing original trees.
 for q in groups:
  for rec in q.members:rec.tree.show()
 tree_batches.sync(true)
 tree_batches.update_mobile_lod(viewer,"medium",true,1)
 var far:=0;var near:=0;var correct:=true
 for q in groups:
  var closest:=INF
  for rec in q.members:
   var d:Vector3=rec.tree.global_position-viewer;closest=minf(closest,Vector2(d.x,d.z).length())
  if closest<20.:
   near+=1;correct=correct and is_equal_approx(q.batch.lod_bias,1.)
  elif closest>24.:
   far+=1;correct=correct and is_equal_approx(q.batch.lod_bias,.42)
 check(groups.size()>=20 and near>0 and far>0 and correct,"Actual close living trees full detail, only distant batches use imported medium mobile LOD")
 tree_batches.update_mobile_lod(viewer,"low",true,1)
 var low:=0
 for q in groups:
  if is_equal_approx(q.batch.lod_bias,.15):low+=1
 check(low>=far and is_equal_approx(choice.batch.lod_bias,1.),"Low-end mobile uses stronger distant native LOD, nearest full")
 tree_batches.update_mobile_lod(viewer,"high",true,0)
 check(groups.all(func(q):return is_equal_approx(q.batch.lod_bias,1.)),"High quality fully restores original native LOD bias")
 tree_batches.update_mobile_lod(viewer,"medium",true,1)
 tree_batches.update_mobile_lod(viewer,"medium",false,1)
 check(groups.all(func(q):return is_equal_approx(q.batch.lod_bias,1.)),"Desktop original render settings exact")
 var valid:=true
 for q in snapshots:
  valid=valid and q.node.multimesh.mesh==q.mesh and q.node.multimesh.instance_count==q.count and q.node.position==q.origin and q.node.custom_aabb==q.bounds
 check(valid,"Actual original tree mesh resources, instance counts and bounds unchanged")
 print("FACE112_METRIC groups ",groups.size()," near ",near," far ",far," low ",low)
 print("FACE112_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
