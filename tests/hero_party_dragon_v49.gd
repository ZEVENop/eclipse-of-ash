extends SceneTree
var errs:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("PARTY49_PASS " if ok else "PARTY49_FAIL ")+msg)
 if not ok:errs+=1
func frames(n:int)->void:
 for i in range(n):await physics_frame
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4);g.start_game(false,false);await frames(4);g.set_physics_process(false)
 g._select_class("swordsman")
 var b:Node3D=g.battle
 var a:Node3D
 for e:Node3D in b.enemies:
  if e.kind=="dragon" and e.has_meta("flight"):a=e;break
 if not is_instance_valid(a):check(false,"Actual Ember dragon lair");quit(1);return
 var flight:RefCounted=a.get_meta("flight")
 # QA encounter starts at a genuine, walkable exterior landing pass, then
 # the normal player/party/dragon physics run without altered damage or HP.
 var site:Vector3=flight.external_position(flight.entrance+flight.outward*56.)
 site.y=g.realm.height_at(site.x,site.z)
 a.position=site+Vector3.UP*.55
 a.rotation.y=atan2(flight.outward.x,flight.outward.z)
 flight.state="chase";flight.age=fposmod(8.-float(flight.phase)*2.,12.);flight.landing_point=site;flight.airborne=false
 a.rig.release_action();a.rig.dragon_locomotion(false,0.);a.rig.player.advance(.3)
 var leg:Vector3=b._dragon_bone(a,"leg_front_foot.L",a.position)
 var moved:=false
 for off in [Vector3(1.25,0,0),Vector3(-1.25,0,0),Vector3(0,0,1.25),Vector3(0,0,-1.25),Vector3(2.4,0,0)]:
  var p:Vector3=leg+off;p.y=g.realm.height_at(p.x,p.z)
  if b._safe(p) or not g.realm.legal_position(p):continue
  g._teleport(p,true);await frames(3);moved=true;break
 check(moved,"Player stands on actual walkable exterior")
 var aim:Vector3=leg-g.hero.position
 g.hero.rotation.y=atan2(-aim.x,-aim.z);g.camera_yaw=g.hero.rotation.y;g.smooth_yaw=g.hero.rotation.y
 b._refresh_active_ai(false);g.action("hero_party");await frames(3)
 check(g.companions.hero_party and g.companions.active_count()==3,"Normal Player hero party action spawns three other class actors")
 var roles:Dictionary={}
 for m in g.companions.members:
  roles[str(m.data["class"])]=m.actor
  check(m.actor.has_skeleton(),"Native distinct class skeleton "+str(m.data["class"]))
 check(roles.has("mage") and roles.has("elf") and roles.has("dwarf") and not roles.has("swordsman"),"Exactly Knight player plus Mage, Elf, Dwarf")
 if roles.has("mage") and roles.has("elf"):
  check(roles.mage.ranged_motion!=null and roles.elf.ranged_motion!=null,"Actual authored mage and bow release animation")
 var hp:float=a.health
 b.strike("strike")
 for i in range(45):b._melee_tick(.016)
 check(a.health<hp,"Knight real sword damages landed dragon")
 var knight_hp:float=a.health
 # Normal AI + physics. The landing was only an initial test location.
 g.set_physics_process(true)
 for i in range(510):
  await physics_frame
  if i%50==0:
   print("PARTY49_METRIC t=",float(i)/60.," hp=",a.health," player_hp=",b.health," dragon_clearance=",a.position.y-g.realm.height_at(a.position.x,a.position.z)," roles=",g.companions.active_count())
  if a.dead or b.health<=0:break
 for role in roles:
  var member:Node3D=roles[role]
  print("PARTY49_ROLE ",role," casts=",member.get_meta("party_casts",0)," hits=",member.get_meta("party_dragon_hits",0))
  check(int(member.get_meta("party_dragon_hits",0))>0,role+" actual AI attack hit the real dragon")
 check(a.health<knight_hp,"Real team attacks reduce boss HP after Knight contact")
 print("PARTY49_RESULT ",errs," health=",hp," -> ",a.health)
 quit(errs)
