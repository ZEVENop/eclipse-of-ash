extends SceneTree
const T=preload("res://world/traversal_surfaces_v19.gd")
var failures:=0
class Stub extends Node3D:
 var player_body:CharacterBody3D
 func height_at(_x:float,_z:float)->float:return 4.
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("STUDY22_PASS " if ok else "STUDY22_FAIL ")+msg)
 if not ok:failures+=1
func ray(r:Node3D,a:Vector3,b:Vector3,mask:int=1)->Dictionary:
 return r.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,mask,[r.player_body.get_rid()]))
func run():
 var r:=Stub.new();root.add_child(r)
 r.player_body=CharacterBody3D.new();r.add_child(r.player_body);r.player_body.collision_layer=0;r.player_body.collision_mask=1
 var cap:=CapsuleShape3D.new();cap.height=1.65;cap.radius=.32
 var cs:=CollisionShape3D.new();cs.shape=cap;cs.position.y=.825;r.player_body.add_child(cs)
 var retro:Node3D=load("res://world/retro_world.gd").new();r.add_child(retro)
 retro.stone=retro._textured("res://assets/pbr/castle_brick_01_diff.jpg",Color.WHITE)
 retro.slate=retro._textured("res://assets/world/cathedral_BlackSlate.png",Color.WHITE)
 retro.rock_mesh=retro._rock_sculpt();retro._make_luminous_materials()
 retro._float_castle(Vector3(0,90,0),1.0,0.0)
 retro._float_castle(Vector3(50,110,0),1.25,1.0)
 await physics_frame;await physics_frame
 var c:Node3D=retro.floaters[0].node
 var study:Node3D=retro.floaters[0].study
 var second:Node3D=retro.floaters[1].study
 check(is_instance_valid(study) and is_instance_valid(second),"Actual authored sky castles contain their furnished study")
 check(study.get_meta("rear_wall_closed",false) and study.solids.get_child_count()>30,"Rear wall and visible furniture are physically represented")
 check(study.get_meta("batched_material_draws",99)<35 and study.get_meta("study_prop_count",0)>=18,"Material-batched furniture, shelves, books and bottles fit bounded render budget")
 check(study.visual_root.get_child(0).mesh==second.visual_root.get_child(0).mesh,"Scaled second castle reuses exact static furniture meshes")
 var entry:=ray(r,c.to_global(Vector3(0,1,11.5)),c.to_global(Vector3(0,1,3)))
 check(entry.is_empty(),"Original front arch remains open")
 for x in [-1.15,0.0,1.15]:
  var passage:=ray(r,c.to_global(Vector3(x,1,8.5)),c.to_global(Vector3(x,1,-7.5)))
  check(passage.is_empty(),"Resident and walkable aisle remains open x="+str(x))
 for q in [Vector3(0,.55,-4),Vector3(-2.5,.55,1),Vector3(2.5,.55,-5)]:
  var floor:=T.floor_near(r,c.to_global(q),.15,1.5)
  check(not floor.is_empty() and absf(float(floor.position.y)-(90.10))<.10,"Continuous physical study floor "+str(q))
 var back:=ray(r,c.to_global(Vector3(0,2,-10.8)),c.to_global(Vector3(0,2,-14.5)))
 check(not back.is_empty() and back.collider==study.solids,"Actual rear rectangular hole is closed by visible masonry collision")
 var window:=ray(r,c.to_global(Vector3(0,10,-12)),c.to_global(Vector3(0,10,-15)))
 check(not window.is_empty() and window.collider==study.solids,"Existing upper pointed rear window filled with exact visible glass collision")
 var desk:=ray(r,c.to_global(Vector3(5.10,2,-1.8)),c.to_global(Vector3(5.10,.2,-1.8)),4)
 check(not desk.is_empty() and desk.collider==study.solids and desk.position.y>91.1,"Actual study tabletop surface is solid")
 study.update_view(c.to_global(Vector3(0,1.8,5)),"high",false)
 var near:=0
 for l in study.lamps:
  if l.visible:near+=1
 check(near==3 and study.visual_root.visible,"High near study shows local warm/cool lamps and furniture")
 study.update_view(c.to_global(Vector3(0,1.8,5)),"medium",true)
 var pressure:=0
 for l in study.lamps:
  if l.visible:pressure+=1
 check(pressure==1,"Adaptive mobile pressure limits local lights without hiding walkable detail")
 study.update_view(c.to_global(Vector3(0,-15,0)),"medium",false)
 check(not study.visual_root.visible,"A viewer below solid bedrock does not submit occluded study props")
 study.update_view(Vector3(0,0,0),"medium",false)
 check(not study.visual_root.visible and study.solids.collision_layer==7,"Distant furnishings hidden but structural rear wall and collision always present")
 print("STUDY22_BUDGET template_draws=",study.get_meta("batched_material_draws")," collision_shapes=",study.solids.get_child_count()," lights=",near," pressure=",pressure)
 print("STUDY22_RESULT ",failures)
 quit(failures)
