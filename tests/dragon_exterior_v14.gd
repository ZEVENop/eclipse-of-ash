extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("V13_DRAGON_PASS " if ok else "V13_DRAGON_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in range(n):await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g);await frames(3);g.start_game(false,false);await frames(2)
 g.set_physics_process(false)
 var b:Node3D=g.battle
 b.creator_allowed=false;b.creator_one_hit=false
 var dragons:Array[Node3D]=[]
 for a in b.enemies:
  if b._is_dragon(a):dragons.append(a)
 check(dragons.size()==3,"exact three authored main-world dragons")
 for a in dragons:
  check(a.get_meta("roster_record",{}).get("authored",false) and not a.has_meta("wings"),a.kind+" uses real authored dragon/wings")
  var f:RefCounted=a.get_meta("flight")
  var scout:Vector3=f.entrance+f.outward*120.0;scout.y=g.realm.height_at(scout.x,scout.z)
  g._teleport(scout)
  var patrol_seen:=false
  for i in range(240):
   b.update(.1)
   if f.state=="patrol" and f.front_distance(a.position)>34.0 and a.position.y-g.realm.height_at(a.position.x,a.position.z)>6.0:patrol_seen=true
   if i%16==0:await process_frame
  check(patrol_seen,a.kind+" genuine exterior high patrol from distant approach")
  var p:Vector3=f.entrance+f.outward*51.0;p.y=g.realm.height_at(p.x,p.z)
  g._teleport(p)
  b.health=b.max_health;b.invulnerability=0
  var hits:int=b.breath_hits;var highest:=0.0
  var clipped:=false;var outside:=false;var attack:=false;var unsafe:=false;var melee:=false
  var phase_seen:Dictionary={}
  for i in range(320):
   b.update(.10)
   var clearance:float=a.position.y-g.realm.height_at(a.position.x,a.position.z)
   highest=maxf(highest,clearance)
   if clearance<.18:clipped=true
   if b._safe(a.position):unsafe=true
   if not melee and f.state=="chase" and clearance<1.3:
    # Approach a real ground-level leg and use the existing sword strike.
    var leg:Vector3=b._dragon_bone(a,"leg_back_foot.L" if a.kind=="dragon_frost" else "leg_front_foot.L",a.position)
    var ground_y:float=g.realm.height_at(leg.x,leg.z)
    var at:=Vector3(leg.x,ground_y,leg.z)+Vector3(1.0,0,0)
    if absf(leg.y-ground_y)<2.4 and not b._safe(at):
     g._teleport(at);g.hero.rotation.y=PI*.5;b.cool=0.0
     var hp:float=a.health
     b.strike("strike");melee=a.health<hp
     g._teleport(p)
   if f.front_distance(a.position)>22:outside=true
   phase_seen[f.state]=true
   if int(a.get_meta("pattern",0))>0:attack=true
   if b.health<=0:b.health=b.max_health
   if i%8==0:await process_frame
  check(outside and highest>3.5 and phase_seen.has("chase"),a.kind+" travelled through real entrance, ascended and chased")
  check(not clipped,a.kind+" root stayed above terrain")
  check(not unsafe,a.kind+" did not enter a normal safe zone")
  check(melee,a.kind+" normal sword strike hits vulnerable grounded leg")
  check(attack and b.breath_hits>hits,a.kind+" actual exterior breath combat hit player")
  var pos:Vector3=a.position
  var next:Vector3=f.entrance+f.outward*95.0;next.y=g.realm.height_at(next.x,next.z)
  g._teleport(next)
  for i in range(120):
   b.update(.1)
   if i%8==0:await process_frame
  check(a.position.distance_to(pos)>8.0 and f.front_distance(a.position)>20.0,a.kind+" pursued moving hero")
  var far:Vector3=f.entrance+f.outward*280.0;far.y=g.realm.height_at(far.x,far.z)
  g._teleport(far)
  for i in range(250):b.update(.12)
  check(f.state=="rest" and a.position.distance_to(a.home)<1.0,a.kind+" returned continuously to lair")
  print("V13_DRAGON_METRIC ",a.kind," peak_clearance=",highest," breath_hits=",b.breath_hits-hits)
 # Direct user damage/loot path retained for actual boss.
 var boss:Node3D=dragons[0];var final_pos:Vector3=boss.position+Vector3(2.,0,0);final_pos.y=g.realm.height_at(final_pos.x,final_pos.z);g._teleport(final_pos);b._refresh_active_ai(false);b.damage_enemy(boss,boss.health+1.0)
 check(boss.dead and g.economy.drops.size()>0 and g.campaign.side_defeats.has("dragon"),"Original boss death records campaign and physical loot")
 print("V13_DRAGON_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
