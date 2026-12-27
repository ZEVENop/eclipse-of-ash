extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("GUARD91_PASS " if ok else "GUARD91_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.campaign.story.guided_start=true;g.start_game(false,false);g.set_physics_process(false);g._select_class("swordsman");await frames(4)
 var z:float=-87.
 g._teleport(Vector3(g.realm.path_x(z),g.realm.road_y(z),z));await frames(4)
 var b:Node3D=g.battle
 var p:Vector3=g.hero.position
 for e in b.enemies:
  if is_instance_valid(e) and e.position.distance_to(p)<30.:
   e.position.x+=40.;e.hide()
 var target:Node3D=b.spawn_roster("goblin_scout",p+Vector3(0.,0.,-2.2))
 b._refresh_active_ai(false);target.show()
 g.camera_yaw=0.;g.hero.rotation.y=PI;g.action("lock")
 check(g.lock_target==target and not b._guard_front(target.position),"Actual lock camera and initially opposite body recorded")
 g.action("guard")
 check(b.guard and b._guard_front(target.position),"Guided lock guard aligns actual shield and body")
 var health:float=b.health;var stamina:float=b.stamina
 b.hurt(20.,"",target.position)
 check(b.feedback=="GUARDED" and b.health>health-5. and b.stamina<stamina,"Real frontal guard consumes stamina and mitigates incoming damage")
 # Real gameplay physics: a backward joystick step must not expose back
 # to the locked opponent while shield is held.
 g.ui.guard_held=true;g.camera_yaw=0.;g.smooth_yaw=0.
 var before:Vector3=g.player_body.position
 g.ui.joystick.axis=Vector2(0.,.75);g.set_physics_process(true);await frames(15)
 g.ui.joystick.reset();g.set_physics_process(false)
 check(g.player_body.position.z>before.z+.08 and b.guard and b._guard_front(target.position),"Actual guarded backward movement retains shield facing")
 g.ui.guard_held=false
 g.action("guard_release");check(not b.guard,"Release retains normal input")
 g.action("lock");g.first_person=true;g.camera_yaw=0.;g.hero.rotation.y=PI;b.invulnerability=0.
 g.action("guard")
 check(b.guard and b._guard_front(target.position),"Guided FPP guard matches camera without lock")
 g.action("guard_release");g.campaign.story.guided_start=false;g.hero.rotation.y=PI;b.invulnerability=0.
 g.action("guard")
 check(b.guard and not b._guard_front(target.position),"Legacy body-facing defense untouched")
 g.action("guard_release")
 # Exercise an actual hostile projectile and normal guard button; record
 # real damage contact rather than incorrectly calling it a blade hit.
 g.campaign.story.guided_start=true;g.first_person=false;g.camera_yaw=0.
 g.hero.rotation.y=0.;g.lock_target=target
 target.position=g.hero.position+Vector3(0.,0.,-3.)
 target.position.y=g._floor_y(target.position);target.health=target.max_health
 b._refresh_active_ai(false);b.stamina=100.;b.guard_break_time=0.;b.player_stagger=0.
 var shot_pos:Vector3=g.hero.position+Vector3(0,1.05,-1.25)
 var hits:int=b.reflected_total_contacts
 b.launch(shot_pos,Vector3.BACK,false,12.,"fire",target)
 g.action("guard")
 var reflected:bool=false
 for shot in b.shots:
  if shot.kind=="reflected" and shot.friendly:reflected=true
 check(reflected,"Actual guard redirects a live hostile projectile")
 g.ui.guard_held=true;g.set_physics_process(true);await frames(18);g.set_physics_process(false)
 g.ui.guard_held=false;g.action("guard_release")
 check(b.reflected_total_contacts>hits and target.health<target.max_health,"Actual reflected projectile damage metric records contact")
 print("GUARD91_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
