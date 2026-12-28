extends SceneTree
## Actual fresh story and physical Mara route; controlled late-stage flags
## separately exercise every archive page without pretending a new full run.
var g:Node3D
var failures:=0
var metres:=0.0
var max_step:=0.0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String)->bool:
 print(("MEMORY132_PASS " if ok else "MEMORY132_FAIL ")+msg)
 if not ok:failures+=1
 return ok
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func touch(btn:Control,drag:bool=false):
 var e:=InputEventScreenTouch.new();e.index=17;e.pressed=true;e.position=root.get_final_transform()*btn.get_global_rect().get_center()
 root.push_input(e,false);await frames(2)
 if drag:
  var d:=InputEventScreenDrag.new();d.index=17;d.relative=root.get_final_transform().basis_xform(Vector2(26,0));d.position=e.position+d.relative
  root.push_input(d,false);await frames(2);e.position=d.position
 e.pressed=false;root.push_input(e,false);await frames(6)
func walk(target:Vector3,within:float=.7)->bool:
 var old:Vector3=g.player_body.position
 var stuck:=0
 for i in range(1350):
  var p:Vector3=g.player_body.position
  var d:=Vector3(target.x-p.x,0,target.z-p.z)
  if d.length()<within:g.ui.joystick.reset();await frames(10);return true
  g.camera_yaw=atan2(-d.x,-d.z);g.smooth_yaw=g.camera_yaw
  g.ui.joystick.axis=Vector2(0.,-.78);g.ui.joystick.active_pointer=-1
  await physics_frame
  var step:float=Vector2(g.player_body.position.x-old.x,g.player_body.position.z-old.z).length()
  metres+=step;max_step=maxf(max_step,step);old=g.player_body.position
  if step>.8:g.ui.joystick.reset();return false
  if step<.001:stuck+=1
  else:stuck=0
  if stuck>100:g.ui.joystick.reset();return false
 g.ui.joystick.reset();return false
func road(z:float)->Vector3:
 return Vector3(g.realm.path_x(z),g.realm.road_y(z),z)
func follow_road(z:float)->bool:
 var current:float=g.hero.position.z
 if not await walk(road(current),.65):return false
 var direction:float=signf(z-current)
 while absf(z-current)>3.1:
  current+=direction*3.
  if not await walk(road(current),.65):return false
 return await walk(road(z),.65)
func room(x:float,z:float)->Vector3:
 return g.interiors.ROOM_DEFS["tavern"].center+Vector3(x,g.interiors.FLOOR_Y,z)
func fit()->bool:
 var u=g.ui
 return u.story_memory_title.get_visible_line_count()==u.story_memory_title.get_line_count() and u.story_memory_body.get_visible_line_count()==u.story_memory_body.get_line_count() and u.story_memory_number.get_visible_line_count()==u.story_memory_number.get_line_count()
