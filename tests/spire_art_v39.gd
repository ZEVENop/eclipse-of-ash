extends SceneTree
const Art:=preload("res://world/spire_art_v39.gd")
var errors:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("SPIRE_PASS " if ok else "SPIRE_FAIL ")+label)
 if not ok:errors+=1
func run()->void:
 var mesh:=Art.roof(2.,12.)
 check(mesh.get_surface_count()==1 and mesh.get_aabb().size.y>7.43 and mesh.get_aabb().size.y<7.45,"Curved original slate roof has exact old height")
 var tri:=mesh.get_faces()
 check(tri.size()/3>=300 and tri.size()/3<400,"Smooth 20-sided roof geometry bounded")
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame;g.start_game(false,false);g.set_physics_process(false)
 var retro:Node3D=g.realm.retro_world
 var castles:Array=[]
 for f in retro.floaters:castles.append(f.node)
 castles.append(retro.get_node("ObsidianGothicCrown"))
 for castle:Node3D in castles:
  var windows:MultiMeshInstance3D=castle.get_node("SpireIlluminatedLancets")
  var borders:MultiMeshInstance3D=castle.get_node("GildedLancetBorder")
  check(windows.multimesh.instance_count==120 and borders.multimesh.instance_count==120 and castle.get_meta("spire_window_count39")==120,"All 120 illuminated windows share two actual draws in "+str(castle.name))
  var roofs:=castle.find_children("RibbedSlateSpire39*","MeshInstance3D",true,false)
  check(roofs.size()==5,"Five sculpted slate spires "+str(castle.name))
  var bands:=castle.find_children("BurnishedSpireBands39*","MeshInstance3D",true,false)
  check(bands.size()==5 and not bands[0].visible,"Gilded cornices merged into castle visual batches")
  if castle.has_node("CitadelAuthenticShell"):
   var shell:=castle.get_node("CitadelAuthenticShell")
   check(shell.collision_layer!=0 and int(shell.get_meta("triangle_count"))>10000,"Existing authentic collision shell stays present")
 print("SPIRE_RESULT ",errors);quit(errors)
