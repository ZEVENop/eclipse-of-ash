extends SceneTree
var g:Node3D
var errors:=0
func _initialize():call_deferred("run")
func frames(n:int):for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("MANTLE142_PASS " if ok else "MANTLE142_FAIL ")+msg)
 if not ok:errors+=1
func capture(name:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true;await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+name+".png")
 RenderingServer.render_loop_enabled=false
func cf(m:RefCounted)->float:return m.cape.get_blend_shape_value(m.right_index)-m.cape.get_blend_shape_value(m.left_index)
func sample_turn(m:RefCounted,axis:Vector2,n:int)->Vector4:
 g.ui.joystick.axis=axis;g.ui.joystick.active_pointer=-1
 var min_s:=0.;var max_s:=0.;var min_rate:=0.;var max_rate:=0.
 for i in range(n):
  await physics_frame
  var s:float=cf(m)
  min_s=minf(min_s,s);max_s=maxf(max_s,s)
  min_rate=minf(min_rate,m.rate);max_rate=maxf(max_rate,m.rate)
 return Vector4(min_s,max_s,min_rate,max_rate)
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(10)
 check(g.hero.knight_mantle.get_script().resource_path.ends_with("knight_mantle_v38.gd"),"Legacy mantle class and original behavior untouched")
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(14)
 var h:Node3D=g.hero;var m:RefCounted=h.knight_mantle
 check(h.fallen_ready_visual and m.get_script().resource_path.ends_with("fallen_mantle_motion_v142.gd"),"Actual Simple Chill selects Fallen cloth inertia controller")
 check(m.cape.mesh.get_blend_shape_count()==3 and h.rig.skeleton.get_bone_count()==79 and h.weighted_melee.valid and h.foot_plant!=null,"Original three native morphs, skeleton, melee and feet intact")
 if g.resting:g._end_rest()
 # Actual initial safe trail, no teleport within movement control sequence.
 g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=.13;g.smooth_pitch=.13
 g.realm.day_night.set_hour(15.5);g.realm.day_night.set_cycle_enabled(false)
 var origin:Vector3=g.player_body.position
 var start_trail:float=m.trail
 var f:=await sample_turn(m,Vector2(0.,-.8),70)
 var traveled:float=g.player_body.position.distance_to(origin)
 check(traveled>.9 and m.trail>start_trail+.04,"Actual continuous joystick walk raises free cloth without movement changes")
 await capture("01_walk")
 var a:=await sample_turn(m,Vector2(.85,0.),14)
 print("MANTLE142_RIGHT ",a)
 check(a.w>.0 or a.z<-.2,"Actual turn generated body yaw rate")
 check(a.y>.11 and a.z<-.70,"Cloth trails against actual rightward yaw")
 await capture("02_actual_right_turn")
 await sample_turn(m,Vector2(.85,0.),18)
 var b:=await sample_turn(m,Vector2(-.85,0.),20)
 print("MANTLE142_LEFT ",b)
 check(b.x<-.11 and b.w>.70,"Cloth reverses on actual opposite turn")
 await capture("03_actual_left_turn")
 g.ui.joystick.reset();await frames(100)
 print("MANTLE142_SETTLED ",m.trail," ",m.sway," pos ",g.player_body.position)
 check(m.trail<.105 and absf(m.sway)<.13 and absf(m.rate)<.12,"Inertia settles naturally when movement stops")
 h.set_seated_wardrobe(true)
 check(not m.cape.visible and m.trail==0. and m.sway==0.,"Existing seated folded wardrobe resets dynamic cloth")
 h.set_seated_wardrobe(false)
 check(m.cape.visible,"Standing restores the same skinned cape")
 # A teleport/reset cannot inject unbounded turning impulses.
 m.set_motion(Vector3(100.,0.,100.),1.2);m.tick(1./60.,0.,false)
 check(absf(m.rate)<.001 and absf(m.trail)<.10 and absf(m.sway)<.10,"Discontinuity resets sample instead of violent cloth impulse")
 print("MANTLE142_RESULT ",errors)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(errors)
