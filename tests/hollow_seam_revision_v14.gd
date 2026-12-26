extends SceneTree
var failed:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,text:String)->void:
 print(("HOLLOW_PASS " if ok else "HOLLOW_FAIL ")+text)
 if not ok:failed+=1
func frames(n:int)->void:
 for i in range(n):await physics_frame
func hit_name(c:KinematicCollision3D)->String:
 if c==null:return ""
 var collider:=c.get_collider()
 return collider.name if collider is Node else ""
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(6)
 g.start_game(true,false);await frames(12)
 var door:Vector3=g.lairs.entrances[0]
 var home:Vector3=g.lairs.dragon_points[0]
 var forward:=Vector3(home.x-door.x,0.,home.z-door.z).normalized()
 var side:=forward.cross(Vector3.UP).normalized()
 var middle:=door+forward*29.
 var mesh:MeshInstance3D=g.lairs.visible_roots[0].get_node("ContinuousRockMass")
 var rock:StaticBody3D=g.lairs.visible_roots[0].get_node("SolidLairRock")
 var shape:CollisionShape3D=rock.get_child(0)
 check(shape.shape is ConcavePolygonShape3D and shape.shape.backface_collision and rock.collision_layer&1!=0,"Same real sculpted mesh forms solid two-sided collision")
 print("HOLLOW_METRIC surface_faces=",mesh.mesh.get_faces().size()/3," mouth=",door," home=",home)
 var open:=door-forward*8.
 g._teleport(open);await frames(5);g.set_physics_process(false)
 var body:CharacterBody3D=g.player_body
 var coll:=body.move_and_collide(forward*23.0)
 var progress:float=(body.position-open).dot(forward)
 print("HOLLOW_METRIC mouth_progress=",progress," hit=",hit_name(coll))
 check(progress>20.0 and hit_name(coll)!="SolidLairRock","Actual player capsule traverses open front mouth")
 for s in [-1.0,1.0]:
  g._teleport(middle+side*s*47.0);await frames(3)
  # Physically clear a tiny 15cm terrain step so the horizontal sweep
  # tests rock, not a slight grade change at the edge of the pad.
  body.move_and_collide(Vector3.UP*.15)
  coll=body.move_and_collide(-side*s*40.0)
  print("HOLLOW_METRIC outside side=",s," pos=",body.position," hit=",hit_name(coll))
  check(hit_name(coll)=="SolidLairRock","Exterior foot collision blocks shell on side "+str(s))
  g._teleport(middle);await frames(3)
  coll=body.move_and_collide(side*s*30.0)
  print("HOLLOW_METRIC inside side=",s," pos=",body.position," hit=",hit_name(coll))
  check(hit_name(coll)=="SolidLairRock","Interior foot collision blocks shell on side "+str(s))
 g._teleport(door+forward*45.0);await frames(3)
 coll=body.move_and_collide(forward*40.0)
 check(hit_name(coll)=="SolidLairRock","Rounded chamber's rear is solid")
 g._teleport(middle+side*47.0);await frames(3)
 g.riding=true;g._update_mount_collision();await frames(3)
 body.rotation.y=atan2(side.x,side.z)
 check(not g.mounted_body_collider.disabled,"Actual horse hull enabled")
 coll=body.move_and_collide(-side*40.)
 print("HOLLOW_METRIC mounted exterior hit=",hit_name(coll)," pos=",body.position)
 check(hit_name(coll)=="SolidLairRock","Mounted horse cannot clip through exterior rock")
 g.riding=false;g._update_mount_collision();await frames(3)
 var all_rays:=true
 # Low-height rays at regular intervals on both side walls must hit the
 # actual rock; test beneath the old center-floor foot seams.
 for d in [5.,15.,25.,35.,45.,55.]:
  for s in [-1.,1.]:
   var a:Vector3=door+forward*d
   var b:Vector3=a+side*s*40.
   a.y=g.realm.height_at(a.x,a.z)+.45;b.y=a.y
   var q:=PhysicsRayQueryParameters3D.create(a,b,1,[body.get_rid()])
   var hit:=g.get_world_3d().direct_space_state.intersect_ray(q)
   if hit.is_empty() or String(hit.collider.name)!="SolidLairRock":
    all_rays=false
    print("HOLLOW_RAY_FAIL d=",d," s=",s," hit=",hit)
 check(all_rays,"All sampled low side wall seams have real solid rock contact")
 g.lairs.update_visibility(door+forward*100.)
 check(g.lairs.visible_roots[0].visible,"Rear approach remains visible before collider contact")
 print("HOLLOW_RESULT ",failed)
 g.queue_free();await process_frame;quit(failed)
