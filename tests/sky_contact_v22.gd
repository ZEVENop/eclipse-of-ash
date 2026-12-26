extends SceneTree
## Replaces v19's obsolete fixed 0.15/0.23-second impact assertions with
## actual bounded pose sweep while retaining vertical/sky AI visibility checks.
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
 print("SKYCONTACT22_"+("PASS " if ok else "FAIL ")+label)
 if not ok:failures+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 if not is_instance_valid(g.battle):quit(1);return
 g.start_game(false,false);g.set_physics_process(false);await process_frame
 var b:Node3D=g.battle;var h:Node3D=g.hero
 # Harness-only placed enemies make height gate deterministic. Does not
 # expose Creator or enable actual godmode in the normal Player build.
 check(not g.creator_build and not is_instance_valid(g.creator_editor),"standard Player scene")
 b.creator_allowed=true;b.creator_one_hit=false
 h.rotation.y=0.
 var pos:Vector3=h.position
 var target:Node3D=b.spawn_creator_monster("obsidian_gargoyle","TestTarget",Transform3D(Basis.IDENTITY,pos+Vector3(0,0,-1.5)),"surface")
 var high:Node3D=b.spawn_creator_monster("obsidian_gargoyle","TestHigh",Transform3D(Basis.IDENTITY,pos+Vector3(0,9,-1.5)),"surface")
 var sky:Node3D=b.spawn_creator_monster("obsidian_gargoyle","TestSky",Transform3D(Basis.IDENTITY,pos+Vector3(0,10,-65)),"surface")
 check(is_instance_valid(target) and is_instance_valid(high) and is_instance_valid(sky),"real authored winged monsters spawn")
 if not is_instance_valid(target) or not is_instance_valid(high) or not is_instance_valid(sky):quit(1);return
 target.health=500.;target.max_health=500.
 b._refresh_active_ai(false)
 var hp:float=target.health;var high_hp:float=high.health
 b.cool=0.;b.strike("strike");b._melee_tick(.10)
 check(target.health==hp and b.melee_phase()>0.,"anticipation before contact")
 for i in 50:
  b._melee_tick(1./60.)
  if target.health<hp:break
 check(target.health<hp and high.health==high_hp and b.melee_fx.visible,"actual timed swept blade contact, trail, vertical exclusion")
 hp=target.health
 for i in 60:b._melee_tick(1./60.)
 check(target.health==hp and not b.melee_fx.visible and b.melee_phase()<0.,"no repeated contact and arc clears")
 b.cool=0.;b.stamina=100.;b.hitstop=0.;b.strike("heavy")
 check(b.melee_duration>.7,"long heavy anticipation/recovery")
 for i in 70:
  b._melee_tick(1./60.)
  if target.health<hp:break
 check(target.health<hp and b.hitstop>0.,"actual heavy swept contact and hitstop")
 check(b.visual_sky.has(sky.get_instance_id()) and sky.visible and sky.get_meta("ai_suspended") and b.active_ai.size()<=10 and b.visual_sky.size()<=3,"actual independent distant skyline cap")
 var before:Vector3=sky.position
 b._visual_sky_tick(sky,.5)
 check(sky.position.distance_to(before)>.01,"distant skyline animates")
 b.creator_allowed=false
 print("SKYCONTACT22_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
