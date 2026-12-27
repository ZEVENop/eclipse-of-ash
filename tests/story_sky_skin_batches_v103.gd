extends SceneTree
const Crew=preload("res://world/sky_crew_v19.gd")
const Batch=preload("res://world/skinned_surface_batches_v103.gd")
const Royal=preload("res://world/royal_cavalry_art.gd")
class MockRetro extends Node3D:
 var floaters:Array[Dictionary]=[]
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("SKIN103_PASS " if ok else "SKIN103_FAIL ")+msg)
 if not ok:failures+=1
func eq_value(a:Variant,b:Variant)->bool:
 if a is float:return is_equal_approx(a,float(b))
 if a is Vector3 or a is Vector2 or a is Color:return a.is_equal_approx(b)
 return a==b
func verify_record(rec:Dictionary)->Dictionary:
 var a:ArrayMesh=rec.original;var b:ArrayMesh=rec.merged
 var old_surfaces:Array=a.get("_surfaces");var new_surfaces:Array=b.get("_surfaces")
 var channels:=0;var lod_levels:=0;var errors:=0;var triangles:=0;var max_normal_tangent_delta:float=0.
 for i in range(rec.groups.size()):
  var group:Dictionary=rec.groups[i]
  var out:Array=b.surface_get_arrays(i)
  var full:=PackedInt32Array();var offset:=0
  var parts:Array[Dictionary]=[];var thresholds:Array[float]=[]
  var cursor:Array[int]=[];cursor.resize(Mesh.ARRAY_MAX);cursor.fill(0)
  for idx:int in group.parts:
   var raw:Array=a.surface_get_arrays(idx)
   for k in range(Mesh.ARRAY_INDEX):
    if raw[k]==null or raw[k].is_empty():continue
    if out[k]==null or cursor[k]+raw[k].size()>out[k].size():errors+=1;continue
    for j in range(raw[k].size()):
     if k==Mesh.ARRAY_NORMAL or k==Mesh.ARRAY_TANGENT:
      var delta:float=raw[k][j].distance_to(out[k][cursor[k]+j]) if raw[k][j] is Vector3 else absf(float(raw[k][j])-float(out[k][cursor[k]+j]))
      max_normal_tangent_delta=maxf(max_normal_tangent_delta,delta)
      if delta>.00025:errors+=1
     elif not eq_value(raw[k][j],out[k][cursor[k]+j]):errors+=1
     channels+=1
    cursor[k]+=raw[k].size()
   for v in raw[Mesh.ARRAY_INDEX]:full.append(v+offset)
   var lod:Dictionary=Batch._lod_arrays(old_surfaces[idx],raw[Mesh.ARRAY_VERTEX].size())
   parts.append({"raw":raw,"lod":lod,"offset":offset})
   for level in lod:
    if not thresholds.has(float(level)):thresholds.append(float(level))
   offset+=raw[Mesh.ARRAY_VERTEX].size()
  if full!=out[Mesh.ARRAY_INDEX]:errors+=1
  triangles+=full.size()/3
  var new_lods:Dictionary=Batch._lod_arrays(new_surfaces[i],offset)
  if new_lods.size()!=thresholds.size():errors+=1
  for level in thresholds:
   var expected:=PackedInt32Array()
   for part in parts:
    var best:float=-INF;var selected:PackedInt32Array=part.raw[Mesh.ARRAY_INDEX]
    for d in part.lod:
     if float(d)<=level and float(d)>best:best=float(d);selected=part.lod[d]
    for val in selected:expected.append(val+part.offset)
   if not new_lods.has(level) or expected!=new_lods[level]:errors+=1
   lod_levels+=1
 return {"channels":channels,"lods":lod_levels,"errors":errors,"triangles":triangles,"max_normal_tangent_delta":max_normal_tangent_delta}
