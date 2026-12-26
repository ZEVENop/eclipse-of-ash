extends SceneTree
var failures:=0
func check(v:bool,msg:String):
 print("BH_DEFORM_", "PASS" if v else "FAIL"," ",msg)
 if not v:failures+=1
func _initialize():call_deferred("run")
func matrices(sk:Skeleton3D,skin:Skin,rest:bool)->Array[Transform3D]:
 var out:Array[Transform3D]=[]
 for i in skin.get_bind_count():
  var k:=sk.find_bone(skin.get_bind_name(i))
  if k<0:k=skin.get_bind_bone(i)
  assert(k>=0)
  var t:=sk.get_bone_global_rest(k) if rest else sk.get_bone_global_pose(k)
  out.append(sk.global_transform*t*skin.get_bind_pose(i))
 return out
func vertices(arr:Array,m:Array[Transform3D])->PackedVector3Array:
 var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var j:PackedInt32Array=arr[Mesh.ARRAY_BONES];var w:PackedFloat32Array=arr[Mesh.ARRAY_WEIGHTS]
 var out:=PackedVector3Array();out.resize(v.size())
 var n:=int(float(j.size())/v.size())
 for i in v.size():
  var val:=Vector3.ZERO
  for k in n:
   var q:=i*n+k
   if w[q]>.000001:val+=(m[j[q]]*v[i])*w[q]
  out[i]=val
 return out
func geometry(mesh:Mesh,rest:Array[Transform3D])->Array:
 var result:Array=[]
 for k in mesh.get_surface_count():
  var arr:=mesh.surface_get_arrays(k)
  var pos:=vertices(arr,rest)
  var edges:=PackedInt32Array();var ratio_base:=PackedFloat32Array()
  var ids:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
  for i in range(0,ids.size(),3):
   for q in 3:
    var a:=ids[i+q];var b:=ids[i+(q+1)%3];var length:=pos[a].distance_to(pos[b])
    if length>.008:
     edges.append(a);edges.append(b);ratio_base.append(length)
  print("BH_GEOM ",k," verts=",pos.size()," ids=",ids.size()," edges=",edges.size()," p0=",pos[0] if pos.size() else Vector3.ZERO," range=",pos[0].distance_to(pos[-1]) if pos.size() else 0.);result.append([arr,edges,ratio_base,pos,k])
 return result
func metric(geom:Array,pose:Array[Transform3D])->Array:
 var ratios:=PackedFloat32Array();var box:AABB;var first:=true;var finite:=true;var worst:=0.;var worst_data:=[];var max_stretch:=0.;var max_stretch_data:=[]
 for item:Array in geom:
  var p:=vertices(item[0],pose)
  for v in p:
   if not v.is_finite():finite=false
   if first:box=AABB(v,Vector3.ZERO);first=false
   else:box=box.expand(v)
  var e:PackedInt32Array=item[1];var lengths:PackedFloat32Array=item[2]
  for i in lengths.size():
   var s:=p[e[i*2]].distance_to(p[e[i*2+1]])/lengths[i]
   var absratio:=maxf(s,1./maxf(.001,s))
   ratios.append(absratio)
   if absratio>worst:
    worst=absratio;worst_data=[item[4],s,lengths[i],(item[3][e[i*2]]+item[3][e[i*2+1]])*.5]
   var elong:float=maxf(0.,(s-1.)*lengths[i])
   if elong>max_stretch:
    max_stretch=elong;max_stretch_data=[item[4],s,lengths[i],(item[3][e[i*2]]+item[3][e[i*2+1]])*.5]
 ratios.sort()
 if ratios.is_empty():return [0.,0.,0.,box,false]
 return [ratios[int(ratios.size()*.95)],ratios[int(ratios.size()*.99)],ratios[-1],box,finite,worst_data,max_stretch,max_stretch_data]
func run():
 var original:Node=load("res://assets/actors/horse_rigged.glb").instantiate()
 var variant:Node=load("res://assets/actors/player_v37/knight_warhorse.glb").instantiate()
 root.add_child(original);root.add_child(variant)
 await process_frame
 var src:MeshInstance3D=original.find_child("Horse",true,false)
 var dst:MeshInstance3D=variant.find_child("Horse",true,false)
 var sk:Skeleton3D=original.find_children("*","Skeleton3D",true,false)[0]
 print("BH_TRANSFORMS sk=",sk.global_transform," mesh=",src.global_transform)
 var dr:=RigDriver.new().bind(original,"horse")
 check(src.skin.get_bind_count()==50 and dst.skin.get_bind_count()==50,"actual 50 source and variant binds")
 check(preload("res://core/knight_warhorse_v37.gd")._matching_skin(src.skin,dst.skin),"identical native skin")
 var rest:=matrices(sk,src.skin,true)
 var a:=geometry(src.mesh,rest);var b:=geometry(dst.mesh,rest)
 print("BH_DEFORM_REST ",metric(a,rest)," -> ",metric(b,rest))
 for mode:String in ["idle","walk","run","jump"]:
  var clip:=dr.animation_for(mode);check(not clip.is_empty(),"real source "+mode)
  var animation:=dr.player.get_animation(clip);dr.player.play(clip)
  var aw:=Vector3.ZERO;var bw:=Vector3.ZERO;var height:=0.;var limits:=0.;var stretch:=0.;var prev_stretch:=0.
  for i in range(13):
   dr.player.seek(animation.length*float(i)/13.,true);sk.force_update_all_bone_transforms()
   var m:=matrices(sk,src.skin,false);var am:=metric(a,m);var bm:=metric(b,m)
   var ab:AABB=am[3];var bb:AABB=bm[3]
   if not am[4] or not bm[4]:failures+=1
   aw=aw.max(Vector3(am[0],am[1],am[2]));bw=bw.max(Vector3(bm[0],bm[1],bm[2]))
   height=maxf(height,absf(ab.position.y-bb.position.y))
   limits=maxf(limits,(ab.get_center()-bb.get_center()).length())
   stretch=maxf(stretch,bm[6]);prev_stretch=maxf(prev_stretch,am[6])
   if bm[2]>7.0:print("BH_DEFORM_EXTREME ",mode," ",i," ratio=",bm[2]," at=",bm[5]," max_extension=",bm[6]," at=",bm[7])
   print("BH_DEFORM_SAMPLE ",mode," ",i," src=",am.slice(0,3)," dst=",bm.slice(0,3)," foot_delta=",absf(ab.position.y-bb.position.y))
  print("BH_DEFORM_CLIP ",mode," clip=",clip," src_p95_p99_max=",aw," candidate=",bw," max_floor_delta=",height," center_delta=",limits," max_absolute_edge_extension_m=",stretch," original=",prev_stretch)
  check(bw.x<=maxf(1.40,aw.x+.15) and bw.y<=maxf(1.90,aw.y+.5),"reasonable actual skinned edge stretch for "+mode)
  check(height<.035 and limits<.07,"actual body travels with existing skeleton and feet for "+mode)
  check(bw.z<12.0 and stretch<.09 and stretch<=prev_stretch+.02,"bounded maximum actual edge compression/extension for "+mode)
 print("BH_DEFORM_RESULT ",failures)
 original.queue_free();variant.queue_free();await process_frame;quit(failures)
