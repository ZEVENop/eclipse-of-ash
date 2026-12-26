extends SceneTree
## Native ordinary player route through normal menu and physical player input.
## No demo, teleport, Creator, artificial spawn, actor movement or invulnerability.
var failures:=0
var out:=""
var baseline:=false
var survival_mode:=false
var route_moved:=0.
var stale_distance:=0.
var exact_distance:=0.
var visible_ground:=0
var max_spawned:=0
var safe_before:=true
var wild_seen:=false
var live_target_seen:=false
var first_map_done:=false
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
 print(("ENCOUNTER70_PASS " if ok else "ENCOUNTER70_FAIL ")+label)
 if not ok:failures+=1
func frames(n:int):
 for i in range(n):await physics_frame
func key(code:int,down:bool):
 var ev:=InputEventKey.new();ev.keycode=code;ev.physical_keycode=code;ev.pressed=down;Input.parse_input_event(ev);Input.flush_buffered_events()
func capture(g:Node3D,name_:String):
 if out.is_empty():return
 RenderingServer.render_loop_enabled=true
 for i in range(3):
  await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(out+"/"+name_+".png")
 RenderingServer.render_loop_enabled=false
func objective_metrics(g:Node3D):
 var expected:=Vector3.INF
 var best:=INF
 var old:=Vector3.INF
 var old_dist:=INF
 for i in range(g.survival.districts.size()):
  var d:Dictionary=g.survival.districts[i]
  for j in range(d.positions.size()):
   var id:="%d:%d"%[i,j]
   if g.survival.defeated.has(id):continue
   var p:Vector3=d.positions[j].position
   var dist:float=g.hero.position.distance_squared_to(p)
   if dist<old_dist:old_dist=dist;old=p
   for actor in g.survival.loaded.get(i,[]):
    if is_instance_valid(actor) and str(actor.get_meta("survival_id",""))==id:
     p=Vector3.INF if actor.dead else actor.position
     break
   if not p.is_finite():continue
   var flat:=Vector2(p.x-g.hero.position.x,p.z-g.hero.position.z).length_squared()
   if flat<best:best=flat;expected=p
 if not expected.is_finite():return
 var goal:Vector3=g.survival.target_position()
 stale_distance=maxf(stale_distance,old.distance_to(expected))
 exact_distance=maxf(exact_distance,goal.distance_to(expected))
 if old.distance_to(expected)>.75:live_target_seen=true
func sample(g:Node3D,tag:String):
 var near:Array=[]
 var ground:=0
 for a in g.battle.enemies:
  if not is_instance_valid(a) or a.dead or not a.visible:continue
  var d:float=Vector2(a.position.x,a.position.z).distance_to(Vector2(g.hero.position.x,g.hero.position.z))
  if d>32.:continue
  if not a.has_meta("flight") and not a.get_meta("survival_sky",false) and not g.battle._is_sky_actor(a):ground+=1
  if a.has_meta("survival_field"):wild_seen=true
  near.append([str(a.get_meta("roster_id","")),snappedf(d,.1)])
 visible_ground=maxi(visible_ground,ground)
 max_spawned=maxi(max_spawned,g.battle.active_ai.size())
 if not survival_mode and g.battle._safe(g.hero.position) and ground>0:safe_before=false
 if survival_mode:objective_metrics(g)
 print("ENCOUNTER70_METRIC ",tag," hero=",g.hero.position," safe=",g.battle._safe(g.hero.position)," near=",near," HP=",g.battle.health," stale=",stale_distance," error=",exact_distance)
