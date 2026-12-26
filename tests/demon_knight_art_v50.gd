extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("DEMON50_PASS " if ok else "DEMON50_FAIL ")+label)
 if not ok:failures+=1
func mesh_count(n:Node)->Array[int]:
 var surfaces:=0
 var tris:=0
 for m in n.find_children("*","MeshInstance3D",true,false):
  if m.mesh:
   surfaces+=m.mesh.get_surface_count()
   for i in m.mesh.get_surface_count():
    var a:Array=m.mesh.surface_get_arrays(i)
    if not a.is_empty() and a[Mesh.ARRAY_INDEX]!=null:tris+=a[Mesh.ARRAY_INDEX].size()/3
 return [surfaces,tris]
func world_bone(a:Node3D,n:String)->Vector3:
 var sk:Skeleton3D=a.rig.skeleton
 return sk.global_transform*sk.get_bone_global_pose(sk.find_bone(n)).origin
func run():
 # Actual raw asset import with original identifier, all native clips.
 var doc:=GLTFDocument.new();var state:=GLTFState.new()
 check(doc.append_from_file("res://assets/actors/b05_28_hollow_winged_knight.glb",state)==OK,"original authored asset path imported")
 var n=doc.generate_scene(state);root.add_child(n);await process_frame
 var rig=n.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
 var ap=n.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
 check(rig.get_bone_count()>=72,"original 72 deform bones retained")
 print("DEMON50_ASSET_COUNTS bones=",rig.get_bone_count()," surfaces_tris=",mesh_count(n))
 for clip in ["Idle","Walk","Run","Attack","Heavy","Hit","Death"]:
  check(ap.has_animation(clip),"original clip "+clip)
  if not ap.has_animation(clip):continue
  ap.play(clip);ap.seek(0,true);rig.force_update_all_bone_transforms()
  var wi:=rig.find_bone("WingUpper.L")
  var si:=rig.find_bone("WingFinger0.R")
  var q:=rig.get_bone_pose_rotation(wi);var q2:=rig.get_bone_pose_rotation(si)
  var motion:=0.
  for frac in [.2,.4,.6,.8]:
   ap.seek(ap.get_animation(clip).length*frac,true);rig.force_update_all_bone_transforms()
   motion=maxf(motion,maxf(q.angle_to(rig.get_bone_pose_rotation(wi)),q2.angle_to(rig.get_bone_pose_rotation(si))))
  check(motion>.003,clip+" original wing joint articulation retained")
  print("DEMON50_CLIP ",clip," wing_rotation_deg=",rad_to_deg(motion))
 check(mesh_count(n)[0]==14,"original 14 imported draw surfaces")
 n.queue_free();await process_frame
 # Actual standard player world: native game faction-war sky actor and
 # authored bone flight, not a substitute demo or manual prop.
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);await process_frame
 var w:Node3D=g.battle.faction_war
 for i in 5:w._ensure_flybys()
 check(w.flybys.size()==4,"original 4 flyers remain")
 var a:Node3D=w.flybys[0].actor
 check(a.get_meta("sky_model","").ends_with("b05_28_hollow_winged_knight.glb") and a.get_meta("authored_sky_flight",false) and w.flybys[0].wing==null,"original flying Demon Knight path; no duplicate procedural wings")
 var sk:Skeleton3D=a.rig.skeleton
 var i:=sk.find_bone("WingUpper.L")
 var q:=sk.get_bone_pose_rotation(i);var span:=0.;var path:=0.;var min_dot:=1.;var prev:Vector3=a.position
 for tick in range(160):
  w.update(.1,w.flyby_center)
  if a.rig.player.active:a.rig.player.advance(.1)
  if tick==3:q=sk.get_bone_pose_rotation(i)
  if tick>3:
   span=maxf(span,rad_to_deg(q.angle_to(sk.get_bone_pose_rotation(i))))
   var vel:Vector3=a.position-prev;vel.y=0
   if vel.length()>.01:
    var f:=world_bone(a,"Head")-(world_bone(a,"WingUpper.L")+world_bone(a,"WingUpper.R"))*.5;f.y=0
    min_dot=minf(min_dot,f.normalized().dot(vel.normalized()));path+=vel.length()
  prev=a.position
  if tick%20==0:await process_frame
 print("DEMON50_FLIGHT_METRIC path_m=",path," wing_deg=",span," facing_dot=",min_dot)
 check(span>45 and path>20 and min_dot>.65,"actual native skinned wings flap, actor travels forward")
 print("DEMON50_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
