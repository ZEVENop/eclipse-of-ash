extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(v:bool,description:String)->void:
 print(("SMOOTH21_PASS " if v else "SMOOTH21_FAIL ")+description)
 if not v: failures+=1
func run():
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 await process_frame
 g.start_game(false,false)
 g.set_physics_process(false)
 var r=g.realm
 r.quality="medium";r.mobile_scene=true;r._apply_mobile_render_target();r._apply_perf_tier()
 check(is_equal_approx(root.scaling_3d_scale,.8) and Engine.max_fps==60,"Starts medium at fast 3D scale and 60fps target")
 for i in 2:r._evaluate_perf_fps(45)
 check(r.perf_tier==2 and is_equal_approx(root.scaling_3d_scale,.7) and not r.moon_light.shadow_enabled,"Sustained low FPS lowers 3D cost before lowering frame target")
 for i in 2:r._evaluate_perf_fps(38)
 check(r.perf_tier==3 and is_equal_approx(root.scaling_3d_scale,.6) and Engine.max_fps==60,"Lowest 3D tier still aims at 60")
 for i in 5:r._evaluate_perf_fps(35)
 check(r.perf_tier==4 and Engine.max_fps==30 and r.perf_30_hold,"Persistent overload switches to stable 30fps for session")
 for i in 20:r._evaluate_perf_fps(30)
 check(r.perf_tier==4 and Engine.max_fps==30,"Stable fallback does not oscillate")
 r.set_quality("medium");r.mobile_scene=true;r._apply_mobile_render_target();r._apply_perf_tier()
 for i in 12:r._evaluate_perf_fps(60)
 check(r.perf_tier==0 and Engine.max_fps==60 and is_equal_approx(root.scaling_3d_scale,.9) and r.moon_light.shadow_enabled,"Quality recovers after 12 stable seconds; user reset can retry 60")
 r.quality="high";r._apply_mobile_render_target()
 check(is_equal_approx(root.scaling_3d_scale,1.) and root.content_scale_mode==Window.CONTENT_SCALE_MODE_CANVAS_ITEMS,"High quality still native")
 Engine.max_fps=0
 var b=g.battle
 b.creator_allowed=true;b.creator_one_hit=false
 var p:Vector3=g.hero.position
 var a:Node3D=b.spawn_creator_monster("goblin_scout","BudgetTest",Transform3D(Basis.IDENTITY,p+Vector3(0,0,-4)),"surface")
 b._refresh_active_ai(false)
 var before:int=b.ai_selection_runs
 for i in 60:b.update(1./60.)
 check(b.ai_selection_runs-before<=12 and b.ai_selection_runs-before>=7,"Combat selection capped near 10Hz while full physics combat runs")
 check(is_instance_valid(a) and b.active_ai.size()<=10,"Actual Creator actor retained and 10 combat cap enforced")
 g._teleport(Vector3(-154,6.5,-95))
 var prev:int=b.ai_selection_runs
 b.update(1./60.)
 check(b.ai_selection_runs>prev,"Teleport immediately refreshes AI selection")
 g._teleport(b.wild_camps[0].position)
 b.campaign.chill=false;b.survival_mode=false;b.demon_active=false
 b._sync_wilderness(true)
 var queued:int=b.wild_spawn_queue.size()
 var members:int=0
 for group in b.wild_active.values():members+=group.size()
 b._tick_wild_spawn()
 var afterward:int=0
 for group in b.wild_active.values():afterward+=group.size()
 check(queued>0 and afterward-members<=1,"Real wilderness spawn queue creates at most one actor per tick")
 for i in 10:b._tick_wild_spawn()
 check(b.wild_spawn_queue.is_empty(),"Queued camp finishes promptly")
 print("SMOOTH21_RESULT ",failures)
 g.queue_free();await process_frame
 quit(failures)
