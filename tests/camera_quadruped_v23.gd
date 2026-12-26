extends SceneTree
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("CAMERA23_","PASS" if ok else "FAIL"," ",msg)
 if not ok:failures+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false)
 var p:=Vector3(g.realm.path_x(-88.),g.realm.road_y(-88.),-88.);g._teleport(p);await physics_frame
 var b:Node3D=g.battle
 var wolf:Node3D=b.spawn_roster("shadow_dire_wolf",g.hero.position+Vector3(1.8,0,1.65))
 b._refresh_active_ai(false)
 check(is_instance_valid(wolf) and wolf.visible and wolf.has_skeleton(),"Real visible authored quadruped")
 if not is_instance_valid(wolf):quit(1);return
 wolf.rotation.y=PI*.5
 var origin:Vector3=g.hero.position+Vector3.UP*1.62
 var envelope:AABB=b._camera_actor_envelope(wolf)
 var found:=0
 # Check several actual oriented flank poses, comparing production envelope
 # against old height-only sphere without modifying the actor or camera mesh.
 for x in [1.1,1.35,1.60,1.85]:
  wolf.position=g.hero.position+Vector3(x,0,1.65)
  var clear:float=b.camera_enemy_clearance(origin,origin+Vector3.BACK*3.15)
  var h:float=clampf(float(wolf.get_meta("visual_height",2.0)),.7,4.6)
  var old_center:Vector3=wolf.position+Vector3.UP*h*.48
  var old_radius:float=clampf(h*.37,.50,1.45)
  var old_lateral:float=Vector2(old_center.x-origin.x,old_center.y-origin.y).length()
  if old_lateral>=old_radius and clear<2.9:found+=1
  print("CAMERA23_METRIC x=",x," old_lateral=",old_lateral," old_radius=",old_radius," new=",clear," envelope=",envelope)
 check(found>0,"Oriented visible flank obstructs camera where old height-only sphere missed")
 wolf.position=g.hero.position+Vector3(6,0,1.65)
 var far:float=b.camera_enemy_clearance(origin,origin+Vector3.BACK*3.15)
 check(far>2.9,"Camera frees after quadruped moves away")
 print("CAMERA23_RESULT ",failures);g.queue_free();await process_frame;quit(failures)
