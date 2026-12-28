extends SceneTree
## Actual one-Knight exploration: raw More/Torch and guard, original
## hand rig and warm light; measured post-animation head and arm motion.
var g:Node3D
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func check(ok:bool,msg:String)->bool:
 print(("EXPLORE136_PASS " if ok else "EXPLORE136_FAIL ")+msg)
 if not ok:failures+=1
 return ok
func evt(b:Control,down:bool,i:int=17):
 var e:=InputEventScreenTouch.new();e.index=i;e.position=root.get_final_transform()*b.get_global_rect().get_center();e.pressed=down;root.push_input(e,false)
 await frames(3)
func tap(b:Control):
 await evt(b,true);await evt(b,false);await frames(7)
func scene():
 if is_instance_valid(g):g.queue_free();await process_frame
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(6)
func finish():
 print("EXPLORE136_RESULT ",failures)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 await scene()
 check(not g.hero.fallen_ready_visual and not is_instance_valid(g.hero.hero_attention) and not is_instance_valid(g.hero.hero_torch_pose),"Original legacy hero has no new modifiers")
 g.ui.request_start(false,false,false,true);g.ui.confirm_class();await frames(10)
 var h=g.hero
 if not check(h.fallen_ready_visual and is_instance_valid(h.hero_attention) and is_instance_valid(h.hero_torch_pose),"Actual single guided Knight has attention and optional torch rig"):await finish();return
 check(not h.hero_torch_pose.holding and not g.ui.action_buttons["torch"].visible,"Torch initially off, no additional live HUD button")
 await tap(g.ui.action_buttons["talk"])
 check(not g.resting,"Actual raw Talk stands at original bonfire")
 await tap(g.ui.action_buttons["arm_menu"])
 check(g.ui.action_buttons["torch"].visible and g.ui.arm_open,"Actual More reveals Torch")
 await tap(g.ui.action_buttons["torch"])
 await frames(20)
 if not check(g.torch_wanted and h.hero_torch_pose.holding and is_instance_valid(h.hero_torch_pose.grip),"Actual raw Torch enables original offhand item"):await finish();return
 var t=h.hero_torch_pose
 check(not t.shield.visible and t.grip.visible and t.lamp.visible and not t.lamp.shadow_enabled and t.lamp.omni_range<5.,"One local non-shadow warm torch replaces shield only while held")
 print("EXPLORE136_GRIP ",t.correction_count," wristError ",t.wrist_error," upDot ",t.torch_up_dot," scale ",t.wrist_scale)
 check(t.correction_count>0 and t.wrist_error<.035 and t.torch_up_dot>.82,"Actual left arm is solved into believable upright grip")
 await capture("01_torch_explore")
 # Actual camera orbit changes, no body turn from idle.
 var yaw:float=h.rotation.y
 g.camera_yaw=yaw+1.0;g.smooth_yaw=g.camera_yaw
 await frames(45)
 var look=h.hero_attention
 print("EXPLORE136_GAZE_A ",look.wanted_yaw," actual ",look.measured_yaw," frames ",look.modified_frames)
 check(absf(look.measured_yaw)>.18 and absf(look.measured_yaw)<=deg_to_rad(53.) and absf(angle_difference(h.rotation.y,yaw))<.04,"Actual head follows camera within bound without rotating stationary body")
 await capture("02_camera_look")
 g.camera_yaw=yaw-1.0;g.smooth_yaw=g.camera_yaw
 var first:float=look.measured_yaw
 await frames(45)
 print("EXPLORE136_GAZE_B ",look.wanted_yaw," actual ",look.measured_yaw)
 check(first*look.measured_yaw<0. and absf(look.measured_yaw)>.18,"Actual opposite camera orbit yields opposite neck/head turn")
 # Real physical movement with the optional torch, no stats or geometry edits.
 var origin:Vector3=g.player_body.position
 g.camera_yaw=h.rotation.y;g.smooth_yaw=g.camera_yaw
 g.ui.joystick.axis=Vector2(0.,-.62);g.ui.joystick.active_pointer=-1
 await frames(45)
 g.ui.joystick.reset();await frames(10)
 check(g.player_body.position.distance_to(origin)>.45 and t.holding and t.wrist_error<.04,"Actual physical walking and torch pose remain active")
 # Raw guard restores native shield and suppresses torch, no damage edits.
 await evt(g.ui.action_buttons["guard"],true,18);await frames(8)
 check(g.battle.guard and not t.holding and t.shield.visible and not t.grip.visible,"Actual raw guard immediately restores original shield")
 await evt(g.ui.action_buttons["guard"],false,18);await frames(18)
 check(not g.battle.guard and t.holding,"Guard release restores requested torch")
 # Another raw gear toggle extinguishes and restores the original shield.
 await tap(g.ui.action_buttons["arm_menu"]);await tap(g.ui.action_buttons["torch"]);await frames(10)
 check(not g.torch_wanted and not t.holding and t.shield.visible and not t.grip.visible,"Torch off restores unaltered original equipment")
 check(h.rig.skeleton.get_bone_count()==79 and h.weighted_melee.valid and h.foot_plant!=null,"Original skeleton, melee and foot planting intact")
 await scene()
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(12)
 check(g.campaign.chill and is_instance_valid(g.hero.hero_attention) and is_instance_valid(g.hero.hero_torch_pose) and not g.hero.hero_torch_pose.holding,"Real Chill has optional same Knight exploration, initially off")
 await finish()
