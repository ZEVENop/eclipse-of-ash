extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("WOOD65_","PASS" if ok else "FAIL"," ",msg)
 if not ok:failures+=1
func run()->void:
 var r:Node3D=load("res://world/realm.gd").new();root.add_child(r);r.build()
 var s:Node3D=r.expanse
 var p:=Vector3(800.,0.,320.);p.y=s.height_at(p.x,p.z)
 s.ensure_at(p);await physics_frame;await physics_frame
 var total:=0;var hit_count:=0;var valid:=true;var stable:=true;var bounded:=true
 var selected:=Vector3.INF
 for k:Vector2i in s.tiles.keys():
  var item:Dictionary=s.tiles[k]
  if not item.near:continue
  var sx:float=s.ORIGIN+k.x*s.TILE;var sz:float=s.ORIGIN+k.y*s.TILE
  var biome:float=.5+.5*sin(sx*.0015+sz*.0014)*cos(sz*.0021-sx*.0011)
  var n:Node3D=item.node
  var grove:Array[Transform3D]=n.get_meta("woodland_copse_roots",[])
  var far:Array[Transform3D]=s._woodland_copse(k,biome,false)
  if grove.size()!=far.size() or grove.size()>12:stable=false
  if grove.is_empty():continue
  var col:StaticBody3D=n.get_node_or_null("MoorGroveTrunkSolids")
  var wood:MultiMeshInstance3D=n.get_node_or_null("AncientWildernessTrunks")
  var canopy:MultiMeshInstance3D=n.get_node_or_null("AncientWildernessCanopy")
  if col==null or wood==null or canopy==null or col.collision_layer!=7 or wood.multimesh.instance_count!=canopy.multimesh.instance_count:valid=false;continue
  var roots:Array=n.get_meta("native_living_tree_roots",[])
  if col.get_meta("grove_count",0)!=grove.size() or roots.size()!=wood.multimesh.instance_count:bounded=false
  for i in grove.size():
   var tr:Transform3D=grove[i];var f:Transform3D=far[i];var o:Vector3=n.to_global(tr.origin)
   if not tr.basis.is_equal_approx(f.basis) or absf(tr.origin.x-f.origin.x)>.001 or absf(tr.origin.z-f.origin.z)>.001:stable=false
   if absf(o.y-s.height_at(o.x,o.z))>.001 or s._pad_mask(o.x,o.z) or s._road_info(o.x,o.z).x<42. or is_finite(r.water_surface_at(o.x,o.z)):valid=false
   for prior:Transform3D in roots:
    if prior==tr:continue
    if Vector2(tr.origin.x-prior.origin.x,tr.origin.z-prior.origin.z).length()<3.99:valid=false
   var q:=PhysicsRayQueryParameters3D.create(o+Vector3(1.8,.9,0.),o-Vector3(1.8,-.9,0.),7)
   var hit:=r.get_world_3d().direct_space_state.intersect_ray(q)
   if not hit.is_empty() and hit.collider==col:hit_count+=1
   if not selected.is_finite():selected=o
   total+=1
 check(total>=8,"actual rich-forest cells have denser sheltered copses")
 check(stable,"near/far reuse exact horizontal native roots and bases within twelve-tree budget")
 check(valid,"grounded roots separate from preexisting trees, water, pads, roads")
 check(bounded,"one native static trunk batch and original paired visible meshes")
 check(hit_count>=total/2,"native physical rays contact rendered trunks")
 if selected.is_finite():
  s._update_tree_shadows(selected)
  check(s.shadow_tree_count<=14,"existing medium local shadow budget unchanged")
  s.set_quality("low");s._update_tree_shadows(selected)
  check(s.shadow_tree_count==0,"low shadow cost unchanged")
 print("WOOD65_RESULT ",failures," trees=",total," hits=",hit_count," selected=",selected)
 r.queue_free();await process_frame;quit(failures)
