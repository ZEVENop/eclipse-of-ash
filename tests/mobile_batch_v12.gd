extends SceneTree
var errors:=0
func _initialize():call_deferred("run")
func check(ok:bool,tag:String):
 if ok:print("V12_MOBILE_PASS ",tag)
 else:errors+=1;push_error("V12_MOBILE_FAIL "+tag)
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g)
 await process_frame
 var r:Node3D=g.realm
 var stats:Dictionary=r.scenery_batch_stats
 check(int(stats.get("surface_submissions_saved",0))>100,"localized repeated surfaces batched")
 var all:int=0;var valid:=true
 for d in r.scenery_batches:
  var n:MultiMeshInstance3D=d.node
  all+=n.multimesh.instance_count
  valid=valid and n.multimesh.instance_count>=2 and n.multimesh.mesh.get_surface_count()>0
 check(valid and all==int(stats.original_mesh_instances),"all instanced geometry retained")
 var walls:=r.find_children("CameraHouseWall","StaticBody3D",true,false)
 check(walls.size()>=10,"original house collision proxies intact")
 g.start_game(false,false)
 await process_frame
 g.ui.select_quality("low")
 check(r.quality=="low","low quality settings route")
 g.ui.select_quality("high")
 check(r.quality=="high","full detail remains available")
 g.ui.select_quality("medium")
 check(r.quality=="medium","balanced quality restored")
 print("V12_MOBILE_RESULT ",errors)
 quit(errors)
