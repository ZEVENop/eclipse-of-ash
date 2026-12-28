extends SceneTree
## Isolated QA data only. Exercises the real title buttons, physical Chill
## movement and bonfire interaction, two independent Continue routes, and migration.
const Slots=preload("res://core/checkpoint_slots.gd")
var g:Node3D
var failures:=0
var metres:=0.0
var max_step:=0.0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String)->bool:
 print(("SLOTS130_PASS " if ok else "SLOTS130_FAIL ")+msg)
 if not ok:failures+=1
 return ok
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func button(text:String)->Button:
 for n in g.ui.menu.find_children("*","Button",true,false):
  if n.text==text:return n
 return null
func touch(b:Control):
 var e:=InputEventScreenTouch.new();e.index=17;e.position=root.get_final_transform()*b.get_global_rect().get_center();e.pressed=true
 root.push_input(e,false);await frames(2);e.pressed=false;root.push_input(e,false);await frames(8)
func scene():
 if is_instance_valid(g):g.queue_free();await process_frame
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(6)
func data(path:String)->Dictionary:
 var d=JSON.parse_string(FileAccess.get_file_as_string(path))
 return d if d is Dictionary else {}
func layout_ok()->bool:
 var r:Rect2=g.ui.chill_continue_button.get_global_rect()
 var other:Button=button("CHILL  ·  WALK THE FORGOTTEN REALM")
 var f:Font=other.get_theme_font("font")
 var width:float=f.get_string_size(other.text,HORIZONTAL_ALIGNMENT_LEFT,-1,other.get_theme_font_size("font_size")).x
 return g.ui.menu.get_viewport_rect().encloses(r) and not r.intersects(other.get_global_rect()) and width<=other.size.x-12
func walk_to(target:Vector3,within:float)->bool:
 var old:Vector3=g.player_body.position
 var stopped:=0
 for i in range(900):
  var p:Vector3=g.player_body.position
  var d:=Vector3(target.x-p.x,0,target.z-p.z)
  if d.length()<within:g.ui.joystick.reset();await frames(12);return true
  g.camera_yaw=atan2(-d.x,-d.z);g.smooth_yaw=g.camera_yaw
  g.ui.joystick.axis=Vector2(0.,-.78);g.ui.joystick.active_pointer=-1
  await physics_frame
  var step:float=Vector2(g.player_body.position.x-old.x,g.player_body.position.z-old.z).length()
  metres+=step;max_step=maxf(max_step,step);old=g.player_body.position
  if step>.8:g.ui.joystick.reset();return false
  if step<.001:stopped+=1
  else:stopped=0
  if stopped>100:g.ui.joystick.reset();return false
 g.ui.joystick.reset();return false
func put(path:String,bytes:PackedByteArray):
 var f:=FileAccess.open(path,FileAccess.WRITE);f.store_buffer(bytes);f.close()
