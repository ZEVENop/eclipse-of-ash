extends SceneTree
# Native preservation and runtime bounds: all existing named celestial actors,
# eye/mouth animation controls, three silhouettes, day/night visibility and
# finite camera-relative positions survive the quality pass.
var bad:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 print("LUNAR50_"+("PASS " if ok else "FAIL ")+label)
 if not ok:bad+=1
func run():
 var constellation:Node3D=load("res://world/moon_constellation.gd").new();root.add_child(constellation);constellation.build()
 check(constellation.moons.size()==3,"all original three unique moons")
 var c:=Vector3(22,36,-187)
 constellation.update_moons(.1,c,23.,-.8)
 var triangles:=0;var surfaces:=0
 for i in range(constellation.moons.size()):
  var m:Dictionary=constellation.moons[i];var p:Dictionary=m.pivots;var n:Node3D=m.root
  check(n.visible and p.has("EyeLeft") and p.has("EyeRight") and p.has("MouthPivot"),"existing living eye/mouth pivots "+str(i))
  check(n.position.distance_to(c)>220.0 and n.position.distance_to(c)<310.,"original distinct orbit radius "+str(i))
  var rock:=0;var body:=false;var mtris:=0;var msurfs:=0
  for child in m.model.find_children("*","MeshInstance3D",true,false):
   var mi:=child as MeshInstance3D
   if not mi.mesh or not mi.visible:continue
   if String(mi.name).contains("Thick_Crescent") or String(mi.name).contains("Anatomical_Visage"):body=true
   for k in range(mi.mesh.get_surface_count()):
    var mat:=mi.get_active_material(k)
    if mat is ShaderMaterial and mat.shader.resource_path.ends_with("celestial_fantasy_rock_v50.gdshader"):
     rock+=1;check(is_instance_valid(mat.get_shader_parameter("lunar_relief")),"real lunar relief texture "+str(i))
    if mi.mesh is ArrayMesh:
     var a:Array=mi.mesh.surface_get_arrays(k);mtris+=a[Mesh.ARRAY_INDEX].size()/3 if a[Mesh.ARRAY_INDEX] else a[Mesh.ARRAY_VERTEX].size()/3;msurfs+=1
  check(body and rock>=5,"existing crescent/full body with real shaded orbital/lid surfaces "+str(i))
  check(mtris<31000 and msurfs<=14,"night mobile geometry/material budget "+str(i))
  triangles+=mtris;surfaces+=msurfs
  print("LUNAR50_METRIC kind=",i," triangles=",mtris," surfaces=",msurfs)
 var lo:=1.0;var hi:=0.0;var min_jaw:=2.0;var max_jaw:=0.0
 for t in range(120):
  constellation.update_moons(.1,c,23.,-.8)
  var p:Dictionary=constellation.moons[2].pivots
  var eye:float=p.EyeLeft.node.scale.y/p.EyeLeft.scale.y
  var jaw:float=p.MouthPivot.node.scale.y/p.MouthPivot.scale.y
  lo=minf(lo,eye);hi=maxf(hi,eye);min_jaw=minf(min_jaw,jaw);max_jaw=maxf(max_jaw,jaw)
 check(hi-lo>.75 and max_jaw-min_jaw>.12,"live blink and restrained jaw movement")
 var prev:Vector3=constellation.moons[0].root.global_position;c+=Vector3(7,1,-4)
 constellation.update_moons(.001,c,23.,-.8)
 check((constellation.moons[0].root.global_position-prev-Vector3(7,1,-4)).length()<.05,"camera-relative orbit preserved")
 constellation.update_moons(.1,c,12.,.8)
 for m in constellation.moons:check(not m.root.visible,"daylight visibility policy preserved")
 check(triangles<78000 and surfaces<=36,"combined night sky no increased draw budget")
 print("LUNAR50_RESULT ",bad," tris=",triangles," surfaces=",surfaces," blink=",lo,"..",hi," jaw=",min_jaw,"..",max_jaw)
 # Release visual instances before their imported resources on the dummy backend.
 for node in constellation.find_children("*","MeshInstance3D",true,false):
  var mesh_node:=node as MeshInstance3D
  mesh_node.material_override=null
  if mesh_node.mesh:
   for k in range(mesh_node.mesh.get_surface_count()):mesh_node.set_surface_override_material(k,null)
  mesh_node.mesh=null
 constellation.queue_free();await process_frame
 quit(bad)