func map_test(g:Node3D):
 g.ui.open_overlay("map");await frames(3)
 g.ui.full_map._switch_page(2)
 await capture(g,"map")
 var rows:Array=g.ui.full_map._encounter_pins()
 var names:Array=[]
 for pin in rows:names.append(str(pin.name))
 print("ENCOUNTER70_METRIC map rows ",names)
 if survival_mode:
  if not baseline:
   check(rows.size()==10,"all five infected settlements and five graves in native map")
   check(g.ui.full_map.survival_map and g.ui.mini_map.survival_map,"both maps use actual survival objectives")
   var sum:=0
   for pin in rows:
    check(pin.get("survival_objective",false) and pin.remaining>=1,"only living objective "+str(pin.name))
    sum+=int(pin.remaining)
   check(sum==g.survival.total_infected(),"map remaining count matches actual district objective")
   for pin in g.ui.full_map._display_pins():
    check(not g.ui.full_map._pin_kind(pin) in ["boss","dragon","frost","camp","portal"],"no removed campaign encounter pin "+str(pin.name))
   g.ui.full_map.select_pin(rows[0]);check(g.ui.has_waypoint() and g.ui.selected_destination==str(rows[0].name),"actual map pin establishes GPS")
   g.ui.clear_waypoint()
  else:check(rows.size()>10,"baseline has stale campaign encounter rows")
 else:
  check(rows.size()>10 and "Valley Fiend · Story Boss" in names,"normal campaign retains authored boss locations")
 g.ui.close_overlay();await frames(3)
func run():
 baseline="--baseline" in OS.get_cmdline_user_args()
 survival_mode="--survival" in OS.get_cmdline_user_args()
 out=OS.get_environment("ENCOUNTER_CAPTURE_OUT")
 RenderingServer.render_loop_enabled=out.is_empty()
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(10)
 g.ui.request_start(false,true,survival_mode);g.ui.confirm_class();await frames(3)
 if g.mode=="intro":g.ui.skip_intro.emit()
 await frames(70)
 check(g.mode=="play" and not g.creator_build and g.survival.active==survival_mode,"ordinary New Game and class selection; no Creator")
 var start:Vector3=g.hero.position
 sample(g,"start")
 await map_test(g)
 key(KEY_W,true);key(KEY_CTRL,true)
 var last:Vector3=g.hero.position
 var blocked:=0
 var detour:=0.
 var goal_z:float=-66. if survival_mode else -88.
 for i in range(1600):
  var p:Vector3=g.hero.position
  var target_z:float=maxf(goal_z-2.,p.z-4.0)
  if i%60==0 and i>0:
   if p.distance_to(last)<.5:
    blocked+=1;detour=2.5 if detour<=0. else -2.5
   else:blocked=0;detour=move_toward(detour,0.,1.25)
   last=p
  var target_x:float=g.realm.path_x(target_z)+detour
  # Normal camera orientation, actual key-press movement through player body.
  var dir:=Vector2(target_x-p.x,target_z-p.z).normalized()
  g.camera_yaw=atan2(-dir.x,-dir.y);g.smooth_yaw=g.camera_yaw
  await physics_frame
  if i%60==0:sample(g,"frame %d"%i)
  if i%60==0 and not first_map_done and (live_target_seen if survival_mode else not g.battle._safe(g.hero.position)):
   await capture(g,"encounter");first_map_done=true
  if g.hero.position.z<goal_z or g.fall_death_timer>0.:break
 key(KEY_W,false);key(KEY_CTRL,false);await frames(3)
 sample(g,"end")
 await capture(g,"wilds")
 route_moved=start.z-g.hero.position.z
 check(route_moved>45.,"continuous physical road travel %.1fm"%route_moved)
 check(max_spawned<=g.battle.ACTIVE_AI_LIMIT,"same existing AI cap")
 check(visible_ground>=1,"encountered native visible ground monsters: "+str(visible_ground))
 if survival_mode:
  check(live_target_seen,"real wandering infected moved from old GPS anchor %.2fm"%stale_distance)
  if not baseline:check(exact_distance<.01,"objective follows living target within exact native position")
  else:check(exact_distance>.75,"old actual position mismatch reproduced")
  if route_moved>55.:check(wild_seen,"encountered field enemies in authentic wilderness")
 else:
  check(safe_before,"zero visible ground hostiles while inside Thornwick sanctuary")
 print("ENCOUNTER70_RESULT ",failures," moved=",route_moved," stale=",stale_distance," actual_error=",exact_distance," wild=",wild_seen)
 g.queue_free();await process_frame;quit(failures)
