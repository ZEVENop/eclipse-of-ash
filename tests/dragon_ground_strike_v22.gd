extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("V22_DRAGON_MELEE_PASS " if ok else "V22_DRAGON_MELEE_FAIL ")+label)
 if not ok:failures+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);await process_frame
 var b:Node3D=g.battle
 b.creator_allowed=false;b.campaign.chill=false;b.creator_one_hit=false
 g._select_class("swordsman")
 var total:=0
 for a in b.enemies:
  if not b._is_dragon(a) or not a.has_meta("flight"):continue
  total+=1
  a.rig.release_action();a.rig.dragon_locomotion(false,0.);a.rig.player.advance(.3)
  var bone:String="leg_back_foot.L" if a.kind=="dragon_frost" else "leg_front_foot.L"
  var leg:Vector3=b._dragon_bone(a,bone,a.position)
  var hit:=false
  for offset in [Vector3(1.05,0.,0.),Vector3(-1.05,0.,0.),Vector3(0.,0.,1.05),Vector3(0.,0.,-1.05)]:
   var p:Vector3=leg+offset;p.y=g.realm.height_at(p.x,p.z)
   if b._safe(p) or not g.realm.legal_position(p):continue
   g._teleport(p);await physics_frame
   var delta:Vector3=leg-g.hero.position
   g.hero.rotation.y=atan2(-delta.x,-delta.z)
   b._refresh_active_ai(false);b.cool=0.;b.stamina=100.;b.health=b.max_health
   var hp:float=a.health
   b.strike("strike")
   for i in range(45):b._melee_tick(.016)
   if a.health<hp:hit=true;break
  check(hit,a.kind+" real landed leg damaged by actual new short Knight blade")
 check(total>=3,"Three main-world authored dragons remain loaded and tested")
 print("V22_DRAGON_MELEE_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
