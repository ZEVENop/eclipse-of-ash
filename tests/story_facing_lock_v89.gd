extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("LOCK89_PASS " if ok else "LOCK89_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.campaign.story.guided_start=true;g.start_game(false,false);g.set_physics_process(false);g._select_class("swordsman");await frames(4)
 var z:float=-87.;var p:=Vector3(g.realm.path_x(z),g.realm.road_y(z),z)
 g._teleport(p);await frames(4);p=g.hero.position
 var b:Node3D=g.battle
 for a in b.enemies:
  if is_instance_valid(a) and a.position.distance_to(p)<30.:
   a.position.x+=40.;a.hide()
 var front:Vector3=p+Vector3(0.,0.,-4.)
 var behind:Vector3=p+Vector3(0.,0.,1.4)
 front.y=g._floor_y(front);behind.y=g._floor_y(behind)
 var a:Node3D=b.spawn_roster("armored_hobgoblin",front)
 var c:Node3D=b.spawn_roster("goblin_scout",behind)
 b._refresh_active_ai(false);a.show();c.show()
 g.camera_yaw=0.;g.smooth_yaw=0.
 check(b.nearest(25.)==c,"Actual closer enemy behind hero exists")
 g.action("lock")
 check(g.lock_target==a,"Actual guided lock chooses forward enemy the camera sees")
 g.action("lock");check(g.lock_target==null,"Same real lock button unlocks")
 g.camera_yaw=PI;g.action("lock")
 check(g.lock_target==c,"Turning camera selects other actual enemy")
 g.action("lock")
 # A solid wall between the camera-facing target and player disqualifies it.
 var wall:=StaticBody3D.new();wall.collision_layer=2;wall.collision_mask=0
 var box:=BoxShape3D.new();box.size=Vector3(4.,3.,.22)
 var col:=CollisionShape3D.new();col.shape=box;wall.add_child(col);g.add_child(wall)
 wall.position=p+Vector3(0,1.5,-2.)
 await frames(2)
 g.camera_yaw=0.;g.action("lock")
 check(g.lock_target==c,"Occluded target rejected; nearest available fallback remains")
 g.action("lock");wall.queue_free();await frames(2)
 g.campaign.story.guided_start=false;g.camera_yaw=0.;g.action("lock")
 check(g.lock_target==c,"Original open-world lock behavior unchanged")
 print("LOCK89_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
