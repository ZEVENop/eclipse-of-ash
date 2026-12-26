extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("V13_ROLE_PASS " if ok else "V13_ROLE_FAIL ")+msg)
 if not ok:failures+=1
func clear_shots(b:Node3D):
 for s in b.shots:
  if is_instance_valid(s.node):s.node.queue_free()
 b.shots.clear()
func breath_loss(g:Node3D,b:Node3D,dragon:Node3D,armor:String)->float:
 for x in b.dragon_breaths:
  if is_instance_valid(x.fx):x.fx.queue_free()
 b.dragon_breaths.clear()
 g.economy.equipped_armor=armor;b.health=1000.;b.max_health=1000.;b.armor_level=0;b.guard=false;b.invulnerability=0
 b._emit_dragon_breath(dragon)
 for i in range(25):
  b._update_dragon_breaths(.04);b.invulnerability=maxf(0.,b.invulnerability-.04)
 return 1000.-b.health
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false)
 var b:Node3D=g.battle;b.creator_allowed=false;b.creator_one_hit=false
 var p:=Vector3(g.realm.path_x(100.)+5.,0,100.);p.y=g.realm.height_at(p.x,p.z)
 # Isolate actual role simulation from optional camp spawning; keep real world.
 b.wild_camps.clear()
 var originals:Array=b.enemies.duplicate()
 for a in originals:
  if is_instance_valid(a):a.hide();b.enemies.erase(a)
 g._teleport(p)
 for entry in [["goblin_archer","arrow"],["skeleton_archer","arrow"],["goblin_bomber","bomb"],["fire_slime","fire"],["poison_slime","poison"],["goblin_shaman","shadow_spell"]]:
  var pos:=p+Vector3(0,0,7.0);pos.y=g.realm.height_at(pos.x,pos.z)
  var a:Node3D=b.spawn_roster(entry[0],pos)
  if not is_instance_valid(a):check(false,str(entry[0])+" actual spawn");continue
  a.cooldown=0.;b.update(.1)
  var fired:=false
  for shot in b.shots:
   if not shot.friendly and shot.kind==entry[1] and is_equal_approx(shot.damage,float(a.get_meta("attack_power"))):fired=true
  check(fired,str(entry[0])+" actual distinct ranged projectile, data-driven attack")
  b.enemies.erase(a);a.queue_free();clear_shots(b)
 for id in ["forest_slime","shadow_wolf","horned_minotaur","moss_treant","bone_reaper"]:
  var pos:=p+Vector3(.3,0,1.2);pos.y=g.realm.height_at(pos.x,pos.z)
  var a:Node3D=b.spawn_roster(id,pos)
  b.health=100.;b.max_health=100.;b.invulnerability=0.;b.armor_level=0;a.cooldown=0.
  b.update(.1)
  check(b.health<100. and absf((100.-b.health)-float(a.get_meta("attack_power")))<.1,id+" actual data-driven melee damage")
  b.enemies.erase(a);a.queue_free()
 for a in originals:
  if is_instance_valid(a):b.enemies.append(a)
 var dragon:Node3D
 for a in originals:
  if a.kind=="dragon_onyx":dragon=a;break
 var q:Vector3=dragon.position+Vector3(0,0,12.);q.y=g.realm.height_at(q.x,q.z)
 g._teleport(q)
 var ordinary:=breath_loss(g,b,dragon,"")
 var crystal:=breath_loss(g,b,dragon,"crystal_armor")
 check(ordinary>0. and crystal>0. and absf(crystal/ordinary-.65)<.015,"actual Onyx jaw cone damage reduced 35% by crystal armor")
 print("V13_ROLE_METRIC Onyx fire without=",ordinary," with=",crystal)
 print("V13_ROLE_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
