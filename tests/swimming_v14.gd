extends SceneTree
var failures:=0
var g:Node3D
func _initialize()->void:call_deferred("run")
func check(v:bool,desc:String)->void:
 print(("SWIM_PASS " if v else "SWIM_FAIL ")+desc)
 if not v:failures+=1
func frames(n:int)->void:
 for i in range(n):await physics_frame
func steer(yaw:float,on:bool)->void:
 g.camera_yaw=yaw;g.smooth_yaw=yaw
 g.ui.joystick.axis=Vector2(0,-1) if on else Vector2.ZERO
func run()->void:
 g=load("res://main.tscn").instantiate();root.add_child(g)
 await frames(5);g.start_game(true,false);await frames(12)
 var r:Node3D=g.realm
 var start:=Vector3(-19.,r.height_at(-19.,132.),132.)
 check(r.legal_position(start),"Start on legal dry bank")
 g._teleport(start);await frames(8)
 steer(PI*.5,true)
 var entered:=false
 var max_step:=0.0
 var last:Vector3=g.player_body.position
 for tick in range(1100):
  await physics_frame
  max_step=maxf(max_step,last.distance_to(g.player_body.position))
  last=g.player_body.position
  if g.swimming:entered=true;break
  if g.fall_death_timer>0.0:break
 steer(PI*.5,false)
 print("SWIM_ENTRY ",entered," pos=",g.player_body.position," surface=",g.swim_surface," depth=",g._water_depth(g.player_body.position,g.swim_surface)," elapsed step=",max_step)
 check(entered and g.fall_death_timer<=0.0 and max_step<.65,"Natural continuous entry into actual Moon Lake from bank, no teleport")
 if not entered:quit(1);return
 steer(PI*.5,true)
 var entry:Vector3=g.player_body.position
 await frames(120)
 var s:float=g.swim_surface
 check(g.swimming and absf(g.player_body.position.y-(s-g.SWIM_DRAFT))<.22,"Physics buoyancy holds swimmer at surface")
 check(g.player_body.position.x<entry.x-2.1 and g.player_body.position.distance_to(entry)<5.5,"Actual mobile thumbstick moves across water at swim pace")
 check(not g.riding and not g.grounded and g.swimmer.active,"Full swim locomotion state on real player actor")
 check(g.swimmer.rings[0].visible and absf(g.swimmer.rings[0].global_position.y-s)<.15,"Water wakes are on river/lake surface")
 var sk:Skeleton3D=g.hero.rig.skeleton
 var idx:=sk.find_bone("UpperArm.L")
 if idx<0:idx=sk.find_bone("UpperArm_L")
 var pose:=sk.get_bone_pose_rotation(idx) if idx>=0 else Quaternion.IDENTITY
 print("SWIM_BONES ",g.swimmer.bone_indices," lean ",g.swimmer.lean," rot ",g.hero.visual.rotation," y ",g.hero.visual.position.y)
 await frames(21)
 check(idx>=0 and not sk.get_bone_pose_rotation(idx).is_equal_approx(pose) and g.hero.visual.rotation.x<-.55,"Real skeleton strokes and prone swim posture")
 if DisplayServer.get_name()!="headless":
  var image:Image=root.get_texture().get_image()
  image.save_png("res://QA/v13/swimming-v14-capture.png")
 steer(PI*.5,false)
 var still:Vector3=g.player_body.position
 await frames(60)
 check(g.swimming and absf(g.player_body.position.y-(s-g.SWIM_DRAFT))<.22 and g.player_body.position.distance_to(still)<.6,"Treading water remains afloat when joystick is released")
 check(g.swimmer.lean<.2,"Idle treading posture blends upright")
 g.action("mount")
 check(not g.riding,"Cannot summon horse in deep water")
 steer(-PI*.5,true)
 var exited:=false
 var final_step:=0.0
 last=g.player_body.position
 for tick in range(1400):
  await physics_frame
  final_step=maxf(final_step,last.distance_to(g.player_body.position))
  last=g.player_body.position
  if not g.swimming and g.grounded and g.player_body.position.x>-24.0:exited=true;break
  if g.fall_death_timer>0.0:break
 steer(-PI*.5,false)
 print("SWIM_EXIT ",exited," pos=",g.player_body.position," step=",final_step," grounds=",g.grounded," swimming=",g.swimming," riding=",g.riding," legal=",g._legal_position(g.player_body.position))
 for z in [132.024]:
  for xx in range(-30,-18):
   var pp:=Vector3(float(xx),g.player_body.position.y,z)
   print("SWIM_SHORE_SAMPLE ",pp," bed=",g._water_bed(pp)," surface=",g._outdoor_water(pp)," legal=",g._legal_position(pp)," playerlegal=",g._player_legal_position(pp))
 for i in range(g.player_body.get_slide_collision_count()):
  var col:KinematicCollision3D=g.player_body.get_slide_collision(i)
  print("SWIM_SHORE_COLLIDER ",col.get_collider().name," normal ",col.get_normal()," point ",col.get_position())
 check(exited and not g.swimmer.active and g.hero.rig.player.active and final_step<.65,"Natural swim to bank, original land collision and animation restored")
 if exited:
  g.action("mount");await frames(8)
  check(g.riding and not g.mounted_body_collider.disabled and g.mounted_body_collider.shape.height>2.5,"Mount works on dry shore with full horse hull collider")
  g.action("mount");await frames(8)
  check(not g.riding and g.mounted_body_collider.disabled,"Dismount restores original collision")
  # Ride downhill toward water using the same real mobile thumbstick.
  g.action("mount");await frames(5)
  steer(PI*.5,true)
  var mounted_safe:bool=g.riding
  var dismounted:=false
  var horse_start:Vector3=g.player_body.position
  var hp:float=g.battle.health
  for tick in range(420):
   await physics_frame
   var water_y:float=g._outdoor_water(g.player_body.position)
   if g.riding and is_finite(water_y) and g._water_depth(g.player_body.position,water_y)>.46 and g.player_body.position.y<water_y+.33:mounted_safe=false
   if not g.riding:
    dismounted=true;break
  steer(PI*.5,false)
  print("SWIM_HORSE_ENTRY dismount=",dismounted," water=",g._outdoor_water(g.player_body.position)," pos=",g.player_body.position," moved=",g.player_body.position.distance_to(horse_start))
  check(mounted_safe and dismounted and g.fall_death_timer<=0.0 and g.battle.health==hp and not g.horse.visible and g.mounted_body_collider.disabled,"Mounted shore approach automatically dismounts before horse sinks or launches")
 # A second, genuinely different waterway: walk down the Heliac river
 # north bank, swim along a continuous transect, return to the bank.
 if r.has_method("ravine_center"):
  var xx:=45.0
  var center:float=r.ravine_center(xx)
  var width:float=r.ravine_half_width(xx)
  var zz:float=center+width*1.50
  var dry:=Vector3(xx,r.water_bed_at(xx,zz),zz)
  g._teleport(dry);await frames(12)
  check(not is_finite(g._outdoor_water(dry)) and not g.swimming and g._legal_position(dry),"Start on legal dry Heliac river bank")
  steer(0.0,true)
  var river_entered:=false
  var river_step:=0.0
  last=g.player_body.position
  for tick in range(1500):
   await physics_frame
   river_step=maxf(river_step,last.distance_to(g.player_body.position))
   last=g.player_body.position
   if g.swimming:river_entered=true;break
   if g.fall_death_timer>0.0:break
  print("SWIM_RIVER_ENTRY ",river_entered," pos=",g.player_body.position," bank=",dry," surface=",g.swim_surface," step=",river_step)
  check(river_entered and river_step<.65 and g.fall_death_timer<=0,"Natural entry into river from north bank")
  if river_entered:
   var e:Vector3=g.player_body.position
   await frames(180)
   check(g.swimming and g.player_body.position.z<e.z-3.0 and absf(g.player_body.position.y-(r.HELIAC_RIVER_LEVEL-g.SWIM_DRAFT))<.25,"Swim across actual Heliac river surface using mobile joystick")
   steer(PI,true)
   var river_exited:=false
   last=g.player_body.position
   var exit_step:=0.0
   for tick in range(1500):
    await physics_frame
    exit_step=maxf(exit_step,last.distance_to(g.player_body.position));last=g.player_body.position
    if not g.swimming and g.grounded and g.player_body.position.z>center+width*1.20:river_exited=true;break
    if g.fall_death_timer>0.0:break
   print("SWIM_RIVER_EXIT ",river_exited," pos=",g.player_body.position," step=",exit_step)
   check(river_exited and exit_step<.65 and not g.swimmer.active,"Natural river exit onto physical north bank")
  steer(PI,false)
  # Same span but on the elevated actual bridge deck: no erroneous swim flag.
  var bridge_z:float=-61.0
  var bridge_x:float=r.path_x(bridge_z)
  g._teleport(Vector3(bridge_x,r.road_y(bridge_z),bridge_z));await frames(12)
  check(not g.swimming and g.player_body.position.y>r.HELIAC_RIVER_LEVEL+1.0,"Walking on elevated bridge above water never starts swimming")
  g.action("mount");await frames(8)
  check(g.riding and not g.swimming and not g.mounted_body_collider.disabled,"Mount on dry bridge deck over actual river water")
  g.action("mount");await frames(4)
  check(not g.riding and g.mounted_body_collider.disabled,"Bridge dismount remains available")
 print("SWIM_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
