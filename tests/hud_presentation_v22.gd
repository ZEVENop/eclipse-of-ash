extends SceneTree
var g:Node3D
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,what:String)->void:
 print(("HUD22_PASS " if ok else "HUD22_FAIL ")+what)
 if not ok:failures+=1
func capture(label:String)->void:
 g._update_camera(.10)
 await process_frame
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("/tmp/hud22-"+label+".png")
 print("HUD22_CAPTURE ",label)
func run()->void:
 root.size=Vector2i(960,540)
 g=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);await process_frame
 var b:Node3D=g.battle;var h:Node3D=g.hero;var ui:CanvasLayer=g.ui
 b.creator_allowed=false;b.creator_one_hit=false;b.campaign.chill=false
 var z:float=-88;var x:float=g.realm.path_x(z)
 g._teleport(Vector3(x,g.realm.height_at(x,z),z));await physics_frame
 g.realm.day_night.set_hour(15.5);g.realm.update_realm(.25,h.position)
 ui.set_world_clock(15.5,"DAY")
 g.camera_yaw=.57;g.smooth_yaw=.57;g.pitch=-.12;g.smooth_pitch=-.12;h.rotation.y=0.0
 var target:Node3D=b.spawn_roster("armored_hobgoblin",h.position+Vector3(0,0,-1.5))
 target.health=78;target.max_health=120;b._refresh_active_ai(false)
 ui.refresh(g.campaign,b,"")
 check(ui.nearby_enemy_label.visible and ui.target_health.visible and ui.nearby_enemy_label.text.contains("Armored Hobgoblin") and absf(ui.target_health.value-78)<.01,"Compact target name and actual HP value")
 check(not ui.boss.visible,"Ordinary hostile doesn't trigger large boss HUD")
 check(ui.nearby_enemy_label.get_global_rect().size.y<=20 and ui.target_health.get_global_rect().size.y<=8,"Target indicator remains screen-sized")
 check(ui.quest.text.contains("Embered Flagon") and ui.quest.max_lines_visible>=3,"Complete quest destination retained on separate line")
 await capture("tpp")
 g.first_person=true;g.camera_yaw=0;g.smooth_yaw=0;g.lock_target=target;ui.refresh(g.campaign,b,"")
 check(ui.nearby_enemy_label.text.begins_with("◆"),"Locked target identifies lock state")
 await capture("fpp")
 ui.set_arm_menu(true);check(ui.action_menu_back.get_global_rect().position.x>700 and ui.action_menu_back.get_global_rect().end.y<=308,"Secondary action drawer lives at right edge; no center clutter")
 await capture("gear")
 ui.set_power_menu(true);await capture("skills")
 ui.set_power_menu(false);ui.set_arm_menu(false);g.lock_target=null
 # Natural enemies may share this route. Remove all active test-scene
 # hostiles before checking the genuinely empty target state.
 for actor in b.enemies:
  if is_instance_valid(actor):actor.dead=true;actor.hide()
 b._refresh_active_ai(false);ui.refresh(g.campaign,b,"")
 check(not ui.target_health.visible and not ui.nearby_enemy_label.visible,"Target indicator disappears when no active enemy")
 g.first_person=false;g.camera_yaw=.57;g.smooth_yaw=.57
 await capture("free")
 check(is_instance_valid(g.economy.bag_button.icon),"Bag uses original icon and still opens")
 g.economy.bag["health_potion"]=2
 g.economy.bag["iron_sword"]=1
 g.economy.bag_button.pressed.emit();check(g.economy.ui_panel.visible and ui.overlay_open(),"Bag opens actual item panel")
 await capture("bag")
 g.economy.ui_panel._dismiss_bag();await process_frame
 check(not ui.overlay_open(),"Closing bag restores controls")
 root.size=Vector2i(1280,540);await process_frame
 ui.set_arm_menu(true);await capture("wide_gear")
 check(ui.action_menu_back.get_global_rect().position.x>1020,"Ultrawide drawer stays at right edge")
 g.queue_free();await process_frame
 quit(failures)
