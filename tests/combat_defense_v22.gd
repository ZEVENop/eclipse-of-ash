extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("V22_DEFENSE_PASS " if ok else "V22_DEFENSE_FAIL ")+label)
 if not ok:failures+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);await process_frame
 var b:Node3D=g.battle;var h:Node3D=g.hero
 b.creator_allowed=false;b.creator_one_hit=false;b.campaign.chill=false
 var z:float=-87.;var x:float=g.realm.path_x(z)
 g._teleport(Vector3(x,g.realm.height_at(x,z),z))
 await physics_frame;h.rotation.y=0.;b.health=b.max_health;b.stamina=100.
 check(not b._safe(h.position) and not b.creator_allowed,"Actual normal campaign battle area, no godmode")
 var p:Vector3=h.position
 var front:Vector3=p+Vector3(0.,0.,-2.)
 var behind:Vector3=p+Vector3(0.,0.,2.)
 b.set_guard_input(true);b.invulnerability=0.
 var hp:float=b.health;b.hurt(20.,"",front)
 check(b.health<hp and b.health>hp-5. and b.stamina<100. and b.feedback=="GUARDED","Front guard mitigates hit but consumes stamina")
 b.invulnerability=0.;hp=b.health;b.hurt(20.,"",behind)
 check(b.health<=hp-19. and b.feedback=="HIT","Rear hit bypasses guard")
 b.invulnerability=0.;b.player_stagger=0.;b.stamina=2.;b.set_guard_input(true);b.hurt(25.,"",front)
 check(b.guard_break_time>0. and b.stamina==0. and b.feedback=="GUARD BROKEN" and not b.guard,"Exhausted guard breaks with real stagger")
 b.set_guard_input(false);b.guard_break_time=0.;b.player_stagger=0.;b.invulnerability=0.;b.health=b.max_health;b.stamina=100.
 check(b.begin_roll() and b.stamina<100.,"Roll uses stamina and bounded recovery")
 hp=b.health;b.hurt(10.,"",front)
 check(b.health<hp,"Dodge startup is not immortal")
 b.invulnerability=0.;b.dodge_elapsed=.15;hp=b.health;b.hurt(10.,"",front)
 check(b.health==hp and b.feedback=="DODGED","Actual middle dodge invulnerability")
 b.invulnerability=0.;b.dodge_elapsed=.40;hp=b.health;b.hurt(10.,"",front)
 check(b.health<hp,"Dodge recovery can be punished")
 b.dodge_remaining=0.;b.player_stagger=0.;b.invulnerability=0.;b.stamina=100.;b.cool=0.;b.health=b.max_health
 b.strike("strike");b._melee_tick(.10)
 check(b.stamina<100. and not b.begin_roll(),"Attack windup commits and cannot spam dodge")
 var sta:float=b.stamina;b.update_resources(.10)
 check(b.stamina==sta,"Stamina recharge delay prevents free spam")
 b._cancel_melee();b.stamina=100.;b.health=b.max_health
 var target:Node3D=b.spawn_roster("goblin_scout",p+Vector3(0.,0.,-1.6))
 b._refresh_active_ai(false);target.cooldown=0.;target.poise=0.;target.rig.release_action()
 check(is_instance_valid(target) and b.is_active_enemy(target),"Live normal monster active in original roster")
 hp=b.health;var started:bool=b._enemy_melee_tick(target,.016,target.position.distance_to(h.position),2.15,"melee")
 check(started and target.get_meta("enemy_melee_active",false) and b.health==hp,"Enemy starts native telegraph without instant damage")
 b._enemy_melee_tick(target,.18,target.position.distance_to(h.position),2.15,"melee")
 check(b.health==hp,"No damage before contact frame")
 b.invulnerability=0.
 b._enemy_melee_tick(target,.20,target.position.distance_to(h.position),2.15,"melee")
 check(b.health<hp and b.enemy_telegraphs_landed>0,"Committed ordinary attack hits real normal player after windup")
 target.set_meta("enemy_melee_active",false);target.rig.release_action();target.poise=0.;target.cooldown=0.;b.invulnerability=0.;b.player_stagger=0.
 b._enemy_melee_tick(target,.016,target.position.distance_to(h.position),2.15,"melee")
 b._enemy_melee_tick(target,.19,target.position.distance_to(h.position),2.15,"melee")
 var before_misses:int=b.enemy_telegraphs_missed
 h.position=target.position+Vector3(0,0,-1.5);hp=b.health
 b._enemy_melee_tick(target,.20,target.position.distance_to(h.position),2.15,"melee")
 check(b.health==hp and b.enemy_telegraphs_missed>before_misses,"Player can sidestep behind committed enemy; no impossible tracking")
 h.position=p;target.set_meta("enemy_melee_active",false);target.rig.release_action();target.poise=0.;target.cooldown=0.
 var t2:Node3D=b.spawn_roster("goblin_scout",p+Vector3(1.4,0.,-1.))
 var t3:Node3D=b.spawn_roster("goblin_scout",p+Vector3(-1.4,0.,-1.))
 b._refresh_active_ai(false)
 for a in [target,t2,t3]:
  a.cooldown=0.;a.poise=0.;a.rig.release_action()
  b._enemy_melee_tick(a,.016,a.position.distance_to(h.position),2.15,"melee")
 check(b._enemy_pressure()<=2 and b._enemy_pressure()>0,"Crowd attack pressure bounded to two simultaneous melee telegraphs")
 b.damage_enemy(target,target.health+100.)
 check(target.dead and target.has_meta("normal_death_remaining") and target.visible,"Normal enemy defeat keeps actual death animation briefly")
 b._normal_corpse_tick(target,1.5)
 check(not target.visible,"Death animation cleanup hides corpse after recovery")
 b.creator_allowed=true;b.invulnerability=0.;hp=b.health;b.hurt(100.,"",front)
 check(b.health==b.max_health,"Private debug still retains safe test mode")
 print("V22_DEFENSE_METRICS landed=",b.enemy_telegraphs_landed," misses=",b.enemy_telegraphs_missed," starts=",b.enemy_telegraphs_started)
 print("V22_DEFENSE_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
