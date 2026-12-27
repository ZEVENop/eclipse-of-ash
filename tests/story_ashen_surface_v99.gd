extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("ASH99_PASS " if ok else "ASH99_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in range(n):await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 var d:Node3D=g.demon_realm
 var sky_code:String=d.environment.sky.sky_material.shader.code
 var path_before:Array=d.map_paths()
 var solid_count:int=d.pocket.find_children("*","StaticBody3D",true,false).size()
 check(not d.ashen_ground_debris.visible and not d.ashen_fracture_batch.visible,"Surface state hides all guided-only dressing")
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(4)
 g._teleport(d.entry_world);await frames(4);g.action("talk");await frames(8)
 check(d.active and d.guided_camp_enabled and d.ashen_ground_debris.visible and d.ashen_fracture_batch.visible,"Actual guided portal enables volcanic detail")
 var mm:MultiMesh=d.ashen_ground_debris.multimesh
 check(mm.instance_count>120 and mm.instance_count<420 and mm.mesh.get_surface_count()==1,"Bounded single-surface debris batch")
 var max_y:float=0.;var bad:int=0
 var authored:Array=mm.get_meta("authored_transforms",[])
 check(authored.size()==mm.instance_count,"Exact authored transforms stored for dummy-renderer regression")
 for t:Transform3D in authored:
  max_y=maxf(max_y,t.origin.y+t.basis.y.length()*.52)
  var p:=Vector2(t.origin.x,t.origin.z)
  if absf(p.x)<4.5 or absf(absf(p.x)-35.)<5.1 or absf(p.y-22.)<3.5 or absf(p.y+15.)<3.5 or p.distance_to(Vector2(-5,15))<5.1:bad+=1
 print("ASH99_DEBRIS ",mm.instance_count," max top ",max_y," intrusion ",bad)
 check(bad==0 and max_y<.13,"Ground fragments remain low and outside lanes, refuge, and lava")
 check(d.ashen_fracture_batch.mesh.get_surface_count()==1 and d.ashen_fracture_batch.mesh.surface_get_array_len(0)>1500,"Branching fractures batched as one actual mesh")
 var old_visible:int=0;var lava_ok:=true
 for crack in d.legacy_fractures:
  if crack.visible:old_visible+=1
 for channel in d.lava_channels:
  if channel.material_override!=d.ashen_lava_material:lava_ok=false
 check(old_visible==0 and lava_ok,"Guided lava uses new shader and hides only legacy flat cracks")
 check(d.environment.ambient_light_color==Color(.58,.61,.70) and d.realm_key_light.light_color==Color(.98,.78,.66),"Guided neutral key and ash ambient preserve one light")
 check(d.environment.sky.sky_material.shader.code==sky_code and d.pocket.find_children("*","StaticBody3D",true,false).size()==solid_count,"Original sky and all static collision bodies unchanged")
 check(d.map_paths().size()==path_before.size()+1,"Only pre-existing guided refuge map spur differs from legacy")
 g._leave_demon_realm();await frames(5)
 check(not d.ashen_ground_debris.visible and not d.ashen_fracture_batch.visible and d.lava_channels[0].material_override==d.material_lava,"Exit restores legacy material and hides pocket dressing")
 d.guided_camp_enabled=false;d.set_active(true)
 check(not d.ashen_ground_debris.visible and not d.ashen_fracture_batch.visible and d.legacy_fractures[0].visible and d.lava_channels[0].material_override==d.material_lava and d.environment.ambient_light_color==Color(.58,.43,.48) and d.realm_key_light.light_color==Color(.98,.53,.38),"Legacy mode exact visual branch remains")
 print("ASH99_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
