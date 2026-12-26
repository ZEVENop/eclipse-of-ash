extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("V13_LOOT_PASS " if ok else "V13_LOOT_FAIL ")+msg)
 if not ok:failures+=1
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false)
 var b:Node3D=g.battle;var e:Node3D=g.economy
 b.creator_allowed=false;b.creator_one_hit=false
 var hero_pos:Vector3=Vector3(g.realm.path_x(-95.),g.realm.road_y(-95.),-95.)
 g._teleport(hero_pos)
 for kind in ["scout","dragon","dragon_frost"]:
  var p:Vector3=hero_pos+Vector3(4.5,0,0)
  p.y=g.realm.height_at(p.x,p.z)
  b.spawn_at(kind,p+Vector3.UP*(3.0 if kind.begins_with("dragon") else 0.0),1.,1.0)
  var actor:Node3D=b.enemies[-1];b.damage_enemy(actor,10)
  var d:Dictionary=e.drops[-1]
  var kinds:Dictionary={}
  for part in d.pieces:kinds[part.id]=int(kinds.get(part.id,0))+1
  check(kinds.has("coin") and (kinds.has("goblin_scrap") if kind=="scout" else kinds.has("dragon_heart") and kinds.has("dragon_gem") and kinds.get("dragon_claw",0)>=1),kind+" actual kill produces separate recognizable model nodes")
  if kind!="scout":check(kinds.has("dragon_sword") or kinds.has("dragon_armor"),kind+" actual weapon or armor model")
  check(absf(d.node.position.y-.24-b._floor(actor.position))<.01,kind+" drop origin projected beneath actual defeated body")
  e.update_nearby(.2)
  check(float(d.age)<e.SCATTER_TIME and d.pieces[0].node.position.y>d.pieces[0].target.y,kind+" physical scatter is airborne during short bounce")
  e.update_nearby(.4)
  var grounded:=true
  for part in d.pieces:
   if part.node.position.distance_to(part.target)>.01:grounded=false
  check(grounded,kind+" separate drops settle at grounded offsets")
  var before:int=b.coins
  g._teleport(d.node.position);e.update_nearby(.1)
  check(b.coins>before and e.drops.is_empty(),kind+" real approach collects original coin and material amounts")
  g._teleport(hero_pos)
 check(e.count("goblin_scrap")==1 and e.count("goblin_ear")==1 and e.count("dragon_claw")==6 and e.count("dragon_heart")==4 and e.count("dragon_gem")==2 and e.count("dragon_sword")==1 and e.count("dragon_armor")==1,"all encounter-specific item quantities preserved")
 print("V13_LOOT_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
