extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("AI_CAP_PASS " if ok else "AI_CAP_FAIL ")+msg)
 if not ok:failures+=1
func load_group(g:Node3D,b:Node3D,p:Vector3,id:String,boss_id:String)->void:
 g._teleport(p)
 var a_group:Array[Node3D]=[]
 for i in range(15):
  var point:=p+Vector3(cos(i*TAU/15.0)*(2.0+float(i)*.25),0,sin(i*TAU/15.0)*(2.0+float(i)*.25));point.y=b._floor(point)
  var a:Node3D=b.spawn_roster(id,point)
  if is_instance_valid(a):a.cooldown=99.0;a_group.append(a)
 var q:=p+Vector3(8,0,3);q.y=b._floor(q)
 var boss:Node3D=b.spawn_roster(boss_id,q)
 if is_instance_valid(boss):boss.cooldown=99.0;a_group.append(boss)
 check(a_group.size()>=12,"loaded enough real encounter actors for cap challenge "+id)
 for a in b.enemies:
  if is_instance_valid(a):a.cooldown=99.
 b._refresh_active_ai(false)
 check(b.active_ai.size()<=10 and b.active_ai.size()>=8,"active budget at most ten with crowded encounter")
 check(is_instance_valid(boss) and b.is_active_enemy(boss),"priority boss reserves active slot")
 var active:=0;var suspended:=0;var frozen:Dictionary={};var inactive:Node3D
 for a in a_group:
  if b.is_active_enemy(a):active+=1
  else:
   suspended+=1;inactive=a;frozen[a]=a.position
   check(a.get_meta("ai_suspended",false) and not a.visible and (not a.rig or not a.rig.player or not a.rig.player.active),"inactive actor hidden and animation paused")
 check(active<=10 and suspended>0,"ordinary overcrowding suspended without destroying")
 if is_instance_valid(inactive):
  var hp:float=inactive.health;b.damage_enemy(inactive,10.)
  check(inactive.health==hp,"no damage to invisible suspended actor")
  b.ai_source=inactive;b.launch(p,Vector3.FORWARD,false,100.,"fire");b.ai_source=null
  var before:float=b.health;b.update(.016)
  check(not b.shots.any(func(sh):return not sh.friendly and int(sh.get("attacker_id",0))==inactive.get_instance_id()),"hidden attack projectile cancelled")
  check(b.health==before,"no phantom hit from suspended projectile")
 var closest:Node3D=b.nearest(100.)
 check(not is_instance_valid(closest) or b.is_active_enemy(closest),"nearest never selects suspended actor")
 for a in frozen:
  if is_instance_valid(a) and not b.is_active_enemy(a):check(a.position.is_equal_approx(frozen[a]),"inactive retains original placement")
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false)
 var b:Node3D=g.battle;b.creator_allowed=false;b.creator_one_hit=false
 var p:=Vector3(g.realm.path_x(-95.)+8.,0.,-95.);p.y=b._floor(p)
 load_group(g,b,p,"forest_slime","giant_slime_king")
 g._activate_demon_realm();var dem:Node3D=g.demon_realm;var dp:Vector3=dem.spawn_points()[2]
 load_group(g,b,dp,"ash_imp","abyssal_wyrm")
 g.campaign.chill=true;b.update(.016)
 check(b.active_ai.is_empty(),"CHILL zero active AI")
 check(b.nearest_boss(1000.)==null,"CHILL no boss HUD target")
 g.campaign.chill=false;g._leave_demon_realm();b._refresh_active_ai(true)
 check(b.active_ai.is_empty(),"safe sanctuary zero active AI")
 print("AI_CAP_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
