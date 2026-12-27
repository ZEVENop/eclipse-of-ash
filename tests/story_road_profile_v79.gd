extends SceneTree
var failures:int=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("ROAD79_PASS " if ok else "ROAD79_FAIL ")+msg)
 if not ok:failures+=1
func run():
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false)
 var r:Node3D=g.realm
 var f:Node3D=r.terrain_fill
 var slab:ShaderMaterial=f.ascent_road_material
 var mortar:ShaderMaterial=f.ascent_mortar
 var plaza:ShaderMaterial=f.plaza_stone_material
 var sun:Node3D=r.sun;var moon:Node3D=r.moon
 var decks:Array=r.find_children("ActualBridgeDeckCollision","StaticBody3D",true,false)
 var material_nodes:Array=r.find_children("IndividualDarkGalaxyStoneSlabs","MeshInstance3D",true,false)
 check(absf(float(slab.get_shader_parameter("story_stone_realism")))<.001 and absf(float(mortar.get_shader_parameter("story_stone_realism")))<.001,"Original non-guided road profile remains default")
 g.campaign.story.guided_start=true
 g.start_game(false,false);g.set_physics_process(false)
 check(slab.get_shader_parameter("story_stone_realism")==1.0 and mortar.get_shader_parameter("story_stone_realism")==1.0,"Actual guided game enables same mineral geometry with adjusted material")
 check(plaza.get_shader_parameter("village_stone")==1.0 and plaza.get_shader_parameter("story_stone_realism")==0.0,"Village matte materials unchanged")
 check(r.sun==sun and r.moon==moon and r.find_children("ActualBridgeDeckCollision","StaticBody3D",true,false)==decks and r.find_children("IndividualDarkGalaxyStoneSlabs","MeshInstance3D",true,false)==material_nodes,"Original sky, actual road meshes and bridge collisions preserved")
 r.set_quality("low");check(slab.get_shader_parameter("story_stone_realism")==1.0 and slab.get_shader_parameter("detail_gain")<.5,"Low mode retains display profile without extra normal sampling")
 r.set_quality("high");check(slab.get_shader_parameter("story_stone_realism")==1.0 and slab.get_shader_parameter("detail_gain")>.5,"High mode restores existing normal detail")
 g._save_checkpoint(true);g._load_checkpoint();g.set_physics_process(false)
 check(slab.get_shader_parameter("story_stone_realism")==1.0,"Resume restores guided road profile")
 g.start_game(true,false);g.set_physics_process(false)
 check(slab.get_shader_parameter("story_stone_realism")==0.0 and mortar.get_shader_parameter("story_stone_realism")==0.0,"Chill uses original bright mineral network")
 print("ROAD79_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
