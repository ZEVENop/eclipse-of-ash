extends SceneTree
var fails:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("RELIEF49_PASS " if ok else "RELIEF49_FAIL ")+label)
 if not ok:fails+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);await physics_frame;g.set_physics_process(false);g._select_class("swordsman");await process_frame
 var h:Node3D=g.hero;var body:MeshInstance3D=h.visual.find_child("ForgedHeroBody",true,false)
 check(body!=null and body.mesh.get_surface_count()==7,"Actual existing 7 body surfaces retained (no extra draw)")
 var found:=false
 if body!=null:
  for s in body.mesh.get_surface_count():
   var mat:Material=body.get_active_material(s)
   if not mat.resource_name.contains("Knight trim"):continue
   found=true
   var a:Array=body.mesh.surface_get_arrays(s)
   var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ii:PackedInt32Array=a[Mesh.ARRAY_INDEX]
   var bones:PackedInt32Array=a[Mesh.ARRAY_BONES];var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
   check(verts.size()>=1400 and ii.size()>1260,"Actual imported 420 extra relief triangles in Knight gold surface")
   check(bones.size()==verts.size()*4 and weights.size()==bones.size(),"Actual relief remains skinned to adult rig")
   var count:=0
   for k in range(verts.size()):
    var sum:float=weights[k*4]+weights[k*4+1]+weights[k*4+2]+weights[k*4+3]
    if absf(sum-1.)<.01:count+=1
   check(count==verts.size(),"All imported gold surface weights normalized")
 check(found,"Original Knight trim material reused")
 check(h.rig.skeleton.get_bone_count()==79 and h.rig.available.size()>=26,"Original full native skeleton and actions retained")
 h.rig.play_state("walk",1.,0.,true);h.rig.player.advance(.30);await process_frame
 check(h.rig.player.current_animation!="","Actual native pose can advance with the new skinned relief")
 print("RELIEF49_RESULT ",fails)
 g.queue_free();await process_frame;quit(fails)
