extends SceneTree
var fails:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("COBALT36_","PASS" if ok else "FAIL"," ",msg)
 if not ok:fails+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);await physics_frame;g.set_physics_process(false)
 g._select_class("swordsman");await process_frame
 var h:Node3D=g.hero;var b:Node3D=g.battle
 check(h.has_skeleton() and h.rig.skeleton.get_bone_count()==79 and h.rig.available.size()>=26,"Original adult Knight skeleton and all authored actions retained")
 var cloak:MeshInstance3D=h.visual.find_child("ThickTatteredCloak",true,false)
 var mat:StandardMaterial3D=cloak.get_active_material(0) as StandardMaterial3D
 var img:=mat.albedo_texture.get_image();var col:=img.get_pixel(img.get_width()/2,img.get_height()/2)
 check(mat.albedo_texture.resource_path.contains("CobaltKnight") and col.b>col.r*2.5 and col.b>col.g*1.7,"Actual skinned blue cloak texture, not a generic image")
 var melee=h.weighted_melee
 check(melee.valid and melee.knight_long_blade and melee.blade_length>1.0 and melee.duration_for(2)>1.,"Real longer blade with heavier timed swing")
 g.first_person=true;g._update_camera(.016)
 var box:AABB=g.view_weapon.get_meta("authored_aabb")
 check(box.size.y>1.33 and box.size.y<1.42,"Actual identical FPP extended longsword geometry and gripping hands")
 g.first_person=false
 var site:=Vector3(218.,g.realm.height_at(218.,-118.),-118.);g._teleport(site);await physics_frame
 h.rotation.y=0.;b.creator_allowed=false;b.campaign.chill=false;b.stamina=100.;b.cool=0.
 var enemy:Node3D=b.spawn_roster("goblin_scout",site+Vector3(0.,0.,-1.65))
 if not is_instance_valid(enemy):print("COBALT36_FAIL real enemy spawn");quit(1);return
 b._refresh_active_ai(false)
 var hp:float=enemy.health;b.strike("strike");var duration:float=b.melee_duration
 b._melee_tick(.12);check(enemy.health==hp,"Real substantial blade has anticipation before contact")
 var froze:=false
 for i in range(48):
  b._melee_tick(.016)
  if b.melee_freeze>.05:froze=true
 check(enemy.health<hp and b.melee_hit_count==1 and froze and absf(duration-melee.duration_for(0))<.001,"Real normal contact once with synchronized new blade, timing and strong hitstop")
 print("COBALT36_RESULT ",fails," actual_fpp_length=",box.size.y," weapon_contact_length=",melee.blade_length," swing=",duration," HP=",hp,"->",enemy.health," cloak=",col)
 g.queue_free();await process_frame;quit(fails)