func run():
 var world:=MockRetro.new();root.add_child(world)
 for p in [Vector3(0,70,0),Vector3(65,70,0),Vector3(220,70,0)]:
  var castle:=Node3D.new();world.add_child(castle);castle.position=p;world.floaters.append({"node":castle})
 var crew:=Crew.new();world.add_child(crew);crew.build(world);crew.set_process(false)
 var viewer:=Vector3(0,55,15);var player:=Vector3(0,0,22)
 for i in range(10):crew.update_crew(.31,viewer,player)
 check(crew.get_child_count()==6,"All six authored flying residents retained")
 var count:=0;var saved:=0;var channels:=0;var lods:=0;var errors:=0;var triangles:=0;var max_delta:float=0.;var bones:Array[int]=[]
 var records:Array=[]
 for a in crew.get_children():
  bones.append(a.rig.skeleton.get_bone_count())
  for rec in a.get_meta("ambient_skin_batches",[]):
   count+=1;saved+=int(rec.saved);records.append(rec)
   var proof:Dictionary=verify_record(rec)
   channels+=proof.channels;lods+=proof.lods;errors+=proof.errors;triangles+=proof.triangles;max_delta=maxf(max_delta,proof.max_normal_tangent_delta)
   print("SKIN103_RECORD ",a.name," ",rec.original.get_surface_count()," -> ",rec.merged.get_surface_count()," proof ",proof)
 print("SKIN103_METRIC meshes ",count," saved draws ",saved," channels ",channels," LOD levels ",lods," errors ",errors," triangles ",triangles," max normal/tangent requantization ",max_delta)
 check(count>=4 and saved>=8,"Actual resident repeated material surface draws removed")
 check(errors==0 and channels>100000 and lods>20,"Exact positions, UV, skin and each union LOD index list; bounded native normal/tangent requantization")
 # A real winged guard plays before batching and has a cached material
 # tier. Repeated swaps with active LOD must rebuild the surface list,
 # not retain stale indices or promote reduced maps to authored maps.
 for a in crew.get_children():a.rig.apply_actor_material_lod("low",70.)
 crew.set_material_batching(false)
 var material_layout_ok:=true
 for a in crew.get_children():
  a.rig.apply_actor_material_lod("medium",55.)
  for entry in a.rig._dragon_surface_materials:
   if entry.surface>=entry.mesh.mesh.get_surface_count():material_layout_ok=false
  a.rig.apply_actor_material_lod("high",0.)
 check(material_layout_ok,"Original material LOD indices valid after unbatching active distant actors")
 var same:=true
 for rec in records:same=same and rec.node.mesh==rec.original
 check(same,"A/B disabled restores every original mesh resource")
 crew.set_material_batching(true)
 for a in crew.get_children():
  a.rig.apply_actor_material_lod("low",70.)
  for entry in a.rig._dragon_surface_materials:
   if entry.surface>=entry.mesh.mesh.get_surface_count():material_layout_ok=false
  a.rig.apply_actor_material_lod("high",0.)
  for rec in a.get_meta("ambient_skin_batches",[]):
   for i in rec.materials.size():
    if not Batch.same_material(rec.node.get_active_material(i),rec.materials[i]):material_layout_ok=false
 check(material_layout_ok,"Batched material LOD indices and restored full-detail overrides exact")
 same=true
 for rec in records:same=same and rec.node.mesh==rec.merged
 check(same,"A/B enabled restores derived mesh without changing original")
 var guard:Node3D=crew.crews[0].actors[2]
 var start:Vector3=guard.position
 for i in range(60):crew.update_crew(.1,viewer,player)
 check(guard.position.distance_to(start)>2. and guard.get_meta("authored_sky_flight",false),"Original airborne winged Knight rig and moving patrol retained")
 for i in range(crew.get_child_count()):
  if crew.get_child(i).rig.skeleton.get_bone_count()!=bones[i]:same=false
 check(same,"Every resident original bone count retained through batching")
 world.queue_free();await process_frame
 # Actual palace rigs, spawned by the same native builder used near the
 # training yard. No replacement horse or rider asset is used.
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g)
 for i in range(5):await physics_frame
 var palace:Node3D=g.palace
 palace.set_process(false)
 for i in range(24):
  if palace.cavalry.size()>=3:break
  palace._spawn_training_member()
 check(palace.cavalry.size()==3,"Actual palace still has three mounted trainees")
 var tack_saved:=0;var tack_errors:=0;var tack_records:=0;var tack_delta:float=0.
 for rec in palace.cavalry:
  var horse:Node3D=rec.horse;var rider:Node3D=rec.rider
  var data:Dictionary=horse.get_meta(Royal.META,{})
  var tack:Array=data.get("tack_batches",[])
  print("SKIN103_TACK_DETAIL ",tack.size()," bones ",horse.rig.skeleton.get_bone_count()," rider ",rider.rig.is_skeletal()," seat ",data.seat_ok," binds ",tack[0].node.skin.get_bind_count() if not tack.is_empty() else 0)
  check(tack.size()==3 and tack[0].node.skin.get_bind_count()==50 and rider.rig.is_skeletal() and data.seat_ok,"Original cavalry saddle, chamfron, reins, 50-bind horse and mounted rider")
  for entry in tack:
   var proof:Dictionary=verify_record(entry)
   tack_saved+=int(entry.saved);tack_errors+=proof.errors;tack_records+=1;tack_delta=maxf(tack_delta,proof.max_normal_tangent_delta)
  var body_before:Mesh=data.body.mesh
  Royal.set_tack_batching(horse,false)
  for entry in tack:
   if entry.node.mesh!=entry.original:tack_errors+=1
  Royal.set_tack_batching(horse,true)
  for entry in tack:
   if entry.node.mesh!=entry.merged:tack_errors+=1
  if data.body.mesh!=body_before:tack_errors+=1
  Royal.align_rider(horse,rider)
 print("SKIN103_CAVALRY meshes ",tack_records," saved draws ",tack_saved," errors ",tack_errors," max normal/tangent ",tack_delta)
 check(tack_records==9 and tack_saved==93 and tack_errors==0,"Actual three cavalry horses save 93 tack surfaces with exact vertices, weights and LODs")
 print("SKIN103_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
