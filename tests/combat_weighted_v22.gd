extends SceneTree
var failed:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("V22_COMBAT_PASS " if ok else "V22_COMBAT_FAIL ")+label)
 if not ok:failed+=1
func run()->void:
 var game:Node3D=load("res://main.tscn").instantiate()
 root.add_child(game);await process_frame
 game.start_game(false,false);game.set_physics_process(false);await process_frame
 var b:Node3D=game.battle;var h:Node3D=game.hero
 b.creator_allowed=true;b.creator_one_hit=false
 h.rotation.y=0.
 var pos:Vector3=h.position
 var target:Node3D=b.spawn_creator_monster("obsidian_gargoyle","V22Target",Transform3D(Basis.IDENTITY,pos+Vector3(0.,0.,-2.)),"surface")
 var high:Node3D=b.spawn_creator_monster("obsidian_gargoyle","V22High",Transform3D(Basis.IDENTITY,pos+Vector3(0.,8.,-2.)),"surface")
 var behind:Node3D=b.spawn_creator_monster("obsidian_gargoyle","V22Back",Transform3D(Basis.IDENTITY,pos+Vector3(0.,0.,2.)),"surface")
 b._refresh_active_ai(false)
 check(h.weighted_melee!=null and h.weighted_melee.valid and is_instance_valid(target) and is_instance_valid(behind) and is_instance_valid(high),"Actual player model and live combat roster loaded")
 if not is_instance_valid(target) or h.weighted_melee==null:quit(1);return
 var hp:float=target.health;var hi:float=high.health;var back:float=behind.health
 b.cool=0.;b.strike("strike")
 check(h.rig.current_state=="melee_a" and h.pivots["Sword"].visible,"TPP first attack immediately draws actual skinned sword")
 var initial_line:PackedVector3Array=h.weighted_melee.line()
 var actual_blade:float=initial_line[0].distance_to(initial_line[1])
 b._melee_tick(.10)
 check(target.health==hp,"No damage in windup")
 var left:Vector3=Vector3.ZERO;var right:Vector3=Vector3.ZERO;var front:=0.;var freeze_seen:=false;var trail_seen:=false
 var last_hp:float=target.health
 for i in range(25):
  b._melee_tick(.016)
  var blade:PackedVector3Array=h.weighted_melee.line()
  if blade.size()==2:
   var tip:Vector3=blade[1]-h.position
   if tip.x<left.x:left=tip
   if tip.x>right.x:right=tip
   front=minf(front,tip.z)
  if b.melee_fx.visible:trail_seen=true
  if target.health<last_hp:
   freeze_seen=b.melee_freeze>0.0
   var elapsed:float=b.melee_elapsed;var frozen_tip:Vector3=h.weighted_melee.line()[1]
   b._melee_tick(.012)
   check(b.melee_elapsed==elapsed and h.weighted_melee.line()[1].distance_to(frozen_tip)<.0001,"Hitstop actually freezes skeletal blade motion")
   last_hp=target.health
 check(left.x<-.42*actual_blade and right.x>.42*actual_blade and front<-1.1*actual_blade,"Actual sword arc crosses forward from left to right")
 check(target.health<hp and high.health==hi and behind.health==back and b.melee_hit_count==1 and freeze_seen and trail_seen,"True front contact once; above/behind untouched; trail and hitstop")
 b.strike("strike");b.strike("strike")
 check(b.melee_queue=="strike","Rapid tap buffers exactly one followup")
 for i in range(25):b._melee_tick(.016)
 check(b.melee_attack_serial==2 and h.rig.current_state=="melee_b","Buffered reverse swing starts without dropped touch")
 for i in range(60):b._melee_tick(.016)
 check(b.melee_phase()<0. and b.melee_attack_serial==2,"No runaway attack queue")
 var heavy_target:Node3D=b.spawn_creator_monster("obsidian_gargoyle","V23HeavyTarget",Transform3D(Basis.IDENTITY,pos+Vector3(0.,0.,-1.4)),"surface")
 b._refresh_active_ai(false)
 var heavy_hp:float=heavy_target.health
 b.cool=0.;b.stamina=100.;b.strike("heavy")
 var peak_y:=0.;var heavy_front:=0.
 for i in range(45):
  b._melee_tick(.016)
  var blade:PackedVector3Array=h.weighted_melee.line()
  if blade.size()==2:
   peak_y=maxf(peak_y,blade[1].y-h.position.y);heavy_front=minf(heavy_front,blade[1].z-h.position.z)
 check(peak_y>1.65+.25*actual_blade and heavy_front<-.65*actual_blade and b.melee_mode==2 and heavy_target.health<heavy_hp,"Distinct overhead heavy attack with real front strike")
 game.first_person=true;game._update_camera(.016)
 check(is_instance_valid(game.fpp_melee) and game.fpp_melee.visible and game.view_weapon.visible,"FPP visible original sword with connected armored hand/arm")
 var grip_before:Vector3=game.fpp_melee.grip.position
 b._melee_tick(.12);game._update_camera(.016)
 check(grip_before.distance_to(game.fpp_melee.grip.position)>.03,"FPP hand actually follows attack progression")
 check(game.sound.combat_streams.size()==6 and game.sound.combat_voices.size()==3,"Original distinct ready/swing/contact foley with bounded voice pool")
 print("V22_COMBAT_METRICS left=",left," right=",right," front=",front," peak=",peak_y," blade_length=",actual_blade," heavy_forward=",heavy_front," heavy_damage=",heavy_hp-heavy_target.health," contacts=",b.melee_total_contacts)
 print("V22_COMBAT_RESULT ",failed)
 game.queue_free();await process_frame;quit(failed)
