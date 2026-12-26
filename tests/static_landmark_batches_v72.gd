extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 print(("LANDMARK72_PASS " if ok else "LANDMARK72_FAIL ")+label)
 if not ok:failures+=1
func exact(records:Array)->Dictionary:
 var valid:=true
 var saved:=0
 var triangles:=0
 var vertices:=0
 for rec in records:
  var n:MeshInstance3D=rec.node
  var a:Array=n.mesh.surface_get_arrays(0)
  var cursor:=0
  var ix:=0
  for m:MeshInstance3D in rec.originals:
   var src:Array=m.mesh.surface_get_arrays(0)
   var ct:int=src[Mesh.ARRAY_VERTEX].size()
   var nt:=m.transform.basis.inverse().transposed()
   valid=valid and not m.visible and n.visible and n.mesh.surface_get_material(0)==m.get_active_material(0) and n.cast_shadow==m.cast_shadow and n.layers==m.layers and n.gi_mode==m.gi_mode
   for j in range(ct):
    valid=valid and a[Mesh.ARRAY_VERTEX][cursor+j].distance_to(m.transform*src[Mesh.ARRAY_VERTEX][j])<.00003 and a[Mesh.ARRAY_NORMAL][cursor+j].dot((nt*src[Mesh.ARRAY_NORMAL][j]).normalized())>.9999
    if src[Mesh.ARRAY_TEX_UV]!=null:valid=valid and a[Mesh.ARRAY_TEX_UV][cursor+j].distance_to(src[Mesh.ARRAY_TEX_UV][j])<.00001
   var indices:PackedInt32Array=src[Mesh.ARRAY_INDEX]
   for j in indices.size():
    valid=valid and a[Mesh.ARRAY_INDEX][ix+j]==cursor+indices[j]
   triangles+=indices.size()/3
   cursor+=ct;ix+=indices.size()
  valid=valid and cursor==a[Mesh.ARRAY_VERTEX].size() and ix==a[Mesh.ARRAY_INDEX].size()
  vertices+=cursor;saved+=int(rec.saved)
 return {"valid":valid,"saved":saved,"triangles":triangles,"vertices":vertices}
func run():
 var beacon:=preload("res://world/eclipse_beacon.gd").new()
 root.add_child(beacon);beacon.build(Vector3(10,4,-30))
 var fire:=preload("res://world/bonfire.gd").new()
 root.add_child(fire);fire.build(Vector3(-20,2,50),"ACTUAL CAMPFIRE")
 var b:=exact(beacon.static_batches)
 var f:=exact(fire.static_batches)
 check(b.valid and b.saved>=35 and b.triangles>0,"Carved beacon keeps exact positions/normals/UVs, indices, materials and render flags; 35+ saved surfaces")
 check(f.valid and f.saved>=22 and f.triangles>0,"Bonfire rocks, logs, iron, seat ends retain exact transforms and surfaces; 22+ saved submissions")
 check(beacon.get_node("SolidCarvedBeacon").get_child(0).shape is CylinderShape3D and beacon.flame_nodes.size()==5 and beacon.lamp.omni_range==5.0,"Beacon collision, five animated flame nodes and original lamp unchanged")
 check(fire.seats.size()==8 and fire.flame_nodes.size()==7 and fire.sparks.amount==32 and fire.firelight.omni_range==7.5,"Bonfire eight seats, seven flames, sparks and lighting retained")
 var a:Vector3=fire.claim_hero_seat(fire.position+Vector3.RIGHT*2)
 var c:Vector3=fire.claim_seat("companion",a)
 check(a!=c and fire.seats.has(a) and fire.seats.has(c),"Independent companion seat remains available")
 var all_static:Array=[]
 for rec in beacon.static_batches+fire.static_batches:all_static.append_array(rec.originals)
 var flames_ok:=true
 for m in beacon.flame_nodes+fire.flame_nodes:flames_ok=flames_ok and m.visible and not all_static.has(m)
 check(flames_ok,"All twelve transparent flames are still individual visible nodes")
 var initial:float=beacon.flame_nodes[0].scale.y
 beacon._process(.13)
 check(not is_equal_approx(initial,beacon.flame_nodes[0].scale.y),"Native beacon flame still updates")
 print("LANDMARK72_METRIC beacon=",b," bonfire=",f)
 print("LANDMARK72_RESULT ",failures)
 quit(failures)
