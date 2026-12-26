extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("V13_WILD_PASS " if ok else "V13_WILD_FAIL ")+msg)
 if not ok:failures+=1
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false)
 var b:Node3D=g.battle
 b.creator_allowed=false;b.creator_one_hit=false
 var original:Dictionary={}
 for a in b.enemies:
  if not a.get_meta("wild_patrol",false):original[a.kind]=int(original.get(a.kind,0))+1
 check(original.get("scout",0)>=3 and original.get("warrior",0)>=2 and original.get("undead",0)>=2 and original.get("dragon",0)==1 and original.get("dragon_frost",0)==1 and original.get("dragon_onyx",0)==1,"required Goblin, Undead quest spawns and all dragons remain real")
 var total_families:Dictionary={}
 for i in range(b.wild_camps.size()-4,b.wild_camps.size()):
  var c:Dictionary=b.wild_camps[i]
  g._teleport(c.position);b._sync_wilderness()
  var distinct:Dictionary={}
  var safe:=false
  if b.wild_active.has(i):
   for a in b.wild_active[i]:
    distinct[a.kind]=a.get_meta("model_source","")
    total_families[a.kind]=true
    if b._safe(a.position):safe=true
  print("V13_WILD_EARLY ",c.position," ",distinct)
  check(distinct.size()>=2 and not safe,"nearby road patrol has multiple actual families outside safe town")
  check(b.wild_active.size()<=2,"local camp count bounded")
  g._teleport(Vector3(0,g.realm.road_y(5),5));b._sync_wilderness()
 check(total_families.has("troll") and total_families.has("fiendling") and total_families.has("skeleton") and total_families.has("iron_guardian") and total_families.has("witch"),"early roads actually contain diverse creatures")
 var remote:=0
 var c:Dictionary=b.wild_camps[remote]
 g._teleport(c.position);b._sync_wilderness()
 var kinds:Dictionary={}
 var real:=true
 for a in b.wild_active.get(remote,[]):
  kinds[a.kind]=true
  if not is_instance_valid(a.visual) or b._safe(a.position):real=false
 check(real and kinds.size()==3,"distant mixed camp creates three physical models")
 var n:int=b.enemies.size()
 g._teleport(Vector3(0,g.realm.road_y(5),5));b._sync_wilderness()
 check(not b.wild_active.has(remote) and b.enemies.size()<n,"far camp despawns actors outside 95m")
 var catalog:Dictionary={}
 for camp in b.wild_camps:
  for kind in b.wilderness_roster(camp):catalog[kind]=true
 print("V13_WILD_IDS ",catalog.keys())
 check(catalog.size()>=10,"regional distribution covers existing creature variety")
 # Fight one real non-goblin early enemy and collect loot via ordinary game path.
 var early:int=b.wild_camps.size()-4;g._teleport(b.wild_camps[early].position);b._sync_wilderness()
 var target:Node3D
 for a in b.wild_active.get(early,[]):
  if a.kind=="troll":target=a;break
 check(is_instance_valid(target),"real troll spawned")
 if is_instance_valid(target):
  check(target.rig.is_skeletal(),"troll uses real rig")
  var before:int=g.economy.count("bone")
  b.damage_enemy(target,target.health+1.0);g._teleport(target.position);g.economy.update_nearby(.5)
  check(target.dead and g.economy.count("bone")>before,"actual non-goblin battle defeat and physical loot pickup")
 print("V13_WILD_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
