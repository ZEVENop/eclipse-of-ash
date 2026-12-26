extends SceneTree
var errors:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("DRAGON44_PASS " if ok else "DRAGON44_FAIL ")+label)
 if not ok:errors+=1
func run()->void:
 var specs:Array=[["frost","res://assets/actors/b05_29_frost_wyvern_ice_dragon.glb",27714,8,32],["ember","res://assets/actors/b05_30_ember_dragon_fire_dragon.glb",32754,9,38]]
 for spec in specs:
  var a:Node3D=load("res://combat/actor.gd").new();root.add_child(a);a.configure(spec[1],"dragon_frost" if spec[0]=="frost" else "dragon",100.,Vector3.ZERO)
  var full:=0;var coarse:=0;var surfaces:=0;var lods:=0
  for m:MeshInstance3D in a.visual.find_children("*","MeshInstance3D",true,false):
   var me:=m.mesh as ArrayMesh
   for q:Dictionary in me.get("_surfaces"):
    var count:int=int(q.get("index_count",0));var tris:int=count/3
    full+=tris;surfaces+=1
    if q.has("lods") and q.lods.size()>=2:
     var data:PackedByteArray=q.lods[-1];var stride:int=q.index_data.size()/maxi(count,1);var reduced:int=data.size()/maxi(stride,1)/3
     if reduced>0 and reduced<tris:coarse+=reduced;lods+=1
     else:coarse+=tris
    else:coarse+=tris
  check(full==spec[2] and surfaces==spec[3],spec[0]+" exact refined skinned geometry, same material surface count")
  print("DRAGON44_METRIC ",spec[0]," full=",full," coarse=",coarse," lod_surfaces=",lods)
  check(lods>=2 and coarse<full*.65,spec[0]+" native imported distant LOD available")
  check(a.rig.skeleton.get_bone_count()>=spec[4] and a.rig.available.size()>=9,"Original distinct dragon joint rig and nine action clips")
  var sk:Skeleton3D=a.rig.skeleton
  check(sk.find_bone("jaw_upper")>=0 and sk.find_bone("jaw_lower")>=0,"Real flame socket and lower jaw joint preserved")
  check(a.rig.dragon_locomotion(false,0.) and a.rig.dragon_locomotion(true,8.),"Native walking and flying clips remain usable")
  a.queue_free();await process_frame
 print("DRAGON44_RESULT ",errors);quit(errors)
