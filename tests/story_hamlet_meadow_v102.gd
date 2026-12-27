extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("MEADOW102_PASS " if ok else "MEADOW102_FAIL ")+msg)
 if not ok:failures+=1
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 var t:Node3D=g.realm.terrain_fill
 var obstacles:int=g.realm.obstacles.size();var original_groups:int=t.groups.size()
 check(t.story_meadow_groups.is_empty(),"Legacy startup creates no added flower decoration")
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(5)
 var total:=0;var bad:=0;var maxh:=0.;var visible:=0
 for group in t.story_meadow_groups:
  var mm:MultiMesh=group.node.multimesh
  total+=mm.instance_count
  var transforms:Array=mm.get_meta("authored_transforms",[])
  if transforms.size()!=mm.instance_count:bad+=1
  for tr:Transform3D in transforms:
   var p:Vector3=tr.origin
   var edge:float=maxf(g.realm.pavement_half(p.z),g.realm.plaza_pavement_half(p.z))
   if absf(p.x-g.realm.path_x(p.z))<edge+.21 or not g.realm.legal_position(p):bad+=1
   maxh=maxf(maxh,tr.basis.y.length()*mm.mesh.get_aabb().end.y)
  if group.node.visible:visible+=1
 print("MEADOW102_METRIC ",t.story_meadow_groups.size()," clusters ",total," intrusion ",bad," max height ",maxh)
 check(t.story_meadow_groups.size()>=3 and t.story_meadow_groups.size()<=4 and total>120 and total<=700,"Three to four bounded actual village verge batches")
 check(bad==0 and maxh<.48,"Low geometry clear of roads and actual registered obstacles")
 check(g.realm.obstacles.size()==obstacles and t.groups.size()==original_groups,"No physical obstacle or existing landscape batch changes")
 var center:Vector2=t.story_meadow_groups[0].center
 var p:=Vector3(center.x,0.,center.y)
 t.set_quality("low");t._update_story_meadow(p)
 var low:int=t.story_meadow_groups[0].node.multimesh.visible_instance_count
 t.set_quality("high");t._update_story_meadow(p)
 var high:int=t.story_meadow_groups[0].node.multimesh.visible_instance_count
 check(low<high and low>0 and high==t.story_meadow_groups[0].count,"Low mobile level uses bounded subset of same real geometry")
 t._update_story_meadow(Vector3(100.,0.,100.))
 check(not t.story_meadow_groups[0].node.visible,"Distant flowers cull completely")
 t.set_story_stone_realism(false);t._update_story_meadow(p)
 var hidden:=true
 for group in t.story_meadow_groups:hidden=hidden and not group.node.visible
 check(hidden,"Legacy mode hides all guided flower addition")
 print("MEADOW102_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
