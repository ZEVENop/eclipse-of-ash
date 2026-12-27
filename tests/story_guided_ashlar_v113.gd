extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("ASHLAR113_PASS " if ok else "ASHLAR113_FAIL ")+msg)
 if not ok:failures+=1
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 var r:Node3D=g.realm;var expected:Dictionary={}
 for key in r.grounded_materials:
  var m:StandardMaterial3D=r.grounded_materials[key];var label:String=m.resource_name.to_lower()
  if (str(key).begins_with("tower.glb:") or str(key).begins_with("gatehouse.glb:")) and (label.contains("masonry") or label.contains("limestone")):
   expected[key]={"m":m,"tex":m.albedo_texture,"tint":m.albedo_color,"normal":m.normal_enabled,"normtex":m.normal_texture,"scale":m.normal_scale}
 var physical:int=r.obstacles.size();var paths:Array=r.map_paths();var sky:String=r.day_night.sky_shader.shader.code
 check(expected.size()>=3 and r.guided_ashlar_originals.is_empty(),"Original exact tower/gatehouse material instances found in legacy")
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(5)
 var valid:bool=r.guided_ashlar_enabled and r.guided_ashlar_originals.size()==expected.size()
 for key in expected:
  var m:StandardMaterial3D=r.grounded_materials[key]
  valid=valid and m==expected[key].m and m.albedo_texture.resource_path.ends_with("weathered_ashlar_v113.jpg") and m.normal_texture.resource_path.ends_with("weathered_ashlar_normal_v113.png")
 check(valid,"Actual guided new game upgrades only original tower/gatehouse shared material references")
 r.set_quality("low",true)
 check(r.guided_ashlar_originals.values().all(func(e):return not e.mat.normal_enabled),"Low mobile has no extra normal sample")
 r.set_quality("high",true)
 check(r.guided_ashlar_originals.values().all(func(e):return e.mat.normal_enabled),"High quality original new stone normal detail active")
 check(r.obstacles.size()==physical and r.map_paths()==paths and r.day_night.sky_shader.shader.code==sky,"All existing obstacles, paths and original sky unchanged")
 r.set_guided_ashlar(false)
 var restored:bool=r.guided_ashlar_originals.is_empty()
 for key in expected:
  var e:Dictionary=expected[key];var m:StandardMaterial3D=r.grounded_materials[key]
  restored=restored and m==e.m and m.albedo_texture==e.tex and m.albedo_color==e.tint and m.normal_texture==e.normtex and m.normal_scale==e.scale and m.normal_enabled==e.normal
 check(restored,"Legacy original material resources exactly restored")
 print("ASHLAR113_RESULT ",failures);g.queue_free();await process_frame;quit(failures)
