extends SceneTree
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("DUEL80_PASS " if ok else "DUEL80_FAIL ")+msg)
 if not ok:failures+=1
func settle(g:Node3D,n:int=75):
 for i in n:g._update_camera(.016)
func capture(name_:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+name_+".png")
 RenderingServer.render_loop_enabled=false
func run()->void:
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.campaign.story.guided_start=true
 g.start_game(false,false);g.set_physics_process(false);g._select_class("swordsman");await physics_frame
 var z:float=-87.
 var p:=Vector3(g.realm.path_x(z),g.realm.road_y(z),z)
 g._teleport(p);await physics_frame
 p=g.hero.position
 var b:Node3D=g.battle
 # Test-only isolation: no unrelated enemy can obscure the actual duel.
 for a in b.enemies:
  if is_instance_valid(a) and a.position.distance_to(p)<10.:
   a.position.x+=28.;a.hide()
 var target:Vector3=p+Vector3(0.,0.,-1.65)
 target.y=g._floor_y(target)
 var enemy:Node3D=b.spawn_roster("armored_hobgoblin",target)
 if not is_instance_valid(enemy):quit(1);return
 enemy.rotation.y=PI;b._refresh_active_ai(false);enemy.show();print("DUEL80_ACTORS hero ",g.hero.visual.scene_file_path," enemy_pos ",enemy.position," visible ",enemy.visible)
 g.hero.rotation.y=0.;g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=0.;g.smooth_pitch=0.
 g.realm.day_night.set_hour(16.);g.realm.update_realm(.25,g.hero.position)
 g.lock_target=enemy
 var chest:Vector3=g.hero.position+Vector3.UP*1.20
 var other:Vector3=enemy.position+Vector3.UP*1.20
 # Compare exactly the same physical scene, actor positions and heading.
 g.campaign.story.guided_start=false;settle(g)
 var baseline:float=absf(g.camera.unproject_position(other).x-g.camera.unproject_position(chest).x)
 var baseline_arm:Vector3=g.camera_arm.global_position
 var forward_before:Vector3=-g.camera.global_basis.z
 await capture("Original_locked")
 g.campaign.story.guided_start=true;settle(g)
 var guided:float=absf(g.camera.unproject_position(other).x-g.camera.unproject_position(chest).x)
 var forward_after:Vector3=-g.camera.global_basis.z
 print("DUEL80_METRIC baseline_px ",baseline," guided_px ",guided," pivot ",baseline_arm," -> ",g.camera_arm.global_position," blend ",g.story_duel_camera_blend)
 check(g.story_duel_camera_blend>.98 and guided>baseline+13. and g.camera_arm.global_position.x>baseline_arm.x+.3,"Guided lock camera opens actual humanoid duel silhouettes")
 check(forward_before.dot(forward_after)>.9999 and is_zero_approx(g.hero.rotation.y),"No aim or hero rotation change")
 await capture("Guided_locked")
 var wall:=StaticBody3D.new();wall.collision_layer=2;wall.collision_mask=0
 var shape:=BoxShape3D.new();shape.size=Vector3(.15,4.,4.)
 var collider:=CollisionShape3D.new();collider.shape=shape;wall.add_child(collider);g.add_child(wall)
 wall.position=g.hero.position+Vector3(.70,1.6,0.)
 await physics_frame;settle(g,25)
 check(g.camera_arm.global_position.x-g.hero.position.x<.65,"Solid wall clips new lateral shoulder")
 wall.queue_free();await physics_frame
 g.first_person=true;g._update_camera(.016)
 check(g.story_duel_camera_blend==0. and g.camera_arm.spring_length==0. and not g.hero.visual.visible,"FPP switches instantly with original zero boom")
 g.first_person=false;g.lock_target=null;settle(g,90)
 check(g.story_duel_camera_blend<.01,"Exploration returns smoothly to original view after unlock")
 g.campaign.story.guided_start=false;g.lock_target=enemy;settle(g)
 check(g.story_duel_camera_blend<.01,"Legacy world uses original lock framing")
 print("DUEL80_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
