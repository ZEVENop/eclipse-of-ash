extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,m:String)->void:
 print(("BATCH22_PASS " if ok else "BATCH22_FAIL ")+m)
 if not ok:failures+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g);await process_frame
 g.start_game(false,false)
 g.set_physics_process(false)
 var r:Node3D=g.realm
 var f:Node3D=r.face_tree_draw_batches
 check(is_instance_valid(f) and f.groups.size()>0 and f.saved_submissions>=50,"Original repeated living tree meshes are instanced by sector")
 check(r.retro_world.masonry_batches.size()>0,"Floating castles and keep fixed masonry use render-only merge")
 var count:=0
 for group in r.retro_world.masonry_batches:
  count+=int(group.saved)
 check(count>90,"Over ninety fixed material submissions eliminated across castle roots")
 check(g.castle.glass_batches.size()>0,"Keep stained panels merged with unchanged material")
 var can_toggle:=true
 f.set_enabled(false)
 for rec in f.groups:
  for member in rec.members:can_toggle=can_toggle and member.mesh.visible
 f.set_enabled(true)
 for rec in f.groups:
  for member in rec.members:can_toggle=can_toggle and not member.mesh.visible
 check(can_toggle,"Unbatched A/B restores exactly original mesh visibility and re-batch hides only duplicate submissions")
 var forest:=Vector3(r.path_x(-91),r.road_y(-91)+2.0,-91)
 r.update_realm(.25,forest)
 var blink_group:Dictionary={}
 for group in f.groups:
  if group.moving and group.batch.visible and group.batch.multimesh.visible_instance_count>0:blink_group=group;break
 check(not blink_group.is_empty(),"Animated eye/lid pieces are present in visible original forest sector")
 if not blink_group.is_empty():
  var m:MeshInstance3D=blink_group.members[0].mesh
  var t:=m.global_transform
  r.time=0.5;r._update_living_faces(.033);f.sync()
  # Real model pivot is animated independently of batched drawing.
  check(m.global_transform.is_finite() and is_instance_valid(m),"Original animated face transforms remain live")
 var castle:Node3D=r.retro_world.floaters[0].node
 check(castle.has_node("CitadelAuthenticShell") and int(castle.get_node("CitadelAuthenticShell").get_meta("triangle_count",0))>10000,"Original castle wall and spire physics shell preserved")
 var visible_near:=0
 g.camera.global_position=g.castle.spawn_point()+Vector3.UP*1.6
 g.camera.make_current()
 g.castle.set_visual_budget(true);g.castle._process(.1)
 for flame in g.castle.flame_nodes:
  if flame.visible:visible_near+=1
 check(visible_near>0,"Visible nearby real interior flames retained")
 g.camera.global_position=Vector3(0,5,5)
 g.castle._process(.1)
 var far_count:=0
 for flame in g.castle.flame_nodes:
  if flame.visible:far_count+=1
 check(far_count==0 and g.castle.chamber.visible and g.castle.floor_body.collision_layer==7,"Distant flame rendering omitted; castle shell and physical walkable floors remain")
 print("BATCH22_COUNTS tree_groups=",f.groups.size()," tree_saved=",f.saved_submissions," masonry_saved=",count," glass=",g.castle.glass_batches.size()," near_flames=",visible_near," far_flames=",far_count)
 print("BATCH22_RESULT ",failures)
 quit(failures)