func finish():
 print("SLOTS130_RESULT ",failures," physical_metres ",metres," max_step ",max_step)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 await scene()
 if not check(g.ui.continue_button.disabled and g.ui.chill_continue_button.disabled and g.ui.survival_continue_button.disabled,"All independent slots initially disabled"):await finish();return
 button("NEW GAME  ·  STORY MISSION").pressed.emit();g.ui.confirm_class();await frames(10)
 await touch(g.ui.action_buttons["talk"])
 var story:=FileAccess.get_file_as_bytes(Slots.STORY)
 var sd:=data(Slots.STORY)
 check(sd.get("story",{}).get("awakening_stage")==2 and sd.get("chill")==false and not story.is_empty(),"Genuine Story awaken/stand saves its own checkpoint")
 await scene()
 check(not g.ui.continue_button.disabled and g.ui.chill_continue_button.disabled,"Only Story Continue enabled")
 button("CHILL  ·  WALK THE FORGOTTEN REALM").pressed.emit();g.ui.confirm_class();await frames(10)
 var fire:Node3D=g.bonfires[0]
 var road:=Vector3(g.realm.path_x(11.),g.realm.road_y(11.),11.)
 var success:bool=await walk_to(road,.65)
 if success:success=await walk_to(fire.position,2.5)
 if not check(success and g._near_bonfire()==fire and metres>4. and max_step<.8,"Genuine physical Chill route reaches original Thornwick bonfire"):print("SLOTS130_ROUTE ",g.player_body.position," fire ",fire.position);await finish();return
 await capture("01_chill_bonfire_talk")
 await touch(g.ui.action_buttons["talk"])
 check(g.resting and g.rest_fire==fire and g.campaign.chill,"Real raw Talk rests in original Chill bonfire")
 var chill:=FileAccess.get_file_as_bytes(Slots.CHILL)
 var cd:=data(Slots.CHILL)
 check(cd.get("chill")==true and cd.get("story",{}).get("simple_knight")==true and FileAccess.get_file_as_bytes(Slots.STORY)==story,"Chill writes separate file; Story remains byte-identical")
 await capture("02_chill_rest")
 await scene()
 check(not g.ui.continue_button.disabled and not g.ui.chill_continue_button.disabled and g.ui.survival_continue_button.disabled,"Both correct title Continue controls enabled independently")
 check(layout_ok(),"Distinct readable 16:9 menu controls")
 await capture("03_both_continue")
 root.size=Vector2i(2048,922);await frames(6)
 check(layout_ok(),"Distinct readable ultrawide menu controls")
 await capture("04_both_continue_wide")
 g.ui.chill_continue_button.pressed.emit();await frames(8)
 check(g.mode=="play" and g.campaign.chill and g.campaign.story.simple_knight and g.hero.visual.scene_file_path.ends_with("/fallen_knight.glb") and g.player_body.position.distance_to(Vector3(cd.x,cd.y,cd.z))<.35 and g.battle.active_ai.is_empty(),"Actual Chill Continue restores same Knight, position and peaceful mode")
 check(FileAccess.get_file_as_bytes(Slots.STORY)==story,"Chill Continue leaves Story exactly unchanged")
 await capture("05_chill_continue")
 await scene()
 g.ui.continue_button.pressed.emit();await frames(8)
 check(g.mode=="play" and not g.campaign.chill and not g.resting and g.campaign.story.awakening_stage==2 and g.campaign.goal().contains("Mara"),"Actual Story Continue restores genuine story progress")
 check(FileAccess.get_file_as_bytes(Slots.CHILL)==chill,"Story Continue leaves Chill exactly unchanged")
 await capture("06_story_continue")
 # Simulate the old single slot using the ACTUAL Chill checkpoint generated above.
 # Only this test's isolated user directory is affected.
 DirAccess.remove_absolute(ProjectSettings.globalize_path(Slots.CHILL))
 for slot in [Slots.STORY,Slots.CHILL]:
  if FileAccess.file_exists(slot+Slots.PREVIOUS):DirAccess.remove_absolute(ProjectSettings.globalize_path(slot+Slots.PREVIOUS))
 put(Slots.STORY,chill)
 await scene()
 check(g.ui.continue_button.disabled and not g.ui.chill_continue_button.disabled and Slots.legacy_chill(),"Old shared Chill save is correctly recognized on title")
 g.ui.chill_continue_button.pressed.emit();await frames(8)
 check(g.campaign.chill and FileAccess.get_file_as_bytes(Slots.CHILL)==chill and FileAccess.get_file_as_bytes(Slots.STORY)==chill,"Legacy Chill Continue migrates exact original bytes without changing source")
 # Test the alternate migration path: starting Story directly without continuing Chill first.
 DirAccess.remove_absolute(ProjectSettings.globalize_path(Slots.CHILL))
 await scene()
 button("NEW GAME  ·  STORY MISSION").pressed.emit();g.ui.confirm_class();await frames(10)
 check(g.resting and not g.campaign.chill and g.campaign.story.awakening_stage==1 and data(Slots.STORY).get("chill")==false and FileAccess.get_file_as_bytes(Slots.CHILL)==chill,"New Story preserves old Chill first, then records new story checkpoint")
 await finish()
