extends SceneTree
const Models=preload("res://world/loot_models.gd")
const SOURCE:="res://assets/loot/pilot_obsidian_scale.glb"
const EXPECTED_SHA:="9f9b1f967b1ad950dbf3ae025efa02ad9557d0e3f0fbd611baebcb541baba584"
var fails:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("TEARDROP_PASS " if ok else "TEARDROP_FAIL ")+msg)
 if not ok:fails+=1
func count_and_pivot(node:Node3D)->void:
 var parts:Array[Node]=node.find_children("*","MeshInstance3D",true,false)
 if node is MeshInstance3D:parts.append(node)
 var tris:=0;var min_y:=INF
 for item in parts:
  var m:=item as MeshInstance3D
  var local:Transform3D=node.global_transform.affine_inverse()*m.global_transform
  min_y=minf(min_y,(local*m.mesh.get_aabb()).position.y)
  for i in range(m.mesh.get_surface_count()):
   var arrays:Array=m.mesh.surface_get_arrays(i)
   if arrays.size()>Mesh.ARRAY_INDEX and arrays[Mesh.ARRAY_INDEX]!=null:tris+=int(arrays[Mesh.ARRAY_INDEX].size()/3)
 check(node.get_meta("pilot_asset","")==SOURCE and tris==1958,"new teardrop GLB instance, triangles "+str(tris))
 check(absf(min_y)<.007,"ground-centered pivot "+str(min_y))
func run():
 check(FileAccess.get_sha256(SOURCE)==EXPECTED_SHA,"approved target GLB checksum")
 check(ResourceLoader.exists(SOURCE),"pre-imported resource exists")
 var model:=Models.new();var n:=model.create("dragon_scales");root.add_child(n);count_and_pivot(n);n.free()
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false)
 var b:Node3D=g.battle;var e:Node3D=g.economy
 b.creator_allowed=false;b.creator_one_hit=false
 var p:=Vector3(g.realm.path_x(-95.),g.realm.road_y(-95.),-95.)
 g._teleport(p);var q:=p+Vector3(5,0,0);q.y=g.realm.height_at(q.x,q.z)
 var a:Node3D=b.spawn_roster("black_onyx_dragon",q)
 if not is_instance_valid(a):
  check(false,"dragon spawn");quit(fails);return
 b.damage_enemy(a,100000.)
 if e.drops.is_empty():
  check(false,"dragon kill created actual physical spoils");quit(fails);return
 var d:Dictionary=e.drops[-1];e.update_nearby(.6);var verified:=false
 for part in d.pieces:
  if part.id=="dragon_scales":
   verified=true;count_and_pivot(part.node)
   check(part.node.position.distance_to(part.target)<.01,"actual teardrop scale scatter grounded")
 check(verified,"actual Black Onyx kill dropped teardrop scales")
 var before:int=e.count("dragon_scales")
 var expected:int=d.items.get("dragon_scales",0)
 g._teleport(d.node.position);e.update_nearby(.1)
 check(expected>0 and e.count("dragon_scales")==before+expected and e.drops.is_empty(),"actual pickup preserved dragon scale inventory quantity")
 print("TEARDROP_RESULT ",fails);g.queue_free();model=null;await process_frame;await process_frame;quit(fails)
