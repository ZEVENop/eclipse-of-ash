extends SceneTree
const Roster=preload("res://world/monster_roster_v13.gd")
const Economy=preload("res://world/loot_economy.gd")
const Models=preload("res://world/loot_models.gd")
var fails:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("LOOT50 PASS " if ok else "LOOT50 FAIL ")+msg)
 if not ok:fails+=1
func run():
 var tables:Dictionary=Economy.RosterLoot.TABLES
 var signatures:Dictionary={}
 var all_items:Dictionary={}
 for r in Roster.all_records():
  if not tables.has(r.id):
   check(false,"table missing "+str(r.id));continue
  var table:Array=tables[r.id]
  var combination:String=JSON.stringify(table[1], "", true)
  check(not signatures.has(combination),"unique "+r.id)
  signatures[combination]=true
  for id in table[1]:
   all_items[id]=true
   if not Economy.ITEMS.has(id) or int(table[1][id])<=0:check(false,"invalid inventory item "+str(id))
 check(signatures.size()==50 and tables.size()==50,"all roster tables defined")
 check(tables.golden_slime[0]>=500 and tables.golden_slime[1].has("golden_gem"),"gold hoard")
 check(tables.demon_king[1].has("legendary_relic") and tables.demon_king[1].has("demon_king_crown"),"legendary ruler")
 var models:=Models.new()
 for id in all_items:
  var mesh:=models.create(id)
  if mesh.get_child_count()==0:check(false,"model missing "+str(id))
  mesh.free()
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false)
 var b:Node3D=g.battle;var e:Node3D=g.economy
 b.creator_allowed=false;b.creator_one_hit=false
 var p:=Vector3(g.realm.path_x(-95.),g.realm.road_y(-95.),-95.)
 g._teleport(p);b.coins=0
 for id in ["golden_slime","goblin_scout","black_onyx_dragon","demon_king"]:
  var q:=p+Vector3(5,0,0)
  if id=="demon_king":
   g._activate_demon_realm()
   p=g.demon_realm.boss_point()
   q=p+Vector3(3,0,0)
   q.y=g.demon_realm.height_at(q.x,q.z)
   g._teleport(p)
  else:q.y=g.realm.height_at(q.x,q.z)
  var actor:Node3D=b.spawn_roster(id,q)
  if not is_instance_valid(actor):
   check(false,"cannot spawn "+id);continue
  b.damage_enemy(actor,100000.)
  # multi-phase king must be defeated through all phases
  for i in range(5):
   if is_instance_valid(actor) and actor.health>0 and not actor.is_queued_for_deletion():b.damage_enemy(actor,100000.)
  if e.drops.is_empty():
   check(false,"no actual spoils "+id);continue
  var d:Dictionary=e.drops[-1]
  check(int(d.coins)==int(tables[id][0]) and d.items==tables[id][1],"kill emits roster spoils "+id)
  e.update_nearby(.6)
  var settled:=true
  for part in d.pieces:
   if part.node.position.distance_to(part.target)>.02:settled=false
  check(settled,"scatter grounds "+id)
  if id=="demon_king":
   var loot_save:Dictionary=e.save_state()
   g._leave_demon_realm()
   e.load_state(loot_save)
   d=e.drops[-1]
   var floor_ok:=true
   for part in d.pieces:
    if absf(d.node.position.y+part.target.y-g.demon_realm.height_at(d.node.position.x,d.node.position.z)-.025)>.01:floor_ok=false
   check(floor_ok,"saved demon drop grounded while realm inactive")
   g._activate_demon_realm(p)
   e.update_nearby(.6)
  var old:int=b.coins
  g._teleport(d.node.position);e.update_nearby(.1)
  check(b.coins==old+int(tables[id][0]),"actual approach credits currency "+id)
  for item in tables[id][1]:
   if e.count(item)<int(tables[id][1][item]):check(false,"missing recovered item "+item)
  g._teleport(p)
 e._add("goblin_scrap",3)
 check(e.craft("iron_sword").begins_with("Crafted") and e.count("iron_sword")==1,"forging retained")
 var gold:int=b.coins
 check(e.sell("golden_gem").begins_with("Sold") and b.coins>gold,"new item sale")
 var base_armor:int=b.armor_level
 for gear in ["silver_armor","gold_armor","crystal_armor"]:
  for mat in Economy.RECIPES[gear]:e._add(mat,Economy.RECIPES[gear][mat])
  check(e.craft(gear).begins_with("Crafted"),"craft "+gear)
  check(e.use_item(gear).ends_with("equipped."),"equip "+gear)
  check(e.equipped_armor==gear and e._armor_originals.size()>0,"actual visible armor surface changes "+gear)
  check(b.armor_level==base_armor+Economy.GEAR_BONUS[gear],"single armor bonus "+gear)
 check(e.count("silver_armor")==1 and e.count("gold_armor")==1,"switch returns old armor to bag")
 for cls in ["mage","elf","dwarf","monster","swordsman"]:
  g._select_class(cls);e.refresh_equipped_armor()
  check(e._armor_originals.size()>0,"class model retains armor appearance "+cls)
 check(is_equal_approx(e.damage_multiplier("dragon_fire"),.65) and e.damage_multiplier("melee")==1.0,"crystal armor fire resistance only")
 var base_weapon:int=b.weapon_level
 check(e.use_item("crystal_sword").ends_with("equipped."),"rare crystal sword equip")
 check(e.equipped_weapon=="crystal_sword" and e._weapon_originals.size()>0 and b.weapon_level==base_weapon+4,"visible crystal sword material and attack bonus")
 var saved:Dictionary=e.save_state();e.load_state(saved)
 check(e.equipped_weapon=="crystal_sword" and b.weapon_level==base_weapon+4,"weapon slot persisted")
 check(e.equipped_armor=="crystal_armor" and b.armor_level==base_armor+4,"equipped armor saved without duplicated stats")
 check(e.count("demon_king_crown")==1 and e.count("iron_sword")==1,"new and old inventory reload")
 print("LOOT50 RESULT ",fails)
 g.queue_free();models=null;await process_frame;await process_frame;await process_frame;quit(fails)
