extends SceneTree
var g:Node3D
var battle:Node3D
var fail:=0
var gl:=false
var draws:Dictionary={"flask":0,"crew":0}
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("HUD157_PASS " if ok else "HUD157_FAIL ")+msg)
 if not ok:fail+=1
func same(p:Vector3,tr:float=18.,br:float=16.)->bool:
 battle.hero.position=p
 var pair:Array=battle.nearest_hud_pair(tr,br)
 return pair[0]==battle.nearest_boss(br) and pair[1]==battle.nearest(tr)
func sample(points:Array[Vector3],fast:bool)->Array:
 var ids:=PackedInt64Array();ids.resize(points.size()*2)
 var start:=Time.get_ticks_usec()
 for i in points.size():
  battle.hero.position=points[i]
  var boss:Node3D;var target:Node3D
  if fast:
   var pair:Array=battle.nearest_hud_pair(18.,16.);boss=pair[0];target=pair[1]
  else:boss=battle.nearest_boss(16.);target=battle.nearest(18.)
  ids[i*2]=boss.get_instance_id() if is_instance_valid(boss) else 0
  ids[i*2+1]=target.get_instance_id() if is_instance_valid(target) else 0
 return [Time.get_ticks_usec()-start,ids]
func render_tick():
 await process_frame;await RenderingServer.frame_post_draw
func capture(name:String):
 if gl:root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+name+".png")
func expected_goal()->String:
 var value:String=g.campaign.goal();var fragments:=value.split(" · ",false)
 return fragments[0]+" · "+fragments[1]+"\n"+" · ".join(fragments.slice(2)) if fragments.size()>=3 else value
