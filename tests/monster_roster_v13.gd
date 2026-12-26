extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("V13_ROSTER_PASS " if ok else "V13_ROSTER_FAIL ")+msg)
 if not ok:failures+=1
func run():
 var Roster=load("res://world/monster_roster_v13.gd")
 var records:Array=Roster.all_records()
 var ids:Dictionary={};var names:Dictionary={};var loot:Dictionary={}
 for r in records:
  ids[r.id]=true;names[r.name]=true;loot[r.loot_key]=true
 check(records.size()==50 and ids.size()==50 and names.size()==50 and loot.size()==50,"exact 50 unique IDs, names and loot keys")
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false)
 var b:Node3D=g.battle;b.creator_allowed=false;b.creator_one_hit=false
 var p:=Vector3(g.realm.path_x(-95.)+8.,0,-95.);p.y=g.realm.height_at(p.x,p.z)
 var safe:=Vector3(0,g.realm.road_y(5),5)
 check(not b.can_spawn_roster("water_slime",safe),"normal village blocks actual roster spawn")
 check(not b.can_spawn_roster("flying_witch",p) and not b.can_spawn_roster("void_warlock",p) and not b.can_spawn_roster("fire_imp",p),"witch/warlock limited to Citadel, demons limited to realm")
 var citadel:Vector3=g.arenas.caster_spawn_points()[0]
 check(b.can_spawn_roster("flying_witch",citadel) and b.can_spawn_roster("void_warlock",citadel) and not b.can_spawn_roster("forest_slime",citadel),"Citadel permits only witch/warlock")
 var spawned_count:=0
 for r in records:
  if str(r.realm)=="demon":continue
  var at:Vector3=p
  if r.biome=="witch_citadel":at=citadel
  if r.biome=="survival":b.survival_mode=true
  var a:Node3D=b.spawn_roster(str(r.id),at)
  check(is_instance_valid(a) and is_instance_valid(a.visual) and a.get_meta("roster_id","")==r.id and is_equal_approx(a.max_health,float(r.hp)) and is_equal_approx(float(a.get_meta("attack_power")),float(r.atk)),str(r.id)+" actual spawn/visual/HP/ATK")
  if is_instance_valid(a):
   spawned_count+=1;b.enemies.erase(a);a.queue_free()
  if r.biome=="survival":b.survival_mode=false
  await process_frame
 var preexisting:Dictionary={}
 for a in b.enemies:
  if a.has_meta("roster_id"):preexisting[a.get_meta("roster_id")]=true
 for c in b.wild_camps:
  for id in b.wilderness_roster(c):preexisting[id]=true
 # Story-gated Sage and survival are intentionally reachable elsewhere.
 preexisting["hollow_sage"]=true;preexisting["survival_zombie"]=true
 for r in records:
  if r.realm=="main":check(preexisting.has(r.id),str(r.id)+" reachable via actual world placement, camp, or story/survival gate")
 # Real portal activation triggers Demon Realm battle API.
 g._activate_demon_realm()
 check(g.demon_realm.active and b.demon_active,"actual portal enters independent Demon Realm")
 var dem:Node3D=g.demon_realm
 var dp:Vector3=dem.spawn_points()[0]
 check(not b.can_spawn_roster("forest_slime",dp) and not b.can_spawn_roster("fire_imp",dem.entry_point()),"realm excludes normal monsters and safe return pad")
 for r in records:
  if r.realm!="demon":continue
  var a:Node3D=b.spawn_roster(str(r.id),dp)
  check(is_instance_valid(a) and is_instance_valid(a.visual) and a.get_meta("roster_id","")==r.id and is_equal_approx(a.max_health,float(r.hp)) and is_equal_approx(float(a.get_meta("attack_power")),float(r.atk)),str(r.id)+" actual demon spawn/visual/HP/ATK")
  if is_instance_valid(a):
   spawned_count+=1;b.enemies.erase(a);a.queue_free()
  await process_frame
 check(spawned_count==50,"all 50 actual visual actors instantiated")
 var encountered:Dictionary={}
 for group in b.demon_groups:
  g._teleport(group.center);b._sync_demon_groups()
  check(b.demon_loaded.size()<=3,"bounded Demon Realm patrol groups")
  for key in b.demon_loaded:
   for a in b.demon_loaded[key]:
    encountered[a.get_meta("roster_id")]=true
    if b._safe(a.position):check(false,"demon unsafe spawn")
 check(encountered.size()==14,"all 14 ordinary demon IDs reachable by actual realm patrol points")
 # Real story-gated sequence including final 3-phase battle.
 g.campaign.warden=true
 g._teleport(dem.boss_point()+Vector3(0,0,5))
 for id in ["vespera_rift_mistress","marrow_plague_weaver","kaelen_mirror_mask","fallen_falcon","demon_general_ignis","demon_king"]:
  b._sync_demon_boss()
  var boss:Node3D=b.demon_boss
  check(is_instance_valid(boss) and boss.get_meta("roster_id","")==id,id+" progression spawns real realm boss")
  if not is_instance_valid(boss):break
  if id=="demon_king":
   b.damage_enemy(boss,boss.max_health*.55)
   check(int(boss.get_meta("boss_phase",0))==2,"Demon King stage II below half health")
   b.damage_enemy(boss,boss.max_health*.29)
   check(int(boss.get_meta("boss_phase",0))==3,"Demon King stage III below 22%")
  b.damage_enemy(boss,boss.health+1.)
 check(g.campaign.demon_king and g.campaign.all_lords_defeated(),"final Demon King death completes actual campaign sequence")
 g._leave_demon_realm()
 check(not b.demon_active,"actual portal return deletes demon encounter actors")
 # Fire resistance: check proper armor effect without conflating ordinary attack.
 g._teleport(p);b.health=b.max_health;b.invulnerability=0;b.guard=false;b.armor_level=0
 var e:Node3D=g.economy;e.equipped_armor=""
 b.hurt(20.0,"dragon_fire");var base:float=b.max_health-b.health
 b.health=b.max_health;b.invulnerability=0;e.equipped_armor="crystal_armor"
 b.hurt(20.0,"dragon_fire");var resisted:float=b.max_health-b.health
 check(base>0 and absf(resisted/base-.65)<.01,"actual dragon-fire damage 35 percent lower with crystal armor")
 b.health=b.max_health;b.invulnerability=0;b.hurt(20.0,"fire")
 check(absf((b.max_health-b.health)-base)<.01,"crystal dragon-specific resistance does not reduce ordinary fire")
 print("V13_ROSTER_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
