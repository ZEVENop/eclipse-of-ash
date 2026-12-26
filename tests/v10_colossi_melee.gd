extends SceneTree
class Terrain:
 extends Node3D
 var mobile_scene:=false
 var quality:="high"
 func height_at(_x:float,_z:float)->float:return -28.0
 func road_y(_z:float)->float:return 17.55
 func path_x(_z:float)->float:return 8.77
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 print(("PASS " if ok else "FAIL ")+label)
 if not ok:failures+=1
func run():
 var r:=Terrain.new();root.add_child(r)
 var c=load("res://world/cursed_colossi.gd").new();root.add_child(c);c.build(r)
 for i in range(4):await process_frame
 check(c.colossi.size()==2 and c.origins[0].z<-244.9 and c.origins[1].z<-244.9,"rear isolated statue anchors")
 check(c.colossi[0].wings.wing_span>60.0,"actual colossal wing geometry")
 for i in range(2):
  var e:Node3D=c.colossi[i].actor
  var sk:Skeleton3D=e.rig.skeleton
  var head:=sk.find_bone("Head")
  if head>=0:print("HEAD ",i," ",e.to_local(sk.global_transform*sk.get_bone_global_pose(head).origin))
  check(e.has_skeleton() and c.colossi[i].stone,"skeletal statue "+str(i))
  check(c._sword_segment(i).size()==2,"real sword geometry "+str(i))
 c.force_event()
 for i in range(1460):
  c.update(1.0/60,c.view_center)
  for rec in c.colossi:
   rec.actor.rig.player.advance(1.0/60)
  if i%120==0:print("FRAME ",i," t ",c.event_time," sep ",c.combat_separation," blade gap ",c.closest_blade_distance," clashes ",c.blade_clashes," punches ",c.punch_impacts," spells ",c.spell_impacts)
 check(c.combat_separation<c.event_origin_distance*.5,"approached actual opponent")
 check(c.closest_blade_distance<4.5 and c.blade_clashes>0,"actual mesh blade segment contact")
 check(c.punch_impacts>=2 and c.spell_impacts>=2,"punch and travelling spell impacts")
 check(not c.active and c.colossi[0].stone and c.colossi[1].stone,"stone return")
 print("FINAL blade gap ",c.closest_blade_distance," clashes ",c.blade_clashes," punches ",c.punch_impacts," spells ",c.spell_impacts)
 quit(failures)
