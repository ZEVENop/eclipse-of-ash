extends SceneTree
func _initialize():call_deferred("run")
func frames(n:int)->void:
 for i in n:await process_frame
func snap(n:String)->void:
 await frames(2);await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("BLADE_VIS_OUT")+"/"+n+".png")
 print("BLADE42_VIS ",n)
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(3)
 g.start_game(false,false);await frames(3);g.set_physics_process(false);g._select_class("swordsman");await frames(2)
 g.realm.set_quality("medium");g.realm.day_night.set_cycle_enabled(false);g.realm.set_time_of_day(21.3)
 var z:float=-160.;var site:=Vector3(g.realm.path_x(z),g.realm.road_y(z),z);g._teleport(site,true);await physics_frame
 g.hero.rotation.y=0.;g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=-.09;g.smooth_pitch=-.09
 g.hero.sword_sheathed=false;g.hero._update_weapon_visibility(false);g.first_person=true;g._update_camera(1.);await snap("normal_fpp")
 # The inspect camera displays the exact runtime FPP mesh from the live
 # Player, not a synthetic design. Geometry is identical to the skinned sword.
 var weapon:Node3D=preload("res://combat/weapon_geometry_v22.gd").build(g.hero,"swordsman")
 root.add_child(weapon);weapon.global_position=site+Vector3.UP*2.1
 var cam:=Camera3D.new();root.add_child(cam);cam.environment=g.camera.environment;cam.fov=35.;cam.far=800.
 var center:Vector3=weapon.global_position+Vector3.UP*.54
 cam.position=center+Vector3(.40,.02,2.1);cam.look_at(center,Vector3.UP);cam.make_current()
 var l:=OmniLight3D.new();root.add_child(l);l.global_position=center+Vector3(.1,.5,1.0);l.light_color=Color(.85,.90,1.);l.light_energy=1.4;l.omni_range=4.;l.shadow_enabled=false
 await snap("native_blade_detail")
 print("BLADE42_VIS_RESULT 0");g.queue_free();weapon.queue_free();cam.queue_free();l.queue_free();await process_frame;quit()
