extends SceneTree
const T=preload("res://world/traversal_surfaces_v19.gd")
var failures:=0
class Stub extends Node3D:
 var player_body:CharacterBody3D
 func height_at(_x:float,_z:float)->float:return 4.
 func road_y(_z:float)->float:return 17.55
 func path_x(_z:float)->float:return 0.
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("TRAVERSAL_PASS " if ok else "TRAVERSAL_FAIL ")+msg)
 if not ok:failures+=1
func ray(r:Node3D,a:Vector3,b:Vector3)->Dictionary:
 return r.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,4,[r.player_body.get_rid()]))
func run():
 var r:=Stub.new();root.add_child(r)
 r.player_body=CharacterBody3D.new();r.add_child(r.player_body);r.player_body.collision_layer=0;r.player_body.collision_mask=1
 var cap:=CapsuleShape3D.new();cap.height=1.65;cap.radius=.32
 var cs:=CollisionShape3D.new();cs.shape=cap;cs.position.y=.825;r.player_body.add_child(cs)
 var c=load("res://world/cursed_colossi.gd").new();r.add_child(c);c.build(r)
 var retro=load("res://world/retro_world.gd").new();r.add_child(retro)
 retro.stone=retro._textured("res://assets/pbr/castle_brick_01_diff.jpg",Color.WHITE)
 retro.slate=retro._textured("res://assets/world/cathedral_BlackSlate.png",Color.WHITE)
 retro.rock_mesh=retro._rock_sculpt();retro._make_luminous_materials()
 retro._float_castle(Vector3(0,90,0),1.0,0.0)
 var route_realm=load("res://world/realm.gd").new();r.add_child(route_realm)
 var actual_cliff=load("res://assets/world/cliff.glb").instantiate();route_realm.add_child(actual_cliff);actual_cliff.position=Vector3(100,0,0)
 route_realm._physical_rock(actual_cliff)
 await physics_frame;await physics_frame;await process_frame
 var cliff_body=actual_cliff.get_node_or_null("ClimbableStoneCollision")
 check(cliff_body!=null and cliff_body.collision_layer==7,"actual route cliff tagged for physical climbing")
 var climbable:=Vector3.INF
 for xx in range(-4,5):
  for zz in range(-4,5):
   if climbable.is_finite():break
   var start:=Vector3(100+xx,18,zz)
   var hit:=ray(r,start,start-Vector3.UP*20)
   if not hit.is_empty() and hit.collider==cliff_body and hit.normal.y>.65 and hit.position.y>1.0:
    var candidate:=T.landing_position(r,hit.position+Vector3.UP,2)
    if candidate.is_finite() and candidate.y>1.0:climbable=candidate
  if climbable.is_finite():break
 check(climbable.is_finite() and climbable.y>1.0,"real route boulder has capsule-clear standing surface "+str(climbable))
 for i in range(2):
  var body:StaticBody3D=c.frozen_colliders[i]
  var count:int=int(body.get_meta("baked_triangle_count",0))
  check(count>1000 and body.collision_layer==7,"frozen posed mesh physical triangles %d: %d"%[i,count])
  var landing:=Vector3.INF
  var origin:Vector3=c.origins[i]
  for xx in range(-18,19,2):
   for zz in range(-18,19,2):
    if landing.is_finite():break
    var p:=origin+Vector3(xx,85,zz)
    var hit:=ray(r,p,p-Vector3.UP*80)
    if not hit.is_empty() and hit.collider==body and hit.normal.y>=.65:
     landing=T.landing_position(r,hit.position+Vector3.UP*.6,2.0)
   if landing.is_finite():break
  check(landing.is_finite() and landing.y>origin.y+5,"landable elevated statue surface %d: %s"%[i,landing])
  if landing.is_finite():
   r.player_body.global_position=landing+Vector3.UP*2.
   for j in range(120):
    await physics_frame
    r.player_body.move_and_collide(Vector3.DOWN*.07)
   check(r.player_body.global_position.y>=landing.y-.15,"capsule stood on actual statue mesh %d"%i)
 var castle:Node3D=retro.floaters[0].node
 var shell:StaticBody3D=castle.get_node("CitadelAuthenticShell")
 check(int(shell.get_meta("triangle_count",0))>1000,"authored castle walls and spires are actual physical shell %s"%shell.get_meta("triangle_count",0))
 for local in [Vector3(7,.9,10.8),Vector3(12.5,.9,0),Vector3(0,.9,3)]:
  var world:Vector3=castle.to_global(local)
  var hit:=T.floor_near(r,world,.2,2.0)
  check(not hit.is_empty() and absf(hit.position.y-90.1)<.08,"continuous terrace/nave floor "+str(local))
 var arch:=ray(r,castle.to_global(Vector3(0,1.0,10.5)),castle.to_global(Vector3(0,1.0,3)))
 check(arch.is_empty(),"front entrance open for actual walking: "+str(arch))
 var land:=T.landing_position(r,castle.to_global(Vector3(7,2,10.8)),6)
 check(land.is_finite(),"Creator lands on paved castle deck "+str(land))
 print("TRAVERSAL_RESULT ",failures)
 quit(failures)
