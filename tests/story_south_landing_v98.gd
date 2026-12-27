extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("LAND98_PASS " if ok else "LAND98_FAIL ")+msg)
 if not ok:failures+=1
func floor_hit(g:Node3D,p:Vector2)->Dictionary:
 var query:=PhysicsRayQueryParameters3D.create(Vector3(p.x,20.,p.y),Vector3(p.x,0.,p.y),3)
 return g.get_world_3d().direct_space_state.intersect_ray(query)
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 var a:=Vector2(-82.77064,-297.7365);var b:=Vector2(-79.6851,-296.3067)
 var covered:=0;var max_step:=0.;var last:=NAN;var saw_apron:=false;var saw_deck:=false
 for i in range(51):
  var p:=a.lerp(b,float(i)/50.)
  var hit:=floor_hit(g,p)
  if hit.is_empty():continue
  covered+=1
  var y:float=hit.position.y
  if is_finite(last):max_step=maxf(max_step,absf(y-last))
  last=y
  if hit.collider.name=="SouthLandingApronCollision":saw_apron=true
  if hit.collider.name=="ActualBridgeDeckCollision":saw_deck=true
 print("LAND98_PROFILE ",covered," max physical step ",max_step," apron ",saw_apron," deck ",saw_deck)
 check(covered==51,"Every exact previously blocked reverse approach sample has physical floor")
 check(saw_apron and saw_deck,"Exact visible stone apron carries the reverse approach into original deck")
 check(max_step<.07,"Former 30cm physical step is gone across actual ray profile")
 var route:Array[Vector3]=g.realm.castle_bypass_route()
 var end:Vector3=route[-1];var direction:Vector3=(end-route[-2]);direction.y=0.;direction=direction.normalized()
 var side:=direction.cross(Vector3.UP)
 var max_lip:=0.
 for x in [-2.,-1.,0.,1.,2.]:
  var before:Vector3=end+direction*3.95+side*float(x)
  var after:Vector3=end+direction*4.08+side*float(x)
  var h0:=floor_hit(g,Vector2(before.x,before.z));var h1:=floor_hit(g,Vector2(after.x,after.z))
  if not h0.is_empty() and not h1.is_empty():max_lip=maxf(max_lip,absf(h0.position.y-h1.position.y))
  else:max_lip=INF
 print("LAND98_OUTER_LIP ",max_lip)
 check(max_lip<.15,"Apron far edge meets terrain without another step")
 var deck:Node=g.find_child("CastleColossiDescent",true,false)
 check(is_instance_valid(deck) and is_instance_valid(deck.find_child("StructuralRailAndPierColliders",true,false)),"Original structural rails retained")
 print("LAND98_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
