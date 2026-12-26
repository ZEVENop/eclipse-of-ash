extends SceneTree
var failures:=0
func _initialize(): call_deferred("run")
func check(ok:bool, msg:String) -> void:
 print(("FIELD19_PASS " if ok else "FIELD19_FAIL ")+msg)
 if not ok: failures+=1
func frames(n:int) -> void:
 for i in n: await physics_frame
func move_to(g:Node3D,x:float,z:float,alt:float=0.0)->void:
 var ground:float=g.realm.height_at(x,z)
 g._teleport(Vector3(x,ground+alt,z),true)
 if alt>0 and is_instance_valid(g.creator_editor) and not g.creator_editor.flying: g.creator_editor.toggle_flight()
 await frames(120)
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 await frames(5)
 g.survival.activate()
 g.start_game(false,false)
 await frames(30)
 var f=g.survival.field
 var target:int=g.survival.total_infected()
 check(target==60,"Existing objective remains 60 districts")
 await move_to(g,-154.0,-95.0)
 print("FIELD19_NEAR ", f.loaded.size(), " field at ",g.hero.position)
 check(f.loaded.size()>=3,"Field encounters spawn outside villages")
 var kinds:Dictionary={}
 var dragon:Node3D
 var wing:Node3D
 var ground_enemy:Node3D
 for a in f.loaded.values():
  if is_instance_valid(a):
   print("FIELD19_ACTOR ",a.get_meta("roster_id","")," ",a.position," vis=",a.visible," active=",g.battle.is_active_enemy(a))
   kinds[a.get_meta("roster_id","")]=true
   if a.has_meta("flight"):dragon=a
   elif a.get_meta("survival_sky",false):wing=a
   elif not is_instance_valid(ground_enemy):ground_enemy=a
 check(kinds.size()>=3,"Distinct authored actors")
 check(g.battle.active_ai.size()<=10,"Shared active cap")
 check(is_instance_valid(dragon) and dragon.visible and dragon.get_meta("flight").airborne,"Actual native flying dragon visible")
 check(is_instance_valid(wing) and wing.visible and wing.position.y>g.realm.height_at(wing.position.x,wing.position.z)+1.1,"Actual winged knight visible and airborne")
 if is_instance_valid(ground_enemy):
  var id:String=ground_enemy.get_meta("survival_id")
  g.battle.damage_enemy(ground_enemy,1e6)
  check(f.defeated.has(id) and g.survival.defeated.size()==0 and g.campaign.survival_kills==0,"Field kills persisted separately; objective unchanged")
  var save:Dictionary=g.survival.save_state()
  g.survival.load_state(save)
  await frames(90)
  check(not f.loaded.has(id) and f.defeated.has(id),"Save-load cannot respawn field kill")
 else:check(false,"Ground enemy exists")
 await move_to(g,-3354.0,-1321.0,30.0)
 print("FIELD19_FAR ",f.loaded.size()," player=",g.hero.position)
 var fly_count:=0
 for a in f.loaded.values():
  if is_instance_valid(a) and a.visible and a.get_meta("survival_sky",false):fly_count+=1
 check(f.loaded.size()>=3,"Distant streamed terrain has ambient encounters")
 check(is_instance_valid(g.creator_editor) and g.creator_editor.flying and fly_count>=1 and g.battle.active_ai.size()<=10,"Sky hover has visible real flyers and capped AI")
 g.queue_free()
 await process_frame
 print("FIELD19_RESULT ",failures)
 quit(failures)
