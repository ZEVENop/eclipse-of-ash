extends SceneTree
var bad:=0
func _initialize():call_deferred("run")
func check(ok:bool,s:String):
 print("CITADEL52_"+("PASS " if ok else "FAIL ")+s)
 if not ok:bad+=1
func vertex_key(p:Vector3)->String:return "%d,%d,%d"%[roundi(p.x*100000.),roundi(p.y*100000.),roundi(p.z*100000.)]
func run():
 var retro:Node3D=load("res://world/retro_world.gd").new();root.add_child(retro)
 retro.stone=retro._textured("res://assets/pbr/castle_brick_01_diff.jpg",Color.WHITE)
 retro.slate=retro._textured("res://assets/world/cathedral_BlackSlate.png",Color.WHITE)
 retro.rock_mesh=retro._rock_sculpt();retro._make_luminous_materials();retro._float_castle(Vector3(0,90,0),1.0,0.0)
 await physics_frame;await physics_frame
 var c:Node3D=retro.floaters[0].node
 var island:MeshInstance3D=c.get_node("CitadelContinuousBedrock")
 var body:StaticBody3D=c.get_node("BedrockCollision")
 var faces:=island.mesh.get_faces();var edges:Dictionary={}
 for i in range(0,faces.size(),3):
  for j in range(3):
   var a:=vertex_key(faces[i+j]);var b:=vertex_key(faces[i+(j+1)%3]);var key:=a+"|"+b if a<b else b+"|"+a
   edges[key]=int(edges.get(key,0))+1
 var open:=0
 for k in edges:
  if edges[k]!=2:open+=1
 check(open==0,"closed exact visual geometry including underside cap")
 check(faces.size()/3==864,"bounded layered geometry one draw")
 var shape:CollisionShape3D=body.get_child(0)
 check(shape.shape is ConcavePolygonShape3D and shape.shape.get_faces().size()==faces.size() and body.collision_layer==7,"identical physical bedrock mesh")
 check(c.get_node("CitadelMasonryFoundationSolid").collision_layer==7 and c.get_node("CitadelCourtyardPavingSolid").collision_layer==7,"original physical terrace remains")
 var q:=PhysicsRayQueryParameters3D.create(c.to_global(Vector3(0,-20,-.4)),c.to_global(Vector3(0,-15,-.4)),4)
 q.hit_back_faces=true
 var hit:=c.get_world_3d().direct_space_state.intersect_ray(q)
 check(not hit.is_empty() and hit.collider==body,"underside aperture physically closed")
 var cat:Node3D=c.find_child("cathedral",true,false)
 var course:MeshInstance3D=cat.get_node("WestGableMasonryCourse52")
 check(course.mesh is BoxMesh and absf(course.position.y-12.55)<.001,"original west gable gap exactly sealed")
 var ray_q:=PhysicsRayQueryParameters3D.create(cat.to_global(Vector3(1.0,12.55,7.5)),cat.to_global(Vector3(1.0,12.55,6.0)),4)
 var seam_hit:=c.get_world_3d().direct_space_state.intersect_ray(ray_q)
 check(not seam_hit.is_empty() and seam_hit.collider==c.get_node("CitadelAuthenticShell"),"visible course belongs to actual shell collision")
 var mats:int=retro.castle_fill_materials.size()
 retro.update_castle_lighting(0.)
 var day_ok:=true
 for m in retro.castle_fill_materials:day_ok=day_ok and m.emission_energy_multiplier==0.
 retro.update_castle_lighting(1.)
 var night_ok:=true
 for m in retro.castle_fill_materials:night_ok=night_ok and m.emission_energy_multiplier>0. and m.emission_energy_multiplier<=.5 and m.emission_texture==m.albedo_texture
 check(day_ok and night_ok and mats>=2,"textured baked-style night fill, day PBR unchanged")
 check(int(c.get_meta("spire_window_count39"))==120,"all existing 120 lit windows retained")
 print("CITADEL52_RESULT ",bad," triangles=",faces.size()/3," open_edges=",open," fill_materials=",mats)
 # Deterministic dummy renderer teardown, matching lunar test.
 for node in retro.find_children("*","MeshInstance3D",true,false):
  var mi:=node as MeshInstance3D
  mi.material_override=null
  if mi.mesh:
   for k in range(mi.mesh.get_surface_count()):mi.set_surface_override_material(k,null)
  mi.mesh=null
 retro.queue_free();await process_frame
 quit(bad)
