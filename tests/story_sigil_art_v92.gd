extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("SIGIL92_PASS " if ok else "SIGIL92_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(4)
 var marker:Vector3=g.sigil_marker.position
 check(is_instance_valid(g.guided_sigil_visual) and not g.sigil_marker.visible,"Modeled seal hidden before Watcher defeat")
 g.campaign.fiend=true;await frames(3)
 check(g.sigil_marker.visible and g.guided_sigil_visual.visible and g.sigil_marker.mesh==null,"Actual guided quest displays authored model instead of box")
 var surfaces:=0;var tris:=0
 for n in g.guided_sigil_visual.find_children("*","MeshInstance3D",true,false):
  if n.mesh:
   surfaces+=n.mesh.get_surface_count()
   for i in range(n.mesh.get_surface_count()):
    var arr:Array=n.mesh.surface_get_arrays(i)
    if arr[Mesh.ARRAY_INDEX]!=null:tris+=arr[Mesh.ARRAY_INDEX].size()/3
    else:tris+=arr[Mesh.ARRAY_VERTEX].size()/3
 check(surfaces==3 and tris>500 and tris<6500,"Bounded actual iron, brass and enamel surfaces; triangles "+str(tris))
 check(g.sigil_marker.position==marker and absf(marker.z+101.)<.01,"Original exact quest pickup position unchanged")
 g.campaign.story.guided_start=false;await frames(3)
 check(g.sigil_marker.visible and not g.guided_sigil_visual.visible and g.sigil_marker.mesh==g.legacy_sigil_mesh,"Legacy marker model unchanged")
 g.campaign.chill=true;await frames(3)
 check(not g.sigil_marker.visible,"Chill still hides mission object")
 print("SIGIL92_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
