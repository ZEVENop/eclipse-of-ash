extends SceneTree
const Traversal=preload("res://world/traversal_surfaces_v19.gd")
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("DEMON33_","PASS" if ok else "FAIL"," ",msg)
 if not ok:failures+=1
func face_key(a:Vector3,b:Vector3,c:Vector3)->String:
 var keys:Array[String]=[]
 for v:Vector3 in [a,b,c]:
  keys.append("%d,%d,%d"%[roundi(v.x*1000.),roundi(v.y*1000.),roundi(v.z*1000.)])
 keys.sort()
 return ";".join(keys)
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);await physics_frame;g.set_physics_process(false)
 var surface_lights:Array=[g.realm.day_night.primary,g.realm.day_night.fill,g.realm.storm_light]
 var original:Array=[]
 for light in surface_lights:original.append(light.visible)
 g._activate_demon_realm();await physics_frame;await physics_frame
 var separated:=true
 for light in surface_lights:
  if light.visible:separated=false
 check(separated,"surface directional lights cannot flood the independent demon realm")
 var d:Node3D=g.demon_realm
 var batch:MultiMeshInstance3D=d.pocket.get_node("BatchedObsidianSpires")
 var solid:StaticBody3D=d.spire_physics
 var shape:ConcavePolygonShape3D=solid.get_child(0).shape
 var mesh_faces:PackedVector3Array=batch.multimesh.mesh.get_faces()
 check(batch.multimesh.instance_count==d.spire_transforms.size() and batch.multimesh.instance_count>95,"native batched rock count remains rich and matches physical source")
 check(solid.collision_layer==7 and solid.get_meta("traversal_surface","")=="demon_basalt_spire","native spires are solid floor, camera and capsule surfaces")
 var faces:PackedVector3Array=shape.get_faces()
 check(faces.size()==mesh_faces.size()*batch.multimesh.instance_count and faces.size()==d.spire_faces*3,"exact drawn triangles are in one real concave body")
 # Godot's concave backend sorts triangles for acceleration. Compare
 # the full unordered face multiset, independent of backend ordering.
 var expected:Dictionary={};var actual:Dictionary={}
 for i in range(batch.multimesh.instance_count):
  # Dummy headless RenderingServer does not return actual MultiMesh
  # transforms. The exact source transform written to the renderer and
  # physics is tested here; real GL readback is checked separately.
  var t:Transform3D=d.spire_transforms[i]
  for j in range(0,mesh_faces.size(),3):
   var tri:PackedVector3Array=PackedVector3Array([t*mesh_faces[j],t*mesh_faces[j+1],t*mesh_faces[j+2]])
   var key:=face_key(tri[0],tri[1],tri[2])
   if not expected.has(key):expected[key]=[]
   expected[key].append(tri)
 for j in range(0,faces.size(),3):
  var tri:=PackedVector3Array([faces[j],faces[j+1],faces[j+2]])
  var key:=face_key(tri[0],tri[1],tri[2])
  if not actual.has(key):actual[key]=[]
  actual[key].append(tri)
 # A floating-point coordinate on a quantization boundary can hash into
 # adjacent bins. Resolve those triangles by actual vertex distances.
 var left:Array[PackedVector3Array]=[];var right:Array[PackedVector3Array]=[]
 for key in expected:
  for i in range(actual.get(key,[]).size(),expected[key].size()):left.append(expected[key][i])
 for key in actual:
  for i in range(expected.get(key,[]).size(),actual[key].size()):right.append(actual[key][i])
 var missing:=0;var maxerr:=0.
 if left.size()>200 or right.size()>200:print("DEMON33_MISMATCH_QUANTIZED ",left.size(),"/",right.size())
 for a in left.slice(0,200):
  var found:=-1
  for j in range(right.size()):
   var error:=0.
   for v in a:
    var distance:=INF
    for w in right[j]:distance=minf(distance,v.distance_to(w))
    error=maxf(error,distance)
   if error<.001:found=j;maxerr=maxf(error,maxerr);break
  if found>=0:right.remove_at(found)
  else:missing+=1
 check(left.size()<=200 and missing==0 and right.is_empty(),"real unordered render/collision triangles coincide within .001 metre")
 for mat:StandardMaterial3D in [d.material_floor,d.material_spire,d.material_path]:
  check(mat.albedo_texture!=null and mat.normal_enabled and mat.normal_texture!=null and mat.roughness_texture!=null and mat.uv1_world_triplanar,"real scanned diffuse, normal and roughness on distinct basalt material")
  check(mat.albedo_texture.get_image().has_mipmaps() and mat.normal_texture.get_image().has_mipmaps(),"actual texture mipmaps prevent distant shimmer")
 var sites:Array=d.spawn_points()
 check(sites.size()==16,"all existing sixteen native patrol points preserved")
 var clear:=true
 var ray_clear:=true
 for p:Vector3 in sites:
  if not d.enemy_walkable(p):clear=false
  for off:Vector3 in [Vector3(0,0,3.5),Vector3(3.5,0,0),Vector3(0,0,-3.5),Vector3(-3.5,0,0)]:
   var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.9,p+off+Vector3.UP*.9,1)
   q.exclude=[g.player_body.get_rid()]
   var hit:=g.get_world_3d().direct_space_state.intersect_ray(q)
   if not hit.is_empty() and hit.collider==solid:ray_clear=false
 check(clear and ray_clear,"visible enemy spawning areas have real unobstructed breathing room")
 var boundary_block:=false
 var land:=Vector3.INF
 for t:Transform3D in d.spire_transforms:
  var p:Vector3=d.pocket.to_global(t.origin)
  if absf(t.origin.x)>64. or absf(t.origin.z)>64.:continue
  if not d.enemy_walkable(Vector3(p.x,140.,p.z)):boundary_block=true
  if land.is_finite():continue
  for off:Vector3 in [Vector3.ZERO,Vector3(.25,0,0),Vector3(-.25,0,0),Vector3(0,0,.25),Vector3(0,0,-.25)]:
   var probe:Vector3=p+off
   var query:=PhysicsRayQueryParameters3D.create(probe+Vector3.UP*15.,probe-Vector3.UP*15.,4)
   query.exclude=[g.player_body.get_rid()]
   var hit:=g.get_world_3d().direct_space_state.intersect_ray(query)
   if hit.is_empty() or hit.collider!=solid or hit.normal.y<.62 or hit.position.y<140.7:continue
   var candidate:=Traversal.landing_position(g,hit.position+Vector3.UP*.35,2.)
   if candidate.is_finite() and candidate.y>140.7:land=candidate;break
 check(boundary_block,"actual AI rejects rock interior instead of walking through it")
 check(land.is_finite(),"found actual capsule-clear elevated top on visible rock")
 if land.is_finite():
  g.player_body.global_position=land+Vector3.UP*1.25
  for i in range(50):
   await physics_frame;g.player_body.move_and_collide(Vector3.DOWN*.06)
  check(g.player_body.global_position.y>=land.y-.15,"normal player capsule stays on the actual rock instead of sinking")
 g._leave_demon_realm();await physics_frame
 var restored:=true
 for i in range(surface_lights.size()):
  if surface_lights[i].visible!=original[i]:restored=false
 check(restored,"normal portal return restores all original surface light visibility")
 print("DEMON33_RESULT ",failures," rocks=",batch.multimesh.instance_count," faces=",d.spire_faces," missing=",missing," residual=",right.size()," submillimetre_error=",maxerr," land=",land)
 g.queue_free();await process_frame;quit(failures)
