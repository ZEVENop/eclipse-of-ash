extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("V11_PASS " if ok else "V11_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in range(n):await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 g.start_game(false,false);await frames(6)
 g._teleport(Vector3(g.realm.path_x(-90),g.realm.road_y(-90),-90));await frames(5)
 var b=g.battle; b.creator_allowed=false;b.invulnerability=100.0
 g.set_physics_process(false)
 for cls in ["swordsman","mage","elf","dwarf","monster"]:
  g._select_class(cls);b.stamina=0.0;b.mana=0.0
  var hits:=0
  for i in range(100):
   b.cool=0.0;g.ui.action_buttons["strike"].press(-8);g.ui.action_buttons["strike"].release()
   if b.cool>0: hits+=1
  check(hits==100 and b.stamina==0.0 and b.mana==0.0,cls+" 100 actual UI-triggered basic attacks usable at 0 STA/MP, no cost")
  for shot in b.shots:shot.node.queue_free()
  b.shots.clear()
  check(g.ui.action_buttons["flask"].visible and g.ui.action_buttons["ultimate"].visible,cls+" direct Heal and Class Power buttons")
  check(not g.ui.action_buttons["ultimate"].secondary.is_empty(),cls+" power button named by class")
  b.mana=b.max_mana;b.ultimate_cd=0;b.skills_unlocked=false
  b.cool=0
  var pos:Vector3=g.hero.position-Vector3(0,0,2);pos.y=g.realm.height_at(pos.x,pos.z)
  b.spawn_at("scout",pos,500.0,1.0);var enemy:Node3D=b.enemies[-1]
  var prior:int=b.shots.size();var mp:float=b.mana
  var activated:bool=b.ultimate(cls,pos)
  check(activated and is_equal_approx(b.mana,mp-30) and b.ultimate_cd==10,cls+" power available before Riel, costs 30 MP, real cooldown")
  if cls=="swordsman" or cls=="elf":check(b.shots.size()>prior,cls+" real damage projectiles spawned")
  elif cls=="dwarf":
   b.update(.75);check(enemy.health<500,"Dwarf timed impact damages nearby enemy")
  else:check(enemy.health<500,cls+" real area damage")
  check(not b.ultimate(cls,pos),cls+" cooldown blocks repeated power")
  for shot in b.shots:shot.node.queue_free()
  b.shots.clear()
  enemy.dead=true;enemy.hide()
 b.health=20.0;b.flasks=1
 g.ui.action_buttons["flask"].activated.emit()
 check(b.health>60.0 and b.flasks==0,"Actual direct touch button restores HP and consumes flask")
 b.health=20;b.recovery_delay=0;b.stamina=5;b.mana=5;b.update_resources(3.0)
 check(b.health>20 and b.stamina==100 and b.mana>=59,"HP, STA, MP recover at runtime")
 b.update_resources(18.1)
 check(b.flasks>=1,"Consumed field flask replenishes automatically")
 b.health=0;b.update_resources(20);check(b.health==0,"Death does not auto-revive")
 g.ui.refresh(g.campaign,b,"")
 check(g.ui.hp_value.text.begins_with("0/"),"Numeric HP bar updates")
 check(g.ui.health.value==0 and g.ui.stamina.value==100,"Live bars synchronized")
 print("V11_RESULT "+("PASS" if failures==0 else "FAIL")+" failures="+str(failures));g.queue_free();await process_frame;quit(failures)
