extends SceneTree
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("HOUND32_","PASS" if ok else "FAIL"," ",msg)
 if not ok:failures+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);await physics_frame;g.set_physics_process(false)
 g._activate_demon_realm();await physics_frame
 var b:Node3D=g.battle
 var p:Vector3=g.demon_realm.spawn_points()[0]
 var hero_site:Vector3=p+Vector3(0.,0.,2.05)
 g._teleport(hero_site);await physics_frame
 var w:Node3D=b.spawn_roster("hellhound",p)
 if not is_instance_valid(w):print("HOUND32_FAIL spawn");quit(1);return
 w.rotation.y=PI;b._refresh_active_ai(false)
 check(w.get_meta("roster_id","")=="hellhound" and w.health==120. and b._role(w)=="beast" and w.get_meta("roster_record",{}).get("aura","")=="fire","unchanged native realm, HP, beast and fire identity")
 var sk:Skeleton3D=w.rig.skeleton;var player:AnimationPlayer=w.rig.player
 check(sk.get_bone_count()==41 and player.get_animation_list().size()==12,"actual credible native 41-bone Hellhound with 12 authored actions")
 var meshes:Array=w.visual.find_children("*","MeshInstance3D",true,false)
 var emissive:=false
 for node in meshes:
  for i in range(node.mesh.get_surface_count()):
   var mat:Material=node.get_active_material(i)
   if mat is StandardMaterial3D and mat.emission_enabled and mat.emission_texture and mat.albedo_texture and mat.normal_texture:emissive=true
 check(emissive,"actual loaded fire emissive, albedo and normal maps")
 var mouth:=sk.find_bone("Socket_Mouth");var jaw:=sk.find_bone("Jaw");var motion:=sk.find_bone("Motion")
 check(mouth>=0 and jaw>=0 and motion>=0,"real jaw, mouth and separate motion sockets")
 sk.force_update_all_bone_transforms()
 var front:Vector3=-w.global_basis.z.normalized()
 var nose:Vector3=sk.global_transform*sk.get_bone_global_pose(mouth).origin
 check((nose-w.global_position).dot(front)>.8,"actual muzzle points toward native actor forward")
 var envelope:AABB=b._camera_actor_envelope(w)
 check(envelope.size.y>1.8 and envelope.size.z>3.0 and envelope.size.z<4.1,"fits original Hellhound physical envelope")
 var old:Vector3=w.global_position
 w.rig.locomotion(2.65,1.85,5.5)
 var gait:Animation=player.get_animation(w.rig.animation_for("walk"))
 var min_foot:=999.0;var contact_samples:=0;var max_motion:=0.0
 var base_motion:Vector3=sk.get_bone_global_pose(motion).origin
 for i in range(33):
  player.seek(gait.length*float(i)/32.0,true);sk.force_update_all_bone_transforms()
  var foot:=999.0
  for name in ["FrontToesL","FrontToesR","HindToesL","HindToesR"]:
   var bi:=sk.find_bone(name)
   if bi<0:continue
   var point:Vector3=sk.global_transform*sk.get_bone_global_pose(bi).origin
   foot=minf(foot,point.y-w.global_position.y)
  min_foot=minf(min_foot,foot)
  if foot>=-.12 and foot<.22:contact_samples+=1
  max_motion=maxf(max_motion,sk.get_bone_global_pose(motion).origin.distance_to(base_motion))
 check(min_foot>-.15 and contact_samples>23,"actual gait retains lower-paw ground contact across authored cycle")
 check(w.global_position==old and max_motion<.001,"separate authored root travel does not double native movement")
 w.rig.release_action();w.rig.trigger("attack",0.)
 var attack:Animation=player.get_animation(w.rig.animation_for("attack"))
 player.seek(0.,true);sk.force_update_all_bone_transforms()
 var a0:Transform3D=sk.get_bone_global_pose(jaw);var p0:Vector3=sk.get_bone_global_pose(mouth).origin
 player.seek(attack.length*.40,true);sk.force_update_all_bone_transforms()
 var a1:Transform3D=sk.get_bone_global_pose(jaw);var p1:Vector3=sk.get_bone_global_pose(mouth).origin
 check(a1.basis.get_rotation_quaternion().angle_to(a0.basis.get_rotation_quaternion())>.08 and (p1-p0).length()>.006,"real animated jaw and muzzle during bite anticipation")
 w.rig.release_action();w.cooldown=0.;w.poise=0.;w.set_meta("enemy_melee_active",false)
 b.invulnerability=0.;b.health=b.max_health;b.campaign.chill=false;g.hero.rotation.y=0.
 var hp:float=b.health
 b._enemy_melee_tick(w,.016,2.05,2.2,"beast")
 check(w.get_meta("enemy_melee_active",false) and b.health==hp,"native attack starts with telegraph before contact")
 b._enemy_melee_tick(w,.25,2.05,2.2,"beast")
 check(b.health==hp,"no premature melee damage")
 b._enemy_melee_tick(w,.14,2.05,2.2,"beast")
 check(b.health<hp,"real timed native bite damages player at contact")
 var hit:float=b.health
 b._enemy_melee_tick(w,.1,2.05,2.2,"beast")
 check(b.health==hit,"bite damage only once")
 print("HOUND32_RESULT ",failures," foot_min=",min_foot," contacts=",contact_samples," motion=",max_motion," bite_hp=",hp,"->",hit," envelope=",envelope)
 g.queue_free();await process_frame;quit(failures)
