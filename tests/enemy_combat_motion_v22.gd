extends SceneTree
var failed:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("V22_ENEMY_PASS " if ok else "V22_ENEMY_FAIL ")+label)
 if not ok:failed+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);await process_frame
 var b:Node3D=g.battle;var h:Node3D=g.hero
 b.creator_allowed=false;b.campaign.chill=false;b.creator_one_hit=false
 var z:float=-88.;var x:float=g.realm.path_x(z)
 g._teleport(Vector3(x,g.realm.height_at(x,z),z));await physics_frame
 var p:Vector3=h.position;b.health=b.max_health;b.invulnerability=10.
 var scout:Node3D=b.spawn_roster("goblin_scout",p+Vector3(0.,0.,-4.2))
 scout.cooldown=99.;b._refresh_active_ai(false)
 var old:Vector3=scout.position
 for i in range(14):b.update(.04);scout.rig.player.advance(.04)
 check(scout.position.distance_to(old)>.25 and scout.rig.current_state in ["walk","run"],"Actual ground monster approaches using real authored locomotion")
 var wall:=StaticBody3D.new();wall.collision_layer=1;wall.collision_mask=0
 var shape:=BoxShape3D.new();shape.size=Vector3(8.,3.,.14)
 var cs:=CollisionShape3D.new();cs.shape=shape;wall.add_child(cs);g.add_child(wall)
 wall.position=scout.position+Vector3(0.,1.2,.27)
 await physics_frame
 for i in range(20):b.update(.04);scout.rig.player.advance(.04)
 var settled:Vector3=scout.position
 for i in range(15):b.update(.04);scout.rig.player.advance(.04)
 check(scout.position.distance_to(settled)<.12 and scout.rig.current_state=="idle","Monster collision stops blocked movement and switches to idle, not sliding")
 wall.queue_free();await physics_frame
 var archer:Node3D=b.spawn_roster("goblin_archer",p+Vector3(0.,0.,-4.6))
 b._refresh_active_ai(false);archer.cooldown=0.;archer.poise=0.;archer.rig.release_action()
 var baseline:int=b.shots.size()
 b._roster_ranged_tick(archer,.016,archer.position.distance_to(h.position),"archer")
 check(archer.get_meta("enemy_cast_active",false) and b.shots.size()==baseline,"Enemy bow draw is visible before release")
 b._roster_ranged_tick(archer,.20,archer.position.distance_to(h.position),"archer")
 check(b.shots.size()==baseline,"Enemy ranged windup cannot deal premature projectile damage")
 b._roster_ranged_tick(archer,.22,archer.position.distance_to(h.position),"archer")
 check(b.shots.size()==baseline+1,"Enemy Bow releases once after actual windup")
 var blocker:=StaticBody3D.new();blocker.collision_layer=1;blocker.collision_mask=0
 var box:=BoxShape3D.new();box.size=Vector3(5.,4.,.15);var collider:=CollisionShape3D.new();collider.shape=box;blocker.add_child(collider)
 g.add_child(blocker);blocker.position=p+Vector3(0.,1.1,-.75);await physics_frame
 b.launch(p+Vector3(0.,1.1,-.24),Vector3.FORWARD,true,22.,"arrow")
 var shot:Dictionary=b.shots[-1]
 b.update(.07)
 check(shot.life<=0.,"Actual projectile swept ray stops at physical wall")
 var wolf:Node3D=b.spawn_roster("shadow_dire_wolf",p+Vector3(0.,0.,2.0))
 b._refresh_active_ai(false)
 var view_origin:Vector3=h.position+Vector3.UP*1.55
 var available:float=b.camera_enemy_clearance(view_origin,view_origin+Vector3.BACK*3.15)
 check(is_instance_valid(wolf) and wolf.visible and available<2.6,"Visible enemy behind hero shortens camera before its body")
 var old_step:Vector3=p+Vector3(0.,0.,1.0)
 var attempted:Vector3=p+Vector3(0.,0.,1.92)
 var adjusted:Vector3=b.resolve_player_enemy_step(old_step,attempted)
 check(adjusted.z<attempted.z-.08,"Soft player stride cannot walk through tangible ground enemy")
 var retreat:Vector3=b.resolve_player_enemy_step(attempted,old_step)
 check(retreat.distance_to(old_step)<.01,"Player can retreat freely from existing body overlap")
 g._activate_demon_realm();await physics_frame
 var demon_point:Vector3=g.demon_realm.spawn_points()[0]
 var flyer:Node3D=b.spawn_roster("obsidian_gargoyle",demon_point)
 check(is_instance_valid(flyer),"Actual demon winged roster actor spawns in its legitimate realm")
 if is_instance_valid(flyer):
  g._teleport(demon_point+Vector3(0.,0.,2.))
  b._refresh_active_ai(false);flyer.cooldown=0.;flyer.poise=0.;flyer.rig.release_action()
  b.invulnerability=0.;b.health=b.max_health
  var hp:float=b.health
  b._roster_flight_tick(flyer,.016,flyer.position.distance_to(h.position))
  check(flyer.get_meta("flight_windup",-1.)>0 and b.health==hp and flyer.rig.current_state=="fly_attack","Winged foe real flight attack begins before damage")
  b._roster_flight_tick(flyer,.36,flyer.position.distance_to(h.position))
  check(flyer.get_meta("flight_windup",1.)<0 and (b.health<hp or flyer.position.distance_to(h.position)>5.),"Winged contact rechecks actual 3D distance after live winged telegraph")
 print("V22_ENEMY_RESULT ",failed)
 g.queue_free();await process_frame;quit(failed)
