extends SceneTree
## Story-first single Knight resource behavior. Controlled fixture; real
## normal input dispatch and original weighted clip, no auto-dodge/guard.
var g:Node3D
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("SLASH129_PASS " if ok else "SLASH129_FAIL ")+msg)
 if not ok:failures+=1
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func tap_strike():
 var btn:Control=g.ui.action_buttons["strike"]
 var p:Vector2=btn.get_global_rect().get_center()
 var e:=InputEventScreenTouch.new();e.index=17;e.position=root.get_final_transform()*p;e.pressed=true
 root.push_input(e,false);await frames(2)
 e.pressed=false;root.push_input(e,false);await frames(2)
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 g.action("simple_knight_story");g.action("class_swordsman");g.start_game(false,false);await frames(8)
 if g.resting:g.action("talk");await frames(8)
 g._teleport(Vector3(g.realm.path_x(-80.),g.realm.road_y(-80.),-80.));await frames(6)
 var b:Node3D=g.battle
 var h:Node3D=g.hero
 # Freeze resource regen and hostile AI for exact spend measurement only.
 g.set_physics_process(false)
 b.creator_allowed=false;b.creator_one_hit=false
 b.stamina=0.;b.mana=0.;b.stamina_delay=0.
 b.cool=0.;b.guard_break_time=0.;b.player_stagger=0.;b.dodge_remaining=0.
 var begin:int=b.melee_attack_serial
 check(g.campaign.story.simple_knight and g.campaign.story.guided_start and h.fallen_ready_visual and not b.creator_allowed,"Real single Story Knight fixture, no creator mode")
 await tap_strike()
 check(b.melee_attack_serial==begin+1 and b.melee_phase()>=0. and b.stamina==0. and b.mana==0. and b.stamina_delay==0.,"Actual raw Attack starts at zero stamina and mana, no regen penalty")
 await capture("01_zero_resources_strike")
 var all_completed:=true
 var all_costless:=true
 var all_timed:=true
 for j in 100:
  if j>0:
   var serial:int=b.melee_attack_serial
   g.ui.action_buttons["strike"].press(-8);g.ui.action_buttons["strike"].release()
   if b.melee_attack_serial!=serial+1 or b.melee_phase()<0.:
    print("SLASH129_START_FAIL ",j," serial ",serial," -> ",b.melee_attack_serial," phase ",b.melee_phase()," cd ",b.cool," feedback ",b.feedback)
    all_completed=false;break
  var mode:int=b.melee_mode
  if absf(b.melee_duration-h.weighted_melee.duration_for(mode))>.001:
   print("SLASH129_TIME_FAIL ",j," duration ",b.melee_duration," expected ",h.weighted_melee.duration_for(mode));all_timed=false
  var ticks:=0
  while b.melee_phase()>=0. and ticks<180:
   b.cool=maxf(0.,b.cool-1./60.)
   b._melee_tick(1./60.)
   ticks+=1
  if b.melee_phase()>=0.:
   print("SLASH129_RECOVERY_FAIL ",j," phase ",b.melee_phase()," ticks ",ticks);all_completed=false;break
  if b.stamina!=0. or b.mana!=0. or b.stamina_delay!=0.:all_costless=false
  b.cool=0.
 print("SLASH129_METRICS serial ",b.melee_attack_serial-begin," completed ",all_completed," timed ",all_timed," costless ",all_costless)
 check(all_completed and b.melee_attack_serial==begin+100 and all_timed,"100 original weighted basic swings finish actual timings")
 check(all_costless and b.stamina==0. and b.mana==0. and b.stamina_delay==0.,"All 100 normal swings consume no resources, even at zero")
 var last:int=b.melee_attack_serial
 b.strike("heavy")
 check(b.melee_attack_serial==last and b.melee_phase()<0. and b.feedback=="RECOVER STAMINA","Heavy still requires stamina")
 check(not b.begin_roll(),"Dodge still requires stamina")
 b.stamina=100.;b.cool=0.;b.strike("heavy")
 check(b.stamina==86. and b.melee_phase()>=0. and b.melee_heavy,"Heavy retains original 14 stamina and timing")
 b._cancel_melee()
 b.stamina=100.;b.dodge_remaining=0.;b.invulnerability=0.;b.player_stagger=0.;b.guard_break_time=0.;b.set_guard_input(true)
 b.hurt(20.,"",h.position-h.global_basis.z*2.)
 check(b.stamina<100. and b.feedback=="GUARDED","Real front guard still consumes stamina")
 b.set_guard_input(false);b.guard_break_time=0.;b.player_stagger=0.;b.invulnerability=0.
 check(g.campaign.story.lesson("swordsman").contains("Basic slashes spend no stamina or mana"),"Riel story instruction explains resource rule")
 g.campaign.story.simple_knight=false;g.campaign.story.guided_start=false;g._select_class("swordsman");b.creator_allowed=false;b.stamina=100.;b.cool=0.
 b.strike("strike")
 check(b.stamina==93. and b.melee_phase()>=0.,"Original legacy normal strike still spends 7")
 print("SLASH129_RESULT ",failures)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
