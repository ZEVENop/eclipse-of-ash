extends SceneTree
## Continuous actual main-game physics/controls animation capture, not still
## poses. Normal campaign player; joystick walking/sprinting, real attacks and
## an active roster opponent. Movie Maker writes actual rendered frames.
var g:Node3D
func _initialize():call_deferred("run")
func step(n:int)->void:
 for i in range(n):await physics_frame
func run()->void:
 root.size=Vector2i(960,540)
 g=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);await process_frame
 var b:Node3D=g.battle
 b.creator_allowed=false;b.creator_one_hit=false;b.campaign.chill=false
 g._select_class("swordsman")
 var z:float=-87.;var x:float=g.realm.path_x(z)
 g._teleport(Vector3(x,g.realm.height_at(x,z),z));await physics_frame
 g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=-.12;g.smooth_pitch=-.12
 g.hero.rotation.y=0.
 g.realm.day_night.set_hour(16.0)
 g.realm.update_realm(.25,g.hero.position)
 # Capture from actual traversal camera, then smooth combat zoom.
 g.set_physics_process(true)
 g.ui.joystick.axis=Vector2(0.,-.72)
 print("V22_VIDEO_STAGE WALK")
 await step(48)
 g.ui.joystick.axis=Vector2(0.,-1.);g.ui.joystick.active_pointer=804
 print("V22_VIDEO_STAGE RUN")
 await step(42)
 g.ui.joystick.reset()
 await step(12)
 var p:Vector3=g.hero.position
 var foe:Node3D=b.spawn_roster("armored_hobgoblin",p+Vector3(0.,0.,-1.55))
 foe.health=240.;foe.max_health=240.;foe.cooldown=.7
 b._refresh_active_ai(false)
 g.lock_target=foe
 if g.ui.has_method("set_locked"):g.ui.set_locked(true)
 print("V22_VIDEO_STAGE TWO_LIGHTS")
 g.action("strike");await step(12);g.action("strike");await step(80)
 print("V22_VIDEO_STAGE HEAVY")
 g.action("heavy");await step(64)
 print("V22_VIDEO_STAGE FPP_GUARD")
 g.action("view")
 g.ui.guard_held=true;g.action("guard");await step(28)
 g.ui.guard_held=false;g.action("guard_release")
 print("V22_VIDEO_STAGE FPP_SLASH")
 g.action("strike");await step(42)
 print("V22_VIDEO_KNIGHT_RESULT actual_position=",g.hero.position," contacts=",b.melee_total_contacts," hp=",b.health," foot_contacts=",g.hero.foot_plant.contact_count)
 # Additional real gameplay views for ranged heroes. Same normal-player
 # rules; controlled position reset makes the two authored releases readable.
 g.set_physics_process(false)
 for cls in ["mage","elf"]:
  g._select_class(cls);g._teleport(Vector3(x,g.realm.height_at(x,z),z))
  b.health=b.max_health;b.stamina=100.;b.mana=b.max_mana;b.cool=0.;b.guard_break_time=0.;b.player_stagger=0.
  g.lock_target=null;g.first_person=true;g.camera_yaw=0.;g.smooth_yaw=0.;g.pitch=-.05;g.smooth_pitch=-.05
  g.set_physics_process(true);await step(12)
  print("V22_VIDEO_STAGE ",cls,"_CAST")
  g.action("strike");await step(48)
  g.set_physics_process(false)
 print("V22_VIDEO_RESULT actual main gameplay complete")
 quit()
