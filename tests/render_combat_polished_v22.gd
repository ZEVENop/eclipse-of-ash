extends SceneTree
var g:Node3D
var b:Node3D
var h:Node3D
var capture_index:=0
func _initialize():call_deferred("run")
func capture(label:String)->void:
 g._update_camera(.10)
 for a in b.enemies:
  if b.is_active_enemy(a):b._survival_nameplate(a)
 await process_frame
 await RenderingServer.frame_post_draw
 var image:Image=root.get_texture().get_image()
 if image==null:push_error("GPU capture failed");return
 capture_index+=1
 image.save_png("res://QA/v22/combat_render_polished/%02d_%s.png"%[capture_index,label])
 print("V22_CAPTURE ",capture_index," ",label)
func ticks(count:int,dt:float=.016)->void:
 for i in range(count):
  b._melee_tick(dt);b._ranged_tick(dt);b._tick_transient_fx(dt)
  for spark in b.impact_pool:
   if spark.active_burst:spark._process(dt)
  for label in b.damage_labels:
   label.life-=dt;label.node.modulate.a=clampf(label.life/.48,0.,1.)
   if label.life<=0.:label.node.queue_free()
  b.damage_labels=b.damage_labels.filter(func(d):return d.life>0.)
func setup_view(fpp:bool,yaw:float)->void:
 g.first_person=fpp
 g.camera_yaw=yaw;g.smooth_yaw=yaw;g.pitch=-.12;g.smooth_pitch=-.12
 h.rotation.y=0.
 g._update_camera(.1)
func run()->void:
 root.size=Vector2i(960,540)
 g=load("res://main.tscn").instantiate();root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false);await process_frame
 b=g.battle;h=g.hero
 b.creator_allowed=false;b.creator_one_hit=false;b.campaign.chill=false
 var z:float=-88.;var x:float=g.realm.path_x(z)
 g._teleport(Vector3(x,g.realm.height_at(x,z),z));await physics_frame
 g.realm.day_night.set_hour(15.5)
 g.realm.update_realm(.25,h.position)
 var pos:Vector3=h.position
 for cls in ["swordsman","dwarf","mage","elf"]:
  g._select_class(cls);await process_frame
  b.health=b.max_health;b.stamina=100.;b.mana=b.max_mana;b.cool=0.;b.player_stagger=0.
  for i in range(16):b._tick_transient_fx(.025)
  for label in b.damage_labels:label.node.queue_free()
  b.damage_labels.clear()
  setup_view(false,.57)
  if cls in ["swordsman","dwarf"]:
   var distance:float=1.50 if cls=="swordsman" else .98
   var target:Node3D=b.spawn_roster("armored_hobgoblin",pos+Vector3(0.,0.,-distance))
   target.health=500.;target.max_health=500.;b._refresh_active_ai(false)
   if cls=="swordsman":await capture("knight_tpp_idle")
   b.strike("strike");ticks(10)
   await capture(cls+"_tpp_windup")
   ticks(9);await capture(cls+"_tpp_contact")
   ticks(30);b._cancel_melee()
   setup_view(true,0.)
   if cls=="swordsman":
    await capture("knight_fpp_idle")
    b.set_guard_input(true)
    for i in range(8):g._update_camera(.05)
    await capture("knight_fpp_guard")
    b.set_guard_input(false)
   b.cool=0.;b.strike("heavy");ticks(23);await capture(cls+"_fpp_heavy")
   b._cancel_melee()
   target.hide();target.dead=true
  else:
   b.aim_target=pos+Vector3(0.,1.,-10.);b.aim_direction=Vector3.FORWARD
   b.strike("magic" if cls=="mage" else "arrow")
   ticks(18);await capture(cls+"_tpp_draw")
   setup_view(true,0.);await capture(cls+"_fpp_draw")
   ticks(7);await capture(cls+"_fpp_release")
   b._cancel_ranged()
  g.first_person=false
 print("V22_CAPTURE_DONE ",capture_index)
 g.queue_free();await process_frame;quit()
