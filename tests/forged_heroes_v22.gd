extends SceneTree
var fails:=0
func check(ok:bool,msg:String):
 print(("FORGED_GODOT_PASS " if ok else "FORGED_GODOT_FAIL ")+msg)
 if not ok:fails+=1
func sk(n:Node3D)->Skeleton3D:return n.find_children("*","Skeleton3D",true,false)[0]
func anim(n:Node3D)->AnimationPlayer:return n.find_children("*","AnimationPlayer",true,false)[0]
func find_clip(p:AnimationPlayer,ending:String)->String:
 for a in p.get_animation_list():
  if a.to_lower().ends_with(ending.to_lower()):return a
 return ""
func pose_mesh(m:MeshInstance3D,s:Skeleton3D)->PackedVector3Array:
 var out:=PackedVector3Array()
 for i in m.mesh.get_surface_count():
  var a:Array=m.mesh.surface_get_arrays(i)
  var pp:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
  var ji:PackedInt32Array=a[Mesh.ARRAY_BONES];var w:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
  for v in range(pp.size()):
   var p:=Vector3.ZERO
   for k in range(4):
    if w[v*4+k]<=.00001:continue
    var q:int=ji[v*4+k];var bn:int=m.skin.get_bind_bone(q)
    if bn<0:bn=s.find_bone(str(m.skin.get_bind_name(q)))
    p+=(s.get_bone_global_pose(bn)*m.skin.get_bind_pose(q)*pp[v])*w[v*4+k]
   out.append(s.global_transform*p)
 return out
func extent(v:PackedVector3Array)->AABB:
 var box:=AABB(v[0],Vector3.ZERO)
 for p in v:box=box.expand(p)
 return box
func _initialize():call_deferred("run")
func run():
 for tag in ["hero_rigged","dwarf"]:
  var old:Node3D=load("res://assets/actors/"+tag+".glb").instantiate()
  var new:Node3D=load("res://assets/actors/player_v22/"+tag+".glb").instantiate()
  var preview:Node3D=load("res://assets/actors/player_v22/previews/"+tag+".glb").instantiate()
  root.add_child(old);root.add_child(new);root.add_child(preview)
  var a:=sk(old);var b:=sk(new)
  var rests:=a.get_bone_count()==b.get_bone_count()
  for i in a.get_bone_count():
   rests=rests and a.get_bone_name(i)==b.get_bone_name(i) and a.get_bone_rest(i).is_equal_approx(b.get_bone_rest(i))
  check(rests,tag+" exact imported hierarchy and "+str(b.get_bone_count())+" bone rest transforms")
  check(anim(old).get_animation_list()==anim(new).get_animation_list() and anim(new).get_animation_list().size()>=26,tag+" all 26 gameplay actions present")
  var idle:=find_clip(anim(new),"idle_neutral")
  var attack:=find_clip(anim(new),"sword_slash")
  check(not idle.is_empty() and not attack.is_empty(),tag+" native idle and attack clips found")
  anim(new).play(idle);anim(new).seek(.25,true);b.force_update_all_bone_transforms()
  var body:=new.find_child("ForgedHeroBody",true,false) as MeshInstance3D
  var weapon_name:="Sword" if tag=="hero_rigged" else "StoneforgeWarhammer"
  var weapon:=new.find_child(weapon_name,true,false) as MeshInstance3D
  check(body!=null and weapon!=null and body.skin!=null and weapon.skin!=null,tag+" actual new weighted mesh and weapon node")
  if body==null or weapon==null:continue
  var bb:=extent(pose_mesh(body,b));var wb:=extent(pose_mesh(weapon,b))
  print("FORGED_BOUNDS ",tag," IDLE body ",bb," weapon ",wb)
  check(bb.size.y>1.1 and bb.size.y<2.1 and bb.position.y>-.12 and bb.end.y<2.1 and bb.size.x<1.1,tag+" human sized body remains anchored during real animation")
  var point:=wb.get_center()
  anim(new).play(attack);anim(new).seek(.36*anim(new).get_animation(attack).length,true);b.force_update_all_bone_transforms()
  var hit_bounds:=extent(pose_mesh(weapon,b))
  check(hit_bounds.get_center().distance_to(point)>.10 and hit_bounds.size.length()>.5,tag+" real weapon follows attack wrist animation")
  if tag=="hero_rigged":
   var shield:=new.find_child("KnightHeaterShield",true,false) as MeshInstance3D
   var stowed:=new.find_child("SheathedSword",true,false) as MeshInstance3D
   check(shield!=null and stowed!=null and shield.skin!=null and stowed.skin!=null,"Knight retains real shield and back scabbard")
   # Selector pose geometry is unchanged; verify projected blade now extends outwards.
   var prsk:=sk(preview);var pranim:=anim(preview);pranim.play(find_clip(pranim,"idle_neutral"));pranim.seek(.25,true);prsk.force_update_all_bone_transforms()
   var pv:=pose_mesh(preview.find_child("Sword",true,false),prsk)
   var pb:=extent(pv)
   print("FORGED_PREVIEW_BOUNDS ",pb)
   check(pb.size.x>.55 and pb.size.y>.12,"Knight preview wrist shows the real blade silhouette")
  old.queue_free();new.queue_free();preview.queue_free();await process_frame
 print("FORGED_GODOT_RESULT ",fails);quit(fails)
