extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("DETAIL22_PASS " if ok else "DETAIL22_FAIL ")+msg)
 if not ok:failures+=1
func run():
 var r:Node3D=load("res://world/realm.gd").new()
 root.add_child(r);r.build()
 preload("res://world/pbr_polish.gd").apply(r)
 var t:Node3D=r.terrain_fill
 check(t.tree_templates.size()==3 and t.tree_templates[0][1].get_faces().size()>100,"Three original forest templates retain real canopy meshes")
 check(t.bark_material.albedo_texture.resource_path.ends_with("forest_bark_v31.jpg") and t.bark_material.normal_texture.resource_path.ends_with("forest_bark_normal_v31.jpg"),"Real CC0 bark color/normal maps retained through PBR pass")
 check(t.tree_leaf_material.albedo_texture.resource_path.ends_with("forest_twigs_v31.png") and t.tree_leaf_material.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and t.leaf_material.albedo_texture.resource_path.ends_with("oak_leaf_cluster_v22.png") and t.low_cap.albedo_texture.resource_path.ends_with("mushroom_cap_organic_v22.png"),"Detailed foliage and organic fungal textures are attached to actual materials")
 var grass:Array=[]
 var total:=0
 for g in t.groups:
  if int(g.tier)==3:
   grass.append(g);total+=int(g.count)
 check(grass.size()>=6 and total>120,"Real route-edge grass clusters use bounded visual multi-meshes")
 r.set_quality("high")
 var high_count:=0
 for g in grass:high_count+=g.node.multimesh.visible_instance_count
 r.set_quality("medium")
 var medium_count:=0
 for g in grass:medium_count+=g.node.multimesh.visible_instance_count
 r.mobile_scene=true;r.perf_tier=3
 t.update_visibility(Vector3(r.path_x(5),r.road_y(5)+2.0,5))
 var budget_count:=0
 for g in grass:budget_count+=g.node.multimesh.visible_instance_count
 check(high_count>medium_count and medium_count>budget_count and budget_count>0,"High detail > medium > pressured mobile vegetation budget")
 var castle:Node3D=r.retro_world.floaters[0].node
 var textured:=false
 for m in castle.find_children("*","MeshInstance3D",true,false):
  if not m.mesh:continue
  for i in range(m.mesh.get_surface_count()):
   var mat:Material=m.get_active_material(i)
   if mat is StandardMaterial3D and mat.albedo_texture and mat.albedo_texture.resource_path.ends_with("gothic_leaded_glass_v22.png"):
    textured=textured or mat.emission_texture!=null
 check(textured,"Real floating cathedral window faces use original textured leaded glass")
 check(r.retro_world.stone.normal_texture!=null and r.retro_world.stone.has_meta("v22_detail_roughness"),"Castle masonry has authored relief and roughness resources")
 r.set_quality("high")
 check(r.retro_world.stone.normal_enabled and r.retro_world.stone.roughness_texture!=null,"High quality uses actual PBR stone relief and roughness")
 r.set_quality("low")
 check(not r.retro_world.stone.normal_enabled and r.retro_world.stone.roughness_texture==null,"Low quality avoids added masonry normal and roughness fetches")
 check(castle.has_node("CitadelAuthenticShell") and castle.has_node("CitadelCourtyardPavingSolid"),"Visual detail does not remove physical castle shell or walkable deck")
 print("DETAIL22_BUDGET grass clusters=",grass.size()," high=",high_count," medium=",medium_count," pressure=",budget_count)
 print("DETAIL22_RESULT ",failures)
 quit(failures)