func finish():
 print("MEMORY132_RESULT ",failures," actual_metres ",metres," max_step ",max_step)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 g.ui.request_start(false,false,false,true);g.ui.confirm_class();await frames(10);await touch(g.ui.action_buttons["talk"])
 var u=g.ui;var c=g.campaign
 u.open_overlay("map");await frames(6)
 if not check(u.story_memory_button.is_visible_in_tree() and u.story_memories.size()==1 and u.story_memories[0].title=="THE NAMELESS","Real initial Story only exposes the one earned origin memory"):await finish();return
 var objective:String=u.story_journal_objective.text;var yaw:float=g.camera_yaw
 var map_rect:Rect2=u.full_map.get_global_rect()
 await touch(u.story_memory_button)
 check(u.story_memories_open and u.story_memory_panel.is_visible_in_tree() and not u.story_journal_panel.visible and u.story_memory_title.text=="THE NAMELESS","Actual raw mobile tap opens earned memory instead of changing gameplay")
 check(not u.story_memory_panel.get_global_rect().intersects(map_rect) and map_rect==u.full_map.get_global_rect() and u.story_memory_prev.disabled and u.story_memory_next.disabled and fit(),"Archive fits old right margin without moving the map; single page boundaries disabled")
 await capture("01_first_memory")
 var em:=InputEventMouseButton.new();em.device=InputEvent.DEVICE_ID_EMULATION;em.button_index=MOUSE_BUTTON_LEFT;em.position=root.get_final_transform()*u.story_memory_button.get_global_rect().get_center();em.pressed=true
 root.push_input(em,false);await frames(2);em.pressed=false;root.push_input(em,false);await frames(2)
 check(u.story_memories_open,"Emulated mouse does not duplicate actual native memory tap")
 await touch(u.story_memory_button,true)
 check(u.story_memories_open and absf(g.camera_yaw-yaw)<.001 and not u.has_waypoint(),"Actual touch drag cancels archive activation and does not rotate camera or set GPS")
 await touch(u.story_memory_button)
 check(not u.story_memories_open and u.story_journal_panel.visible and u.story_journal_objective.text==objective,"Raw return restores current objective exactly")
 u.close_overlay()
 var door:Vector3=g.interiors.exit_spawn("tavern")
 if not check(await follow_road(door.z) and await walk(door,1.35),"Physical path from real awakening to original tavern"):await finish();return
 await touch(u.action_buttons["talk"])
 if not check(g.interior_kind=="tavern" and await walk(room(0.,-3.6),.6) and await walk(room(-1.9,-3.7),.65),"Actual raw door and physical approach to Mara"):await finish();return
 await touch(u.action_buttons["talk"])
 if not check(g.npc_dialogue.is_open() and g.npc_context.id=="tavernkeep" and g.npc_dialogue.choices.has("quest"),"Real Mara dialogue is available"):await finish();return
 await touch(g.npc_dialogue.choices["quest"])
 check(c.tavernkeeper and c.quest_id()=="riel","Actual raw Mara quest earned second memory")
 if g.npc_dialogue.choices.has("leave"):await touch(g.npc_dialogue.choices["leave"])
 if g.npc_dialogue.is_open():g._close_npc_dialogue()
 u.open_overlay("map");await frames(8)
 check(u.story_memories.size()==2 and u.story_memories[1].title=="MARA'S EMPTY CHAIR","Earned Mara memory appears only after real milestone, no future cards")
 await touch(u.story_memory_button)
 check(u.story_memory_index==1 and u.story_memory_title.text=="MARA'S EMPTY CHAIR" and fit(),"Archive opens latest earned memory, no text clipping")
 await capture("02_actual_mara_memory")
 await touch(u.story_memory_prev)
 check(u.story_memory_index==0 and u.story_memory_title.text=="THE NAMELESS" and u.story_memory_prev.disabled,"Raw Prev recalls actual origin and stops at start")
 await touch(u.story_memory_next)
 check(u.story_memory_index==1 and u.story_memory_next.disabled,"Raw Next reaches only existing earned memory, no spoiler")
 # Controlled late-phase presentation fixture: flags already used by the
 # real campaign, not a claim that these fights occurred in this test.
 c.riel=true;c.scouts=3;c.warriors=2;c.fiend=true;c.sigil=true;c.undead=2;c.elites=2;c.beacon=true
 c.story.debt_phase=c.story.Debt.COMPLETE
 c.warden=true;c.vespera=true;c.marrow=true;c.kaelen=true;c.regent=true;c.demon_ignis=true;c.demon_king=true
 c.story.witnesses={"keeper":true,"riel":true,"forge":true};c.story.oath="protect";c.ending="throne"
 var prior:Dictionary=c.story.save_state().duplicate(true)
 await frames(6)
 var known:Array[Dictionary]=u.story_memories
 check(known.size()==21 and known[-1].title=="THE IRON WITNESS" and known.filter(func(e):return e.title=="A DAWN WITHOUT NAMES" or e.title=="THE NAMES RETURN").is_empty(),"Full controlled archive contains only chosen ending, never other ending spoilers")
 var all_fit:=true
 u.story_memory_index=0;u._refresh_story_memory();await frames(3)
 for i in known.size():
  var ok:bool=fit() and u.story_memory_index==i
  if not ok:print("MEMORY132_LAYOUT ",i," actual ",u.story_memory_index," title ",u.story_memory_title.text," title lines ",u.story_memory_title.get_visible_line_count(),"/",u.story_memory_title.get_line_count()," body ",u.story_memory_body.get_visible_line_count(),"/",u.story_memory_body.get_line_count()," number ",u.story_memory_number.get_visible_line_count(),"/",u.story_memory_number.get_line_count())
  all_fit=all_fit and ok
  if i<known.size()-1:await touch(u.story_memory_next)
 check(all_fit and u.story_memory_index==known.size()-1 and u.story_memory_title.text=="THE IRON WITNESS","Every late archive page fits and raw Next reaches chosen epilogue")
 await capture("03_late_ending_memory")
 root.size=Vector2i(2048,922);await frames(8)
 var wide_fit:=true
 for i in known.size():
  wide_fit=wide_fit and fit()
  if i<known.size()-1:await touch(u.story_memory_prev)
 check(wide_fit and u.story_memory_index==0 and not u.story_memory_panel.get_global_rect().intersects(u.full_map.get_global_rect()),"All pages fit ultrawide; raw Prev and map remain independent")
 await capture("04_ultrawide_memory")
 check(c.story.save_state()==prior and c.ending=="throne","Reading all memories never mutates story, rewards or ending")
 u.close_overlay();u.open_overlay("map");await frames(5)
 check(not u.story_memories_open and u.story_journal_panel.visible,"Map reopen returns to current quest; archive is optional")
 c.chill=true;await frames(5)
 check(not u.story_memory_button.visible and not u.story_memory_panel.visible and not u.story_journal_panel.visible,"Chill keeps original map without story memories")
 c.chill=false;c.story.simple_knight=false;await frames(5)
 check(not u.story_memory_button.visible,"Legacy mode has no new archive controls")
 await finish()
