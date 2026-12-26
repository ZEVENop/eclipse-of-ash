extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func wait_frames(n:int):
 for i in range(n):await physics_frame
func check(ok:bool,label:String):
 print(("ULT_PASS " if ok else "ULT_FAIL ")+label)
 if not ok:failures+=1
func run():
 var g=load("res://main.tscn").instantiate()
 root.add_child(g);await wait_frames(4)
 g.start_game(false,false);await wait_frames(4)
 var loc:=Vector3(g.realm.path_x(-88),0,-88)
 g._teleport(loc);await wait_frames(4)
 g.battle.skills_unlocked=true
 g.battle.invulnerability=100
 for cls in ["swordsman","mage","elf","dwarf","monster"]:
  g._select_class(cls);g.battle.mana=100;g.battle.ultimate_cd=0
  var p:Vector3=g.hero.position+Vector3(0,0,-2.0)
  p.y=g.realm.height_at(p.x,p.z)
  g.battle.spawn_at("scout",p,500,1.0)
  var enemy:Node3D=g.battle.enemies[-1]
  var prior:int=g.battle.shots.size()
  var ok:bool=g.battle.ultimate(cls,p)
  check(ok and g.battle.mana==70 and g.battle.ultimate_cd>9.0,cls+" actual ultimate consumes mana and sets cooldown")
  if cls=="swordsman" or cls=="elf":check(g.battle.shots.size()>prior,cls+" actual energy wave / arrow rain launched")
  elif cls=="dwarf":
   check(g.battle.dwarf_slam_wait>0.0,"Dwarf schedules landing strike after jump")
   await wait_frames(50)
   check(enemy.health<500,"Dwarf ground slam applies actual area damage")
  else:check(enemy.health<500,cls+" actual area damage applied")
  check(not g.battle.ultimate(cls,p),cls+" cooldown prevents spam")
 check(g.ui.action_buttons.has("skill3"),"Third skill retained without extra permanent controls")
 print("ULT RESULT "+("PASS" if failures==0 else "FAIL"))
 g.queue_free();await process_frame;quit(failures)
