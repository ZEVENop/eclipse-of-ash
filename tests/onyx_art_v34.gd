extends SceneTree
var failures:=0
func check(ok:bool,msg:String)->void:
 print("ONYX34_","PASS" if ok else "FAIL"," ",msg)
 if not ok:failures+=1
func _initialize():call_deferred("run")
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);await physics_frame;g.set_physics_process(false)
 var b:Node3D=g.battle;var a:Node3D
 for w in b.enemies:
  if is_instance_valid(w) and w.kind=="dragon_onyx" and w.has_meta("flight"):a=w;break
 if not is_instance_valid(a):print("ONYX34_FAIL actual lair actor missing");quit(1);return
 var r=a.rig;var sk:Skeleton3D=r.skeleton;var p:AnimationPlayer=r.player
 check(a.get_meta("roster_id","")=="black_onyx_dragon" and a.health==720. and sk.get_bone_count()==102 and r.authored_dragon_flight,"real existing Onyx boss, HP and full authored skeleton")
 var original_clips:=0
 for n in ["idle","walk","run","bite","claw","tail_sweep","attack","roar","hit","death","takeoff","fly","glide","land"]:
  if p.has_animation(n):original_clips+=1
 check(original_clips==14,"all true authored motions retained in native import")
 var full:=0;var coarse:=0;var lod_surfaces:=0;var surfaces:=0
 for m:MeshInstance3D in a.visual.find_children("*","MeshInstance3D",true,false):
  if not m.mesh is ArrayMesh:continue
  for rec:Dictionary in m.mesh.get("_surfaces"):
   surfaces+=1
   var ic:int=rec.get("index_count",0);var tri:int=ic/3;full+=tri
   if rec.has("lods") and rec.lods.size()>=2:
    var data:PackedByteArray=rec.lods[-1]
    var stride:int=rec.index_data.size()/maxi(ic,1)
    var reduced:int=data.size()/maxi(stride,1)/3
    if reduced>0 and reduced<tri:coarse+=reduced;lod_surfaces+=1
    else:coarse+=tri
   else:coarse+=tri
 check(surfaces==2 and full>=37000 and full<=38000 and lod_surfaces>0 and coarse<full*.35,"real native two-surface scuted body and wing import with substantial distant triangle LOD")
 var site:Vector3=a.position+Vector3(0.,0.,11.);site.y=g.realm.height_at(site.x,site.z)
 g._teleport(site);await physics_frame;b._refresh_active_ai(false)
 check(p.active and b.active_ai.has(a.get_instance_id()),"native nearby actor actually wakes and animates")
 p.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 r.release_action();p.stop();r.dragon_locomotion(false,1.85);p.advance(.25)
 var walk:Animation=p.get_animation(r.animation_for("walk"));var motion:=sk.find_bone("Motion")
 sk.force_update_all_bone_transforms()
 var first_motion:Vector3=sk.get_bone_global_pose(motion).origin;var travel:=0.;var min_foot:=INF;var contact:=0
 var old:Vector3=a.global_position
 for i in range(33):
  p.seek(walk.length*float(i)/32.,true);sk.force_update_all_bone_transforms()
  var foot:=INF
  for name in ["FrontToesL","FrontToesR","HindToesL","HindToesR"]:
   var k:=sk.find_bone(name)
   var world:Vector3=sk.global_transform*sk.get_bone_global_pose(k).origin
   foot=minf(foot,world.y-a.global_position.y)
  min_foot=minf(min_foot,foot)
  if foot>=-.17 and foot<.45:contact+=1
  travel=maxf(travel,sk.get_bone_global_pose(motion).origin.distance_to(first_motion))
 check(contact>=24 and min_foot>-.20,"native author walk maintains actual lower paw ground contact")
 check(travel<.001 and a.global_position==old,"native movement owns travel, no double root drift")
 r.release_action();p.stop();r.dragon_locomotion(true,10.)
 # Let native blend finish before measuring the actual selected flight.
 p.advance(.32)
 var fly:Animation=p.get_animation(r.animation_for("fly"));var wing:=sk.find_bone("wing_hand.L");var membrane:=sk.find_bone("WingMem11L")
 var prev:=Quaternion.IDENTITY;var prev_mem:=Quaternion.IDENTITY;var max_step:=0.;var max_mem:=0.;var flap:=0.
 var first:=Quaternion.IDENTITY
 for i in range(41):
  p.seek(fly.length*float(i)/40.,true);sk.force_update_all_bone_transforms()
  var q:=sk.get_bone_pose_rotation(wing);var m:=sk.get_bone_pose_rotation(membrane)
  if i==0:first=q
  else:max_step=maxf(max_step,q.angle_to(prev));max_mem=maxf(max_mem,m.angle_to(prev_mem))
  flap=maxf(flap,first.angle_to(q));prev=q;prev_mem=m
 check(fly.length>5.5 and max_step<.45 and max_mem<.55 and flap>.25,"actual heavy wing wrist and membrane retain smooth authored motion")
 r.release_action();r.trigger("attack",0.);p.advance(.16)
 var attack:Animation=p.get_animation(p.current_animation)
 var jaw:=sk.find_bone("jaw_lower");var mouth:=sk.find_bone("jaw_upper")
 p.seek(0.,true);sk.force_update_all_bone_transforms();var jaw0:=sk.get_bone_pose_rotation(jaw)
 p.seek(.9,true);sk.force_update_all_bone_transforms();var jaw1:=sk.get_bone_pose_rotation(jaw)
 print("ONYX34_METRIC clip=",p.current_animation," jaw=",jaw0.angle_to(jaw1)," active=",p.active," fly=",fly.length," wrist=",max_step," flap=",flap)
 check(jaw0.angle_to(jaw1)>.25,"actual author Fire mouth opens at existing native telegraph contact")
 var sock:Vector3=sk.global_transform*sk.get_bone_global_pose(mouth).origin
 check(b._dragon_mouth_offset(a)==0. and b._dragon_mouth(a).distance_to(sock)<.001,"breath is emitted from exact real animated author snout socket")
 var front:Vector3=-a.global_basis.z.normalized()
 var target:Vector3=a.position+front*11.
 target.y=g.realm.height_at(target.x,target.z)
 g._teleport(target);await physics_frame;b._refresh_active_ai(false)
 b._emit_dragon_breath(a)
 var found:=false
 for entry in b.dragon_breaths:
  if entry.actor!=a:continue
  var fx:Node3D=entry.fx
  found=fx.jaw_index==mouth and fx.jet.to_global(Vector3(0,.5,0)).distance_to(b._dragon_mouth(a))<.05
 check(found,"actual native combat creates a jaw-bound full flame stream")
 print("ONYX34_RESULT ",failures," tris=",full," coarse=",coarse," surfaces=",surfaces," contacts=",contact," min_foot=",min_foot," root_drift=",travel," max_wrist=",max_step," max_membrane=",max_mem," flap=",flap)
 g.queue_free();await process_frame;quit(failures)