func run():
 root.size=Vector2i(960,540);gl=not OS.get_environment("NPC_CAPTURE_DIR").is_empty()
 if gl:RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(8)
 g.ui.request_start(false,false,false,true);g.ui.confirm_class();await frames(18)
 battle=g.battle;g.realm.set_quality("medium",true);g.process_mode=Node.PROCESS_MODE_DISABLED
 check(g.campaign.story.simple_knight and not g.campaign.chill and battle.enemies.size()>20,"Actual original single Knight Story roster")
 var initial:Vector3=battle.hero.position;var original_ready:bool=battle.ai_budget_ready;var original_active:Dictionary=battle.active_ai.duplicate();var original_creator:bool=battle.creator_allowed;var orig_chill:bool=g.campaign.chill
 battle.ai_budget_ready=false;battle.creator_allowed=false
 var rng:=RandomNumberGenerator.new();rng.seed=1572026
 var hostile:Array[Vector3]=[];var points:Array[Vector3]=[];var source:Array[Vector3]=[]
 for a in battle.enemies:
  if is_instance_valid(a) and not a.dead and not battle._safe(a.position):source.append(a.position)
 if source.is_empty():quit(1);return
 for i in 2400:
  var p:Vector3=source[i%source.size()]+Vector3(rng.randf_range(-22.,22.),rng.randf_range(-3.,3.),rng.randf_range(-22.,22.))
  if battle._safe(p):p=source[i%source.size()]
  hostile.append(p);points.append(p)
 for i in 600:points.append(Vector3(rng.randf_range(-25.,25.),0.,rng.randf_range(-28.,50.)))
 var exact:=true
 for p in points:exact=exact and same(p)
 check(exact,"Actual hostile and sanctuary selection identical at 3000 sampled positions")
 var old:Array[float]=[];var fast:Array[float]=[];var parity:=true
 sample(hostile,true);sample(hostile,false)
 for i in 4:
  var a:Array;var b:Array
  if i%2==0:a=sample(hostile,true);b=sample(hostile,false)
  else:b=sample(hostile,false);a=sample(hostile,true)
  fast.append(a[0]);old.append(b[0]);parity=parity and a[1]==b[1]
 fast.sort();old.sort();print("HUD157_TIMING hostile_points ",hostile.size()," pair_us ",fast," separate_us ",old," enemies ",battle.enemies.size())
 check(parity and fast[2]<old[2],"Real combined hostile roster query exactly matches with lower median host CPU time")
 var safe_points:Array[Vector3]=[]
 for i in 2400:
  var z:float=rng.randf_range(-25.,38.);safe_points.append(Vector3(g.realm.path_x(z)+rng.randf_range(-8.,8.),g.realm.road_y(z),z))
 fast.clear();old.clear();parity=true
 for i in 4:
  var sa:Array;var sb:Array
  if i%2==0:sa=sample(safe_points,true);sb=sample(safe_points,false)
  else:sb=sample(safe_points,false);sa=sample(safe_points,true)
  fast.append(sa[0]);old.append(sb[0]);parity=parity and sa[1]==sb[1]
 fast.sort();old.sort();print("HUD157_SAFE_TIMING points ",safe_points.size()," pair_us ",fast," separate_us ",old)
 check(parity,"Sanctuary fast return preserves original null/target decisions")
 battle.ai_budget_ready=true;battle.active_ai.clear()
 for i in range(0,battle.enemies.size(),2):
  var a:Node3D=battle.enemies[i]
  if is_instance_valid(a):battle.active_ai[a.get_instance_id()]=true
 exact=true
 for i in range(0,points.size(),3):exact=exact and same(points[i])
 check(exact,"Existing active AI budget membership preserved exactly")
 g.campaign.chill=true;exact=true
 for i in range(0,points.size(),5):exact=exact and same(points[i])
 check(exact,"Chill target suppression matches original")
 g.campaign.chill=false;battle.ai_budget_ready=false;battle.creator_allowed=true
 var special:Node3D=null
 for a in battle.enemies:
  if is_instance_valid(a) and not a.dead and a.kind in battle.BOSS_KINDS:special=a;break
 check(is_instance_valid(special),"Actual original boss supports Creator-radius test")
 if special:
  var old_pos:Vector3=special.position;var had:bool=special.has_meta("creator_actor");var meta:Variant=special.get_meta("creator_actor",false)
  var safe:=Vector3(g.realm.path_x(12.),g.realm.road_y(12.),12.);special.position=safe+Vector3(17.,0.,0.);special.set_meta("creator_actor",true)
  var pass_creator:bool=same(safe) and battle.nearest_hud_pair()[0]==null and battle.nearest_hud_pair()[1]!=null
  for dist in [15.999,16.,16.001,17.999,18.,18.001]:
   special.position=safe+Vector3(dist,0.,0.);pass_creator=pass_creator and same(safe)
  check(pass_creator,"Original independent 16m boss and 18m Creator target gates incl strict radius boundaries")
  special.position=old_pos
  if had:special.set_meta("creator_actor",meta)
  else:special.remove_meta("creator_actor")
 battle.hero.position=initial;battle.ai_budget_ready=original_ready;battle.active_ai=original_active;battle.creator_allowed=original_creator;g.campaign.chill=orig_chill
 var ui=g.ui;ui.refresh(g.campaign,battle,"HUD audit");check(ui.quest.text==expected_goal(),"Original objective formatting exact")
 var prior_stage:int=g.campaign.story.awakening_stage;g.campaign.story.awakening_stage=1 if prior_stage!=1 else 2;ui.refresh(g.campaign,battle,"HUD audit");var goal_change:bool=ui.quest.text==expected_goal();g.campaign.story.awakening_stage=prior_stage;ui.refresh(g.campaign,battle,"HUD audit");check(goal_change and ui.quest.text==expected_goal(),"Immediate story objective updates and restoration")
 var flask:Control=ui.action_buttons["flask"];var crew:Control=ui.action_buttons["crew"]
 ui.set_flasks(3);ui.set_progress_level(1,0,1);check(flask.secondary=="×3" and crew.secondary=="CAP 1","Exact initial original control captions")
 var prior_arm:bool=ui.arm_open;var prior_rest:bool=ui.rest_context;ui.set_resting(false);ui.set_arm_menu(true)
 check(flask.is_visible_in_tree() and crew.is_visible_in_tree(),"Actual original mobile Gear panel controls visible")
 if gl:
  flask.draw.connect(func():draws.flask+=1);crew.draw.connect(func():draws.crew+=1)
  RenderingServer.render_loop_enabled=true;await render_tick();await render_tick();draws={"flask":0,"crew":0}
  for i in 12:
   flask.secondary="×3";flask.queue_redraw();crew.secondary="CAP 1";crew.queue_redraw();await render_tick()
  var before:Dictionary=draws.duplicate();await capture("00_original_controls");draws={"flask":0,"crew":0}
  for i in 12:ui.set_flasks(3);ui.set_progress_level(1,0,1);await render_tick()
  var after:Dictionary=draws.duplicate();await capture("01_cached_controls")
  print("HUD157_REDRAWS before ",before," after ",after)
  check(before.flask>=10 and before.crew>=10 and after.flask==0 and after.crew==0,"Actual native CanvasItem draw signals eliminate redundant identical control repaint")
  draws={"flask":0,"crew":0};ui.set_flasks(2);ui.set_progress_level(1,0,2);await render_tick();await render_tick()
  check(draws.flask>=1 and draws.crew>=1,"Changed actual control captions trigger immediate redraw")
 else:ui.set_flasks(2);ui.set_progress_level(1,0,2)
 check(flask.secondary=="×2" and crew.secondary=="CAP 2","Changed original captions visible to HUD same tick")
 await capture("02_changed_controls")
 ui.set_arm_menu(prior_arm);ui.set_resting(prior_rest);ui.set_flasks(battle.flasks);ui.set_progress_level(battle.player_level,battle.experience,battle.party_capacity())
 print("HUD157_RESULT ",fail);RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(fail)
