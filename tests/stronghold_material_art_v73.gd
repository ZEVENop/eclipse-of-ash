extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 print(("MASONRY73_PASS " if ok else "MASONRY73_FAIL ")+label)
 if not ok:failures+=1
func material(n:Node3D,suffix:String)->StandardMaterial3D:
 var m:MeshInstance3D=n.find_child("*"+suffix,true,false) as MeshInstance3D
 return m.get_active_material(0) as StandardMaterial3D if is_instance_valid(m) and m.mesh else null
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);g.realm.set_quality("medium",true)
 var r:Node3D=g.realm
 var village_gate:=material(r.gate_nodes[0],"AshMasonry")
 var ascent_gate:=material(r.gate_nodes[1],"AshMasonry")
 var keep:=material(r.keep_node,"AshMasonry")
 check(village_gate.albedo_texture.resource_path.ends_with("gatehouse_AshMasonry.png"),"Ordinary bridge/village gate retains original material")
 check(ascent_gate.albedo_texture.resource_path.ends_with("ascent_weathered_masonry_v73.png") and ascent_gate.albedo_texture.get_size()==Vector2(512,512) and ascent_gate.uv1_scale==Vector3.ONE and not ascent_gate.normal_enabled,"Ascent gate uses one-fetch licensed grain with original UV, medium no extra normal fetch")
 check(keep.albedo_texture.resource_path.ends_with("castle_brick_01_diff.jpg") and keep.normal_texture.resource_path.ends_with("castle_brick_01_nor_gl.jpg") and keep.normal_scale>.4,"Actual main keep ashlar uses existing licensed matching diffuse/normal")
 check(material(r.gate_nodes[1],"CutLimestone").albedo_texture.resource_path.ends_with("gatehouse_CutLimestone.png") and material(r.keep_node,"CutLimestone").albedo_texture.resource_path.ends_with("cathedral_CutLimestone.png"),"Original gate and keep limestone trim retained")
 var windows:=0
 for n:MeshInstance3D in r.keep_node.find_children("*Glass","MeshInstance3D",true,false):
  var m:=n.get_active_material(0) as StandardMaterial3D
  if m and m.emission_enabled and m.albedo_texture.resource_path.ends_with("gothic_leaded_glass_v22.png"):windows+=1
 check(windows==4,"All four original keep window colors and leaded geometry retained")
 var road:ShaderMaterial=r.terrain_fill.ascent_road_material
 check(road.shader.resource_path.ends_with("galaxy_road_v19.gdshader") and road.shader.code.count("texture(")==3,"Same native galaxy shader and same three sampled PBR maps")
 check(r.terrain_fill.plaza_stone_material.get_shader_parameter("village_stone")==1. and road.get_shader_parameter("village_stone")==0.,"Village matte mode not replaced by galaxy road finish")
 var marker:Node3D=r.get_node("GoldStarAscentMarkerLamps")
 check(marker.get_child_count()==2 and marker.get_meta("marker_count",0)==12 and marker.get_child(1).multimesh.instance_count==24,"Original twelve markers/24 perpendicular star faces, still only two instanced draws")
 var stars:MultiMeshInstance3D=marker.get_child(1)
 var bounds:=stars.multimesh.mesh.get_aabb()
 check(bounds.size.y>.82 and bounds.size.y<.94 and bounds.size.x>.84 and bounds.size.x<.94,"Original five-point outer star dimensions preserved")
 check(r.gate_nodes[1].find_children("*","CollisionShape3D",true,false).size()>=3 and r.keep_node.has_node("WestGableMasonryCourseSolid52"),"Actual gate and sealed keep west-gable physical collision retained")
 print("MASONRY73_METRIC windows=",windows," star_bounds=",bounds," texture_reads=",road.shader.code.count("texture("))
 print("MASONRY73_RESULT ",failures)
 quit(failures)
