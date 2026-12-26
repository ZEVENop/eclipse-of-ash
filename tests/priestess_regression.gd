extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,title:String):
 print(("PRIESTESS_PASS " if ok else "PRIESTESS_FAIL ")+title)
 if not ok:failures+=1
func frames(n:int):
 for i in range(n):await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 await frames(5)
 g.start_game(false,false)
 await frames(8)
 var z:float=-88.0
 g._teleport(Vector3(g.realm.path_x(z),g.realm.road_y(z),z))
 await frames(10)
 for enemy in g.battle.enemies:enemy.dead=true;enemy.hide()
 g.battle.creator_allowed=false
 g.battle.creator_one_hit=false
 g.battle.invulnerability=0
 g.battle.health=100.0
 g.battle.hurt(55.0,"shadow_spell")
 check(g.battle.health<60.0 and g.battle.curse_time>0.0,"Normal hostile shadow spell deals damage and applies actual curse")
 var initial:float=g.battle.health
 var party=g.companions
 party.summon(4)
 await frames(6)
 var names:Array=[]
 var models:Array=[]
 for m in party.members:names.append(m.data.name);models.append(m.data.model)
 check(party.active_count()==4 and models.size()==4 and models[0]!=models[1] and models[0]!=models[2] and models[0]!=models[3],"All four party members use different named models")
 var healer:Dictionary={}
 for m in party.members:
  if m.data.role=="healer":healer=m
 check(not healer.is_empty(),"Dedicated Priestess role is summoned")
 if healer.is_empty():quit(1);return
 var actor:Node3D=healer.actor
 check(is_instance_valid(actor.visual.find_child("RielHolyStaff",true,false)) and is_instance_valid(actor.visual.find_child("PriestessCrown",true,false)) and not is_instance_valid(actor.visual.find_child("Sword",true,false)),"Priestess holds actual staff, crown, no drawn sword")
 for i in range(360):
  await physics_frame
  if g.battle.health>initial+20.0 and g.battle.curse_time<=0.0:break
 print("HEAL_OBS ",initial," -> ",g.battle.health," curse ",g.battle.curse_time," cooldown ",healer.cooldown," distance ",healer.body.global_position.distance_to(g.hero.position))
 check(g.battle.health>initial+20.0 and g.battle.curse_time<=0.0,"Priestess auto-heals player and cleanses real status")
 check(healer.cooldown>0.0 or g.battle.health==100.0,"Support cooldown enforced")
 g.queue_free()
 await process_frame
 print("PRIESTESS_RESULT ",failures)
 quit(failures)
