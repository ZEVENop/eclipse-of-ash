extends SceneTree
const Models=preload("res://world/loot_models.gd")
const Economy=preload("res://world/loot_economy.gd")
const Roster=preload("res://world/monster_roster_v13.gd")
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("ROSTER_LOOT_PASS " if ok else "ROSTER_LOOT_FAIL ")+msg)
 if not ok:failures+=1
func mesh_check(node:Node3D,id:String):
 var path:String=Models.ROSTER_ASSETS[id]
 check(node.get_meta("roster_asset","")==path and node.get_meta("authored_asset","")==path,"actual Blender GLB "+id)
 var nodes:Array[Node]=node.find_children("*","MeshInstance3D",true,false)
 if node is MeshInstance3D:nodes.append(node)
 var tris:=0;var min_y:=INF
 for raw in nodes:
  var mesh:=raw as MeshInstance3D
  var local:Transform3D=node.global_transform.affine_inverse()*mesh.global_transform
  min_y=minf(min_y,(local*mesh.mesh.get_aabb()).position.y)
  for i in range(mesh.mesh.get_surface_count()):
   var a:Array=mesh.mesh.surface_get_arrays(i)
   if a.size()>Mesh.ARRAY_INDEX and a[Mesh.ARRAY_INDEX]!=null:tris+=int(a[Mesh.ARRAY_INDEX].size()/3)
 check(nodes.size()>0 and tris>100 and tris<6000 and absf(min_y)<.012,"mobile mesh and ground pivot "+id+" tris="+str(tris))
func run():
 var models:=Models.new()
 var pending:Dictionary={}
 for id in Models.ROSTER_ASSETS:
  check(ResourceLoader.exists(Models.ROSTER_ASSETS[id]),"pre-imported PackedScene "+id)
  check(Economy.ITEMS.has(id),"registered item "+id)
  var n:=models.create(id);root.add_child(n);mesh_check(n,id);n.free()
  if id!="demon_king_crown":pending[id]=true
 check(pending.size()==12,"all 12 new authored loot types")
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false)
 var b:Node3D=g.battle;var e:Node3D=g.economy
 b.creator_allowed=false;b.creator_one_hit=false
 var p:=Vector3(g.realm.path_x(-95.),g.realm.road_y(-95.),-95.)
 g._teleport(p)
 var tables:Dictionary=Economy.RosterLoot.TABLES
 # Select real monsters covering the most not-yet-verified physical items;
 # IDs may evolve, but this test never mocks kills or inserts loot directly.
 for realm_name in ["main","demon"]:
  if realm_name=="demon":
   g._activate_demon_realm()
   p=g.demon_realm.boss_point();g._teleport(p)
  var tried:Dictionary={}
  for step in range(12):
   var best:Dictionary={};var max_items:=0
   for r in Roster.all_records():
    if r.realm!=realm_name or tried.has(r.id) or not tables.has(r.id):continue
    if realm_name=="main" and r.biome in ["survival","witch_citadel"]:continue
    var score:=0
    for item in tables[r.id][1]:
     if pending.has(item):score+=1
    if score>max_items:best=r;max_items=score
   if best.is_empty():break
   tried[best.id]=true
   var q:=p+Vector3(4.5,0,0)
   q.y=g.demon_realm.height_at(q.x,q.z) if realm_name=="demon" else g.realm.height_at(q.x,q.z)
   var actor:Node3D=b.spawn_roster(best.id,q)
   if not is_instance_valid(actor):
    check(false,"real encounter spawn "+str(best.id));continue
   for attempt in range(5):
    if not is_instance_valid(actor) or actor.dead or actor.is_queued_for_deletion():break
    b.damage_enemy(actor,100000.)
   if e.drops.is_empty():
    check(false,"real kill generated spoils "+str(best.id));continue
   var d:Dictionary=e.drops[-1]
   e.update_nearby(.6)
   var recovered:Dictionary={}
   for part in d.pieces:
    if pending.has(part.id):
     mesh_check(part.node,part.id)
     check(part.node.position.distance_to(part.target)<.01,"landed physical piece "+str(part.id))
     recovered[part.id]=e.count(part.id)
   var before:int=b.coins
   var coins:int=d.coins;var loot:Dictionary=d.items.duplicate()
   g._teleport(d.node.position);e.update_nearby(.1)
   check(b.coins==before+coins,"actual proximity coin pickup "+str(best.id))
   for id in recovered:
    check(e.count(id)==int(recovered[id])+int(loot[id]),"actual landed item collected "+str(id))
    pending.erase(id)
   g._teleport(p)
 check(pending.is_empty(),"all 12 authored item types dropped and collected via real roster kills: remaining "+str(pending.keys()))
 # The prior Demon King Crown identifier must remain valid in old saves.
 e._add("demon_king_crown",1)
 var saved:Dictionary=e.save_state();e.load_state(saved)
 check(e.count("demon_king_crown")==1 and e.count("eclipse_crown")>=1,"legacy and canonical crown IDs preserve inventory saves")
 print("ROSTER_LOOT_RESULT ",failures)
 g.queue_free();models=null;await process_frame;await process_frame;quit(failures)
