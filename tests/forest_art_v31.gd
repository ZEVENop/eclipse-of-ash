extends SceneTree
var fails:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("FOREST31_","PASS" if ok else "FAIL"," ",msg)
 if not ok:fails+=1
func run()->void:
 var r:Node3D=load("res://world/realm.gd").new();root.add_child(r);r.build()
 var t:Node3D=r.terrain_fill
 check(t.tree_templates.size()==3,"Three authored procedural local tree species variants")
 for i in range(t.tree_templates.size()):
  var pair:Array=t.tree_templates[i]
  check(pair.size()==4,"Near/far pair "+str(i))
  var counts:Array[int]=[]
  for mesh:Mesh in pair:
   var f:=mesh.get_faces();counts.append(f.size()/3)
   var good:bool=true
   for p in f:good=good and p.is_finite()
   check(good and f.size()>0 and mesh.get_surface_count()==1,"Finite single-surface instanced tree mesh "+str(i))
  check(counts[2]+counts[3]<.70*float(counts[0]+counts[1]) and counts[0]+counts[1]<1500,"LOD triangle budgets "+str(counts))
  var near:AABB=pair[0].get_aabb().merge(pair[1].get_aabb())
  var far:AABB=pair[2].get_aabb().merge(pair[3].get_aabb())
  check(absf(near.end.y-far.end.y)<1.8 and near.position.y<0. and far.position.y<0.,"Root ground anchor and consistent crown height "+str(i))
 check(t.tree_leaf_material.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and t.tree_leaf_material.albedo_texture.get_width()==512 and t.tree_leaf_material.albedo_texture.get_height()==512,"Real alpha-scissor atlas at bounded 512px")
 check(t.tree_leaf_material.distance_fade_mode==BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER and is_equal_approx(t.tree_leaf_material.distance_fade_min_distance,1.20) and is_equal_approx(t.tree_leaf_material.distance_fade_max_distance,3.0),"Near-camera leaf pixels fade only within 3m, without alpha-blend draw passes")
 check(t.leaf_material.distance_fade_mode==BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER and t.bark_material.distance_fade_mode==BaseMaterial3D.DISTANCE_FADE_DISABLED,"Soft ground fern fades, actual bark and solid trunk do not")
 check(t.bark_material.normal_texture!=null and t.bark_material.albedo_texture.resource_path.ends_with("forest_bark_v31.jpg"),"Genuine bark diffuse and normal bound")
 var group:Dictionary={}
 for g in t.groups:
  if g.get("tree_far")!=null:group=g;break
 check(not group.is_empty(),"Actual central forest group references shared near/far mesh")
 if not group.is_empty():
  var n:MultiMeshInstance3D=group.node
  var count:int=n.multimesh.instance_count
  r.set_quality("high");t.update_visibility(group.center)
  check(n.multimesh.mesh==group.tree_near,"Central close high LOD")
  r.set_quality("low");t.update_visibility(group.center)
  check(n.multimesh.mesh==group.tree_far and n.multimesh.instance_count==count,"Low LOD without moving or deleting roots")
  r.set_quality("medium");r.mobile_scene=true;r.perf_tier=3;t.update_visibility(group.center)
  check(n.multimesh.mesh==group.tree_far,"Pressure uses lower tree geometry")
  r.mobile_scene=false;r.perf_tier=0;t.update_visibility(group.center)
  check(n.multimesh.mesh==group.tree_near,"Recovery restores detailed crown")
  t.update_visibility(group.center+Vector3(53,0,0))
  check(n.multimesh.mesh==group.tree_far,"Distance swaps to far at bounded threshold")
 var p:=Vector3(-3354,0,-1321);p.y=r.height_at(p.x,p.z)
 r.expanse.ensure_at(p)
 var tile:Dictionary=r.expanse.tiles[r.expanse._key(p)]
 var tr:MultiMeshInstance3D=tile.node.get_node_or_null("AncientWildernessTrunks")
 var crown:MultiMeshInstance3D=tile.node.get_node_or_null("AncientWildernessCanopy")
 check(tr!=null and crown!=null,"Actual wilderness contains two shared canopy/trunk batches")
 if tr!=null and crown!=null:
  var count:int=tr.multimesh.instance_count
  check(tr.multimesh.mesh==r.expanse.trunk_mesh and crown.multimesh.mesh==r.expanse.leaf_mesh,"Current physical tile uses detailed trees")
  var leaf:=crown.material_override as StandardMaterial3D
  check(leaf!=null and leaf.distance_fade_mode==BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER and leaf.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,"Real wilderness foliage batch uses pixel fade and alpha scissor")
  var wood:=tr.material_override as StandardMaterial3D
  check(wood!=null and wood.distance_fade_mode==BaseMaterial3D.DISTANCE_FADE_DISABLED,"Wilderness trunks remain visible and physical")
  r.expanse.set_quality("low");r.expanse._update_tree_lod(p)
  check(tr.multimesh.mesh==r.expanse.trunk_far and crown.multimesh.mesh==r.expanse.leaf_far and count==tr.multimesh.instance_count,"Wilderness low LOD preserves tree transforms")
  r.expanse.set_quality("medium");r.expanse._update_tree_lod(p)
  check(tr.multimesh.mesh==r.expanse.trunk_mesh,"Wilderness medium restores detailed tree")
 check(tile.node.has_node("PhysicalTerrainLayer7"),"Tree visual change preserves physical terrain collision")
 print("FOREST31_RESULT ",fails)
 quit(fails)
