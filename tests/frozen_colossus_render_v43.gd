extends SceneTree
var errors:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("FROZEN_PASS " if ok else "FROZEN_FAIL ")+label)
 if not ok:errors+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame;g.start_game(false,false);g.set_physics_process(false)
 var cc:Node3D=g.cursed_colossi
 for i in cc.colossi.size():
  var c:Dictionary=cc.colossi[i]
  var cache:Dictionary=c.frozen_render;var n:MeshInstance3D=cache.node
  check(n.visible and n.mesh.get_surface_count()==1 and cache.original_surfaces>45,"One actual frozen statue surface replaces "+str(cache.original_surfaces)+" original submissions")
  var sources_hidden:=true
  for m:MeshInstance3D in cache.sources:sources_hidden=sources_hidden and not m.visible
  check(sources_hidden,"Live skin render sources hidden only during frozen state")
  var normals:PackedVector3Array=n.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
  var other:=0
  for norm in normals:
   if norm.dot(Vector3.UP)<.95:other+=1
  check(float(other)/normals.size()>.65,"Frozen imported giant normal directions actually preserved, not fallback up")
  var collider:StaticBody3D=cc.frozen_colliders[i];var collision:ConcavePolygonShape3D=collider.get_child(0).shape
  var source:=collision.get_faces();var baked:=n.mesh.get_faces()
  check(baked.size()==source.size(),"Frozen visual uses same exact triangle count as physical collision")
  var discrepancy:=0.
  var tr:=collider.global_transform.affine_inverse()*n.global_transform
  for k in mini(source.size(),baked.size()):discrepancy=maxf(discrepancy,(tr*baked[k]).distance_to(source[k]))
  print("FROZEN_METRIC ",i," source_surfaces=",cache.original_surfaces," triangles=",baked.size()/3," max_position_delta=",discrepancy)
  check(discrepancy<.002,"Actual frozen render and collision coincide within 2mm on 60m statue")
 cc.force_event()
 for c in cc.colossi:
  check(not c.frozen_render.node.visible and c.actor.has_skeleton(),"Live original skeletal duel immediately restored")
  var shown:=true
  for m:MeshInstance3D in c.frozen_render.sources:shown=shown and m.visible
  check(shown,"Every original visible live mesh restored")
 for i in cc.colossi.size():cc._set_stone(i,true)
 for c in cc.colossi:check(c.frozen_render.node.visible and c.frozen_render.node.mesh.get_surface_count()==1,"Re-freeze returns single real stone render")
 print("FROZEN_RESULT ",errors);quit(errors)
