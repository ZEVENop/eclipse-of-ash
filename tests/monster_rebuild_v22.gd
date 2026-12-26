extends SceneTree
const Roster=preload("res://world/monster_roster_v13.gd")
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 if not ok:
  print("MONSTER_V22_FAIL ",msg)
  failures+=1
func run():
 var candidate_root:=""
 for arg in OS.get_cmdline_user_args():
  if arg.begins_with("--candidate="):candidate_root=arg.trim_prefix("--candidate=")
 var paths:Array=[]
 for r in Roster.all_records():
  # Dragon pass belongs to separate author; candidate includes read-only
  # snapshots, but test actual 46 selected non-dragon assets + survival.
  if int(r.number) in [29,30,31,48]:continue
  paths.append([int(r.number),str(r.id),str(r.authored_model)])
 paths.append([51,"survival_crypt_zombie","res://assets/actors/survival_crypt_zombie.glb"])
 var loaded:=0
 for row in paths:
  var id:String=row[1]
  var path:String=row[2]
  if not candidate_root.is_empty():path=candidate_root.path_join(path.trim_prefix("res://"))
  var doc:=GLTFDocument.new()
  var state:=GLTFState.new()
  var result:=doc.append_from_file(path,state)
  check(result==OK,id+" actual GLB importer")
  if result!=OK:continue
  var actor:=doc.generate_scene(state) as Node3D
  check(is_instance_valid(actor),id+" scene generation")
  if not is_instance_valid(actor):continue
  root.add_child(actor)
  var meshes:Array=actor.find_children("*","MeshInstance3D",true,false)
  var rigs:Array=actor.find_children("*","Skeleton3D",true,false)
  var players:Array=actor.find_children("*","AnimationPlayer",true,false)
  check(not rigs.is_empty() and not players.is_empty() and not meshes.is_empty(),id+" native rig and visible mesh")
  if rigs.is_empty() or players.is_empty() or meshes.is_empty():
   actor.free();continue
  var surfaces:=0
  var tris:=0
  var used_meshes:=0
  for m:MeshInstance3D in meshes:
   if not m.mesh:continue
   used_meshes+=1
   check(is_instance_valid(m.skin),id+" actual skinned drawable "+str(m.name))
   surfaces+=m.mesh.get_surface_count()
   for si in range(m.mesh.get_surface_count()):
    var a:Array=m.mesh.surface_get_arrays(si)
    if a[Mesh.ARRAY_INDEX]!=null:tris+=a[Mesh.ARRAY_INDEX].size()/3
    else:tris+=a[Mesh.ARRAY_VERTEX].size()/3
    check(is_instance_valid(m.mesh.surface_get_material(si)),id+" actual surface material")
  check(tris>0 and tris<=16500 and surfaces<=34,id+" mobile geometry budget")
  var player:AnimationPlayer=players[0]
  var names:=player.get_animation_list()
  var expected:=10 if id=="demon_king" else (6 if int(row[0])<=3 else (5 if int(row[0]) in [6,32,33,34,35,36,37,38,39,40,41,42,43,45,47] else 7))
  if id in ["shadow_dire_wolf","hellhound"]:
   expected=12
   for clip in ["idle","walk","move","run","attack","hit","death"]:check(names.has(clip),id+" canonical state "+clip)
  check(names.size()==expected,id+" preserved clip count")
  for clip in names:
   var len:float=player.get_animation(clip).length
   if len<=0.0:continue
   player.play(clip)
   player.seek(0.0,true)
   for sk:Skeleton3D in rigs:sk.force_update_all_bone_transforms()
   var first:Array=[]
   for sk:Skeleton3D in rigs:
    for bi in range(sk.get_bone_count()):first.append(sk.get_bone_global_pose(bi))
   var moved:=0.0
   for fraction in [.24,.48,.73]:
    player.seek(len*fraction,true)
    for sk:Skeleton3D in rigs:sk.force_update_all_bone_transforms()
    var count:=0
    for sk:Skeleton3D in rigs:
     for bi in range(sk.get_bone_count()):
      var t:Transform3D=sk.get_bone_global_pose(bi)
      check(t.origin.is_finite() and t.basis.x.is_finite() and t.basis.y.is_finite() and t.basis.z.is_finite(),id+" finite animated skin "+str(clip))
      var old:Transform3D=first[count];count+=1
      moved=maxf(moved,t.origin.distance_to(old.origin)+t.basis.get_rotation_quaternion().angle_to(old.basis.get_rotation_quaternion()))
   check(moved>.0001,id+" clip moves original skeleton "+str(clip))
  loaded+=1
  print("MONSTER_V22_PASS ",id," draws=",surfaces," tris=",tris," rigs=",rigs.size()," clips=",names.size())
  player.stop()
  actor.free()
  await process_frame
 print("MONSTER_V22_RESULT loaded=",loaded," failures=",failures)
 quit(failures)
