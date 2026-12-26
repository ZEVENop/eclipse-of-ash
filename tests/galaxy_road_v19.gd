extends SceneTree
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("V19_ROAD_PASS " if ok else "V19_ROAD_FAIL ")+label)
 if not ok:failures+=1
func run()->void:
 var r:Node3D=load("res://world/realm.gd").new();root.add_child(r)
 r.quality="medium";r.build();await process_frame
 var slab:ShaderMaterial=r.terrain_fill.ascent_road_material
 check(slab.shader.resource_path.ends_with("galaxy_road_v19.gdshader") and slab.get_shader_parameter("stone")!=null,"Real ascent material uses new resource and authored stone")
 var decks:Array=r.find_children("IndividualDarkGalaxyStoneSlabs","MeshInstance3D",true,false)
 check(decks.size()>=2 and decks[0].material_override==slab and decks[1].material_override==slab,"Heliac and descent share same new PBR shader")
 var ascent_count:=0
 for n in r.terrain_fill.cobble_underlays:
  if n.material_override==slab and n.has_meta("tile_count"):ascent_count+=1
 check(ascent_count>=3,"Cave to castle actual road flagstones use vein shader")
 var markers:Node3D=r.get_node_or_null("GoldStarAscentMarkerLamps")
 check(is_instance_valid(markers) and markers.get_meta("marker_count",0)==12 and markers.get_child_count()==2,"12 gold markers in two draws")
 var colliders:Array=r.find_children("ActualBridgeDeckCollision","StaticBody3D",true,false)
 check(colliders.size()>=2 and colliders[0].get_child_count()>0,"Both original real deck collision bodies still present")
 check(r.terrain_fill.plaza_stone_material.get_shader_parameter("village_stone")==1.0,"Village material still selects matte village mode")
 print("V19_ROAD_RESULT ",failures)
 r.queue_free();await process_frame;quit(failures)
