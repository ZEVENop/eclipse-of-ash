extends SceneTree
var errors:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("GROUND41_PASS " if ok else "GROUND41_FAIL ")+label)
 if not ok:errors+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame;g.start_game(false,false);g.set_physics_process(false)
 var ground:Node3D=g.realm.terrain_fill
 var source:MeshInstance3D=ground.terrain_mesh
 var root_sectors:Node3D=ground.terrain_render_sectors
 check(root_sectors.get_child_count()==16 and not source.visible and root_sectors.visible,"Actual main terrain uses sixteen exact visual sectors")
 var a:Array=source.mesh.surface_get_arrays(0);var count:int=ground.grid_columns.size()
 var triangles:=0;var exact:=true;var uv_delta:=0.;var norm_delta:=0.;var color_delta:=0.;var vert_delta:=0.;var index_exact:=true
 for n:MeshInstance3D in root_sectors.get_children():
  var b:Array=n.mesh.surface_get_arrays(0);var r:Vector4i=n.get_meta("source_grid_rect")
  for y in r.w:
   for x in r.z:
    var k:=y*r.z+x;var i:=(r.y+y)*count+r.x+x
    vert_delta=maxf(vert_delta,a[Mesh.ARRAY_VERTEX][i].distance_to(b[Mesh.ARRAY_VERTEX][k]))
    uv_delta=maxf(uv_delta,a[Mesh.ARRAY_TEX_UV][i].distance_to(b[Mesh.ARRAY_TEX_UV][k]))
    norm_delta=maxf(norm_delta,a[Mesh.ARRAY_NORMAL][i].distance_to(b[Mesh.ARRAY_NORMAL][k]))
    var col1:Color=a[Mesh.ARRAY_COLOR][i];var col2:Color=b[Mesh.ARRAY_COLOR][k]
    color_delta=maxf(color_delta,maxf(absf(col1.r-col2.r),maxf(absf(col1.g-col2.g),maxf(absf(col1.b-col2.b),absf(col1.a-col2.a)))))
  var indices:PackedInt32Array=b[Mesh.ARRAY_INDEX]
  for y in range(r.w-1):
   for x in range(r.z-1):
    var k:=y*r.z+x;var j:=(y*(r.z-1)+x)*6
    index_exact=index_exact and indices.slice(j,j+6)==PackedInt32Array([k,k+r.z+1,k+1,k,k+r.z,k+r.z+1])
  triangles+=indices.size()/3
 print("GROUND41_METRIC vertex=",vert_delta," normal=",norm_delta," UV=",uv_delta," color=",color_delta," index_exact=",index_exact)
 exact=vert_delta==0. and uv_delta==0. and color_delta==0. and norm_delta<=.0005 and index_exact
 check(exact and triangles==a[Mesh.ARRAY_INDEX].size()/3,"Original positions, indices, UV and color exact; normals within renderer packing precision")
 check(g.realm.terrain_mesh==source and source.mesh.get_faces().size()==a[Mesh.ARRAY_INDEX].size(),"Original full terrain resource retained for actual physics")
 ground.set_terrain_partitioned(false);check(source.visible and not root_sectors.visible,"Exact original render A/B toggle")
 ground.set_terrain_partitioned(true)
 print("GROUND41_RESULT ",errors," triangles=",triangles)
 quit(errors)
