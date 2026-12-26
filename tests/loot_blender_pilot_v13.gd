extends SceneTree
const Models=preload("res://world/loot_models.gd")
var errors:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("LOOT_PILOT PASS " if ok else "LOOT_PILOT FAIL ")+msg)
 if not ok:errors+=1
func check_mesh(node:Node3D,id:String)->void:
 check(node.get_meta("pilot_asset","")==Models.PILOT_ASSETS[id],"real imported GLB instance "+id)
 var parts:Array[Node]=node.find_children("*","MeshInstance3D",true,false)
 if node is MeshInstance3D:parts.append(node)
 var min_y:=INF;var tris:=0
 for raw in parts:
  var mesh:=raw as MeshInstance3D
  var local:Transform3D=node.global_transform.affine_inverse()*mesh.global_transform
  var bounds:=local*mesh.mesh.get_aabb()
  min_y=minf(min_y,bounds.position.y)
  for i in range(mesh.mesh.get_surface_count()):
   var arrays:Array=mesh.mesh.surface_get_arrays(i)
   if arrays.size()>Mesh.ARRAY_INDEX and arrays[Mesh.ARRAY_INDEX]!=null:
    tris+=int(arrays[Mesh.ARRAY_INDEX].size()/3)
 check(parts.size()>0 and absf(min_y)<.007,"mesh pivot at true ground "+id+" triangles="+str(tris))
func run():
 var models:=Models.new()
 for id in Models.PILOT_ASSETS:
  var n:=models.create(id)
  root.add_child(n);check_mesh(n,id);n.free()
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false)
 var b:Node3D=g.battle;var e:Node3D=g.economy
 b.creator_allowed=false;b.creator_one_hit=false
 var p:=Vector3(g.realm.path_x(-95.),g.realm.road_y(-95.),-95.)
 g._teleport(p)
 var drops={"water_slime":["water_core"],"fire_slime":["fire_core"],"poison_slime":["poison_core"],"goblin_scout":["rusty_dagger"],"goblin_archer":["coin_pouch"],"black_onyx_dragon":["dragon_heart","dragon_scales"]}
 for id in drops:
  var q:=p+Vector3(5,0,0)
  q.y=g.realm.height_at(q.x,q.z)
  var actor:Node3D=b.spawn_roster(id,q)
  if not is_instance_valid(actor):
   check(false,"spawn "+id);continue
  b.damage_enemy(actor,100000.)
  if e.drops.is_empty():
   check(false,"actual kill created no loot "+id);continue
  var d:Dictionary=e.drops[-1]
  var found:Dictionary={}
  e.update_nearby(.6)
  for part in d.pieces:
   if part.id in drops[id]:
    found[part.id]=true
    check_mesh(part.node,part.id)
    check(part.node.position.distance_to(part.target)<.01,"actual drop landed "+part.id)
  for item in drops[id]:check(found.has(item),"kill dropped Blender pilot "+item)
  var prev:int=b.coins
  g._teleport(d.node.position);e.update_nearby(.1)
  check(b.coins>prev and e.drops.is_empty(),"actual proximity pickup "+id)
  for item in drops[id]:check(e.count(item)>0,"real inventory quantity "+item)
  g._teleport(p)
 print("LOOT_PILOT RESULT ",errors)
 g.queue_free();models=null;await process_frame;await process_frame;quit(errors)
