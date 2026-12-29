extends SceneTree
var g:Node3D
var failed:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("KGAIT164_PASS " if ok else "KGAIT164_FAIL ")+msg)
 if not ok:failed+=1
func frames(n:int):
 for i in n:await physics_frame
func metrics(a:Node3D,speed:float,cadence:Array)->Dictionary:
 a.position=Vector3.ZERO
 a.foot_plant.reset_locks();a.foot_plant.contact_count=0;a.foot_plant.before_error_sum=0.;a.foot_plant.after_error_sum=0.;a.foot_plant.correction_peak=0.
 a.rig.release_action();a.rig.locomotion(speed,1.85,5.5);a.rig.player.advance(.22)
 var t:=0.;var i:=0
 while t<3.-.0001:
  var dt:float=minf(float(cadence[i%cadence.size()]),3.-t)
  a.position.z-=speed*dt
  a.rig.frame_dt=dt
  a.rig.locomotion(speed,1.85,5.5)
  a.rig.player.advance(dt);a.rig.skeleton.force_update_all_bone_transforms()
  a.foot_plant._process_modification()
  t+=dt;i+=1
 var n:int=a.foot_plant.contact_count
 return {"contacts":n,"before":a.foot_plant.before_error_sum/maxi(n,1),"after":a.foot_plant.after_error_sum/maxi(n,1),"ratio":a.foot_plant.after_error_sum/maxf(a.foot_plant.before_error_sum,.0001),"correction":a.foot_plant.correction_peak,"metres":-a.position.z}
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func capture_front(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 var camera:Camera3D=g.camera
 var original:Transform3D=camera.global_transform
 var fov:float=camera.fov
 g.process_mode=Node.PROCESS_MODE_DISABLED
 var focus:Vector3=g.hero.global_position+Vector3.UP*.94
 var f:Vector3=-g.hero.global_basis.z.normalized();var side:Vector3=g.hero.global_basis.x.normalized()
 camera.fov=40.
 camera.global_position=focus+f*2.8+side*.95+Vector3.UP*.2
 camera.look_at(focus)
 await capture(tag)
 camera.global_transform=original;camera.fov=fov
 g.process_mode=Node.PROCESS_MODE_INHERIT
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 var a:Node3D=load("res://combat/actor.gd").new();root.add_child(a)
 a.configure("res://assets/actors/player_v22/fallen_knight.glb","hero",100.,Vector3.ZERO)
 a.foot_plant_enabled=true
 var old:Dictionary=a.rig.clips.duplicate()
 var old_masks:Dictionary=a.foot_plant.masks.duplicate()
 var previous:Dictionary={}
 for speed in [1.85,5.5]:
  for cadence in [[1./60.],[1./30.],[1./80.,1./40.,1./50.,1./28.]]:
   var key:=str(speed)+str(cadence)
   previous[key]=metrics(a,speed,cadence)
 check(preload("res://combat/astra_knight_locomotion_v164.gd").apply(a),"Two original-bone clips apply to actual unchanged original Knight")
 check(a.rig.skeleton.get_bone_count()==79 and a.foot_plant.masks.size()==4 and old_masks!=a.foot_plant.masks,"Actual contact masks recomputed from new gait")
 var only:=true
 for k in old:
  if k not in ["walk","run"] and old[k]!=a.rig.clips[k]:only=false
 check(only and a.rig.player.has_animation(old.walk) and a.rig.player.has_animation(old.run),"Only walk and run mapping changed; all original animation states and clips stay")
 for speed in [1.85,5.5]:
  for cadence in [[1./60.],[1./30.],[1./80.,1./40.,1./50.,1./28.]]:
   var key:=str(speed)+str(cadence)
   var m:=metrics(a,speed,cadence)
   print("KGAIT164_METRIC ",key," old ",previous[key]," new ",m)
   check(m.contacts>20 and m.ratio<(.68 if speed<2. else .48) and absf(m.metres-speed*3.)<.002 and m.correction<.17,"Actual gait correction with identical physical travel "+key)
 a.queue_free();await process_frame
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(12);g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(20)
 check(g.campaign.story.simple_knight and g.campaign.chill and str(g.hero.rig.animation_for("walk"))=="astra_knight_locomotion/walk","Normal Simple Chill selects new gait")
 var z:=14.;g._teleport(Vector3(g.realm.path_x(z),g.realm.road_y(z)+.08,z));g.camera_yaw=0.;g.smooth_yaw=0.;await frames(15)
 var p:Vector3=g.player_body.position
 g.ui.joystick.active_pointer=-1;g.ui.joystick.axis=Vector2(0.,-.65);await frames(75)
 check(g.hero.rig.current_state=="walk" and g.hero.rig.player.current_animation=="astra_knight_locomotion/walk" and g.player_body.position.distance_to(p)>1. and g.grounded,"Actual TPP physical walking uses new animation")
 await capture("walk")
 await capture_front("walk_front")
 p=g.player_body.position;g.ui.joystick.locked=true;g.ui.joystick.axis=Vector2(0.,-1.);await frames(75)
 check(g.hero.rig.current_state=="run" and g.hero.rig.player.current_animation=="astra_knight_locomotion/run" and g.player_body.position.distance_to(p)>3. and g.grounded,"Actual TPP physical sprint uses new animation")
 await capture("run")
 await capture_front("run_front")
 g.ui.joystick.reset();await frames(12)
 g.action("sheathe");await frames(10)
 g.action("view")
 p=g.player_body.position;g.ui.joystick.active_pointer=-1;g.ui.joystick.axis=Vector2(0.,-.65);await frames(70)
 check(g.first_person and not g.hero.sword_sheathed and is_instance_valid(g.view_weapon) and g.view_weapon.visible and g.hero.rig.current_state=="walk" and g.player_body.position.distance_to(p)>.8,"Actual first-person physical walk with drawn original view weapon")
 await capture("fpp")
 g.ui.joystick.reset();await frames(12)
 g.campaign.story.simple_knight=false;g.campaign.story.guided_start=false;g._select_class("swordsman");await frames(4)
 check(g.hero.visual.scene_file_path.ends_with("hero_rigged.glb") and not g.hero.rig.player.has_animation_library("astra_knight_locomotion"),"Legacy original Knight gait unaffected")
 print("KGAIT164_RESULT ",failed)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failed)
