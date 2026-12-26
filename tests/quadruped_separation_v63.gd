extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("QUAD63_","PASS" if ok else "FAIL"," ",msg)
 if not ok:failures+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);await physics_frame
 var p:=Vector3(218.,g.realm.height_at(218.,-118.),-118.);g._teleport(p,true);await physics_frame
 var b:Node3D=g.battle;var w:Node3D=b.spawn_roster("shadow_dire_wolf",p+Vector3(0.,0.,-2.05))
 if not is_instance_valid(w):print("QUAD63_FAIL no wolf");quit(1);return
 b._refresh_active_ai(false);w.rotation.y=PI
 check(b._long_ground_beast(w),"real authored 3D wolf uses physical long-body envelope")
 var box:AABB=b._camera_actor_envelope(w);var local_to_world:Transform3D=w.global_transform
 var old:Vector3=local_to_world*Vector3(0.,0.,box.position.z-.34)
 var proposed:Vector3=local_to_world*Vector3(0.,0.,box.position.z+.12)
 var resolved:Vector3=b.resolve_player_enemy_step(old,proposed)
 var local:Vector3=local_to_world.affine_inverse()*resolved
 check(local.z<=box.position.z-.20,"native player walk cannot enter wolf muzzle")
 print("QUAD63_METRIC front_old=",(local_to_world.affine_inverse()*old).z," proposed=",(local_to_world.affine_inverse()*proposed).z," resolved=",local.z)
 var sideold:Vector3=local_to_world*Vector3(box.end.x+.34,0.,box.get_center().z)
 var sidenew:Vector3=local_to_world*Vector3(box.end.x-.15,0.,box.get_center().z)
 var side:Vector3=local_to_world.affine_inverse()*b.resolve_player_enemy_step(sideold,sidenew)
 check(side.x>=box.end.x+.20,"native player walk cannot pass through flank")
 var retreat:Vector3=local_to_world*Vector3(0.,0.,box.position.z-.60)
 check(b.resolve_player_enemy_step(old,retreat).distance_to(retreat)<.003,"retreat remains free")
 var toward:Vector3=(g.hero.position-w.position).normalized();toward.y=0.
 check(not b._can_enemy_step(w,w.position+toward*.30),"native wolf pursuit stops before muzzle enters player")
 check(b._can_enemy_step(w,w.position-toward*.25),"native wolf can retreat")
 w.cooldown=0.;w.poise=0.;b.health=b.max_health;b.invulnerability=0.;b.campaign.chill=false
 var hp:float=b.health
 b._enemy_melee_tick(w,.016,2.05,2.2,"beast");b._enemy_melee_tick(w,.40,2.05,2.2,"beast")
 check(b.health<hp,"actual telegraphed bite remains reachable at protected body spacing")
 print("QUAD63_METRIC wolf_bite_hp=",hp," -> ",b.health)
 g._activate_demon_realm();await physics_frame
 var demon_p:Vector3=g.demon_realm.spawn_points()[0];g._teleport(demon_p+Vector3(0.,0.,2.05));await physics_frame
 var h:Node3D=b.spawn_roster("hellhound",demon_p)
 if not is_instance_valid(h):print("QUAD63_FAIL no hellhound");quit(1);return
 h.rotation.y=PI;b._refresh_active_ai(false)
 var hb:AABB=b._camera_actor_envelope(h);var ht:Transform3D=h.global_transform
 var h_old:Vector3=ht*Vector3(0.,0.,hb.position.z-.34);var h_new:Vector3=ht*Vector3(0.,0.,hb.position.z+.12)
 var h_resolved:Vector3=ht.affine_inverse()*b.resolve_player_enemy_step(h_old,h_new)
 check(b._long_ground_beast(h) and h_resolved.z<=hb.position.z-.20,"actual Demon Realm hellhound muzzle remains physically separated")
 var h_toward:Vector3=(g.hero.position-h.position).normalized();h_toward.y=0.
 check(not b._can_enemy_step(h,h.position+h_toward*.3),"actual hellhound pursuit cannot enter player")
 print("QUAD63_RESULT ",failures," wolf_box=",box," hound_box=",hb," hound_resolved=",h_resolved.z)
 g.queue_free();await process_frame;quit(failures)
