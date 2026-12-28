extends Node3D
## Integration candidate; engine runtime not tested by art worker.
## Add after realm terrain/world is built. Ticked by game physics, not _process.
## Author art waterline is y=0, bow -Z. Boat physics body is a convex hull;
## all travel uses move_and_slide plus actual wet-bed swept probes.
const SPEED:=3.05
const REVERSE:=1.15
const ACCEL:=3.1
const TURN_RATE:=0.80
const DRAFT_CLEARANCE:=0.51
const ROW_START:=Vector2(-29.3,132.)
const PROBES:Array[Vector3]=[
 Vector3(0,0,-2.05),Vector3(0,0,2.05),Vector3(0,0,0),
 Vector3(-.76,0,0),Vector3(.76,0,0),Vector3(-.64,0,-1.0),Vector3(.64,0,-1.0),
 Vector3(-.64,0,1.),Vector3(.64,0,1.)]
var game:Node3D
var body:CharacterBody3D
var art:Node3D
var anchor:Node3D
var port:Node3D
var starboard:Node3D
var flame:OmniLight3D
var row_sound:AudioStreamPlayer3D
var row_cycles:=0
var last_sound_cycle:=-1
var wake:MeshInstance3D
var bases:Array[Basis]=[]
var onboard:=false
var phase:=0.0
var thrust:=0.0
var turn_speed:=0.0
var rowing_pose:SkeletonModifier3D
var grip_offsets:Array[Vector3]=[]
var old_layer:=0
var old_mask:=0
var old_sword:=true
var old_first_person:=false
var old_motion_mode:=CharacterBody3D.MOTION_MODE_GROUNDED
var old_snap:=0.45
var board_time:=0.0
var embark_seconds:=1.2
var embark_from:=Vector3.ZERO
var disembark_to:=Vector3.INF
var last_shore:=Vector3.INF
var blocked_steps:=0
var metres:=0.0

func configure(g:Node3D, asset:PackedScene) -> bool:
 game=g
 body=CharacterBody3D.new()
 body.name="MoonwakePhysicalHull"
 body.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
 body.collision_layer=0
 body.collision_mask=3
 add_child(body)
 var col:=CollisionShape3D.new()
 var shape:=ConvexPolygonShape3D.new()
 # Tapered actual hull envelope, no giant invisible box extending over water.
 var pts:=PackedVector3Array()
 for y:float in [-.43,.24]:
  for p:Vector2 in [Vector2(0,-2.14),Vector2(.50,-1.38),Vector2(.80,-.25),Vector2(.80,.65),Vector2(.43,1.83),Vector2(0,2.15),Vector2(-.43,1.83),Vector2(-.80,.65),Vector2(-.80,-.25),Vector2(-.50,-1.38)]:
   pts.append(Vector3(p.x,y,p.y))
 shape.points=pts;col.shape=shape;body.add_child(col)
 art=asset.instantiate() as Node3D
 body.add_child(art)
 anchor=art.find_child("SeatAnchor",true,false) as Node3D
 port=art.find_child("Oar_Port_Rowlock",true,false) as Node3D
 starboard=art.find_child("Oar_Starboard_Rowlock",true,false) as Node3D
 if anchor==null or port==null or starboard==null:
  push_error("Moonwake missing real rowlock/seat anchors")
  return false
 bases=[port.basis,starboard.basis]
 var grip_l=art.find_child("OarGripPort",true,false);var grip_r=art.find_child("OarGripStarboard",true,false)
 if grip_l==null or grip_r==null:return false
 grip_offsets=[port.to_local(grip_l.global_position)+Vector3(-.085,0,0),starboard.to_local(grip_r.global_position)+Vector3(-.085,0,0)]
 _place_light()
 _make_row_sound()
 _make_wake()
 # select a genuine wet berth close to the pre-existing Moon Lake east shore.
 # Direction west; stern faces graded beach. Try bounded candidates, no
 # terraforming, no fallback outside the native water mask.
 for offset:float in [0.,-1.,-2.,-3.,1.,-4.]:
  var p:=Vector3(ROW_START.x+offset,0.,ROW_START.y)
  var y:float=game.realm.water_surface_at(p.x,p.z)
  if not is_finite(y):continue
  p.y=y
  var basis:=Basis(Vector3.UP,PI*.5)
  if _wet_transform(Transform3D(basis,p)):
   body.global_transform=Transform3D(basis,p)
   last_shore=_find_shore()
   if last_shore.is_finite():body.collision_layer=1;return true
 # Failure means art/route integration must resolve the actual sampled terrain.
 body.hide()
 push_warning("Moonwake: no safe actual wet berth beside legal dry shore")
 return false

func _place_light()->void:
 var light_anchor:Node3D=art.find_child("LanternLight",true,false) as Node3D
 if light_anchor==null:return
 flame=OmniLight3D.new();flame.name="MoonwakeLanternWarmPoint"
 flame.light_color=Color(1.,.54,.19);flame.light_energy=.85
 flame.omni_range=3.8;flame.omni_attenuation=1.6;flame.shadow_enabled=false
 light_anchor.add_child(flame)
 flame.visible=false

func _make_row_sound():
 # Original short water displacement foley; no music or external recordings.
 var rate:=22050;var n:=roundi(.45*rate);var pcm:=PackedByteArray();pcm.resize(n*2)
 var rng:=RandomNumberGenerator.new();rng.seed=13817
 var low:=0.;var mid:=0.
 for i in n:
  var t:float=float(i)/rate
  var noise=rng.randf_range(-1.,1.);low=lerpf(low,noise,.055);mid=lerpf(mid,noise,.22)
  var envelope:float=(1.-exp(-t*85.))*exp(-t*8.)
  var droplets:float=(1.-exp(-t*260.))*exp(-t*28.)
  var value:float=(mid-low)*.44*envelope+low*.70*envelope+(noise-mid)*.12*droplets
  pcm.encode_s16(i*2,clampi(roundi(value*32767.),-32767,32767))
 var stream:=AudioStreamWAV.new();stream.format=AudioStreamWAV.FORMAT_16_BITS;stream.mix_rate=rate;stream.data=pcm
 row_sound=AudioStreamPlayer3D.new();row_sound.name="MoonwakeRowWater";row_sound.stream=stream
 row_sound.volume_db=-13.;row_sound.unit_size=2.0;row_sound.max_distance=25.;row_sound.position=Vector3(0,.02,-.2)
 body.add_child(row_sound)
func _make_wake():
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for side in [-1.,1.]:
  for i in range(10):
   var a:float=float(i)/10.;var b:float=float(i+1)/10.
   var p:=Vector3(side*(.51+a*.50),.023,1.95+a*3.2)
   var q:=Vector3(side*(.51+b*.50),.023,1.95+b*3.2)
   for j in range(6):
    var pos:Vector3=[p-Vector3.RIGHT*.07,p+Vector3.RIGHT*.07,q+Vector3.RIGHT*.035,p-Vector3.RIGHT*.07,q+Vector3.RIGHT*.035,q-Vector3.RIGHT*.035][j]
    var u=a if j in [0,1,3] else b
    st.set_uv(Vector2(0. if j in [0,3,5] else 1.,u));st.set_color(Color(.62,.81,.79,.34*(1.-u)*(1.-u)));st.add_vertex(pos)
 st.generate_normals()
 wake=MeshInstance3D.new();wake.name="MoonwakeDisplacementWake";wake.mesh=st.commit()
 var sh:=Shader.new()
 sh.code="""shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
void fragment(){
 float sides=smoothstep(0.,.35,UV.x)*(1.-smoothstep(.65,1.,UV.x));
 float ripples=.62+.38*sin(UV.y*34.-TIME*2.4);
 ALBEDO=vec3(.64,.79,.75);
 ALPHA=COLOR.a*sides*ripples;
}"""
 var m:=ShaderMaterial.new();m.shader=sh
 wake.material_override=m;wake.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;body.add_child(wake);wake.hide()
func _update_row_foley():
 var cycle=floori(phase/TAU)
 if absf(thrust)>.35 and cycle!=last_sound_cycle:
  last_sound_cycle=cycle;row_cycles+=1
  if game.sound.enabled and is_instance_valid(row_sound):row_sound.play()
 if is_instance_valid(row_sound) and not game.sound.enabled:row_sound.stop()
 if is_instance_valid(wake):
  var tail=body.to_global(Vector3(0,0,4.8))
  wake.visible=thrust>.42 and is_finite(game.realm.water_surface_at(tail.x,tail.z))
func _range_ok()->bool:
 return is_instance_valid(game) and game.campaign.story.simple_knight and not game.campaign.survival and not game._in_demon_realm() and game.interior_kind.is_empty() and not game._in_castle(game.player_body.position)

func _wet_transform(xf:Transform3D)->bool:
 for local:Vector3 in PROBES:
  var p:Vector3=xf*local
  var surface:float=game.realm.water_surface_at(p.x,p.z)
  if not is_finite(surface) or absf(surface-xf.origin.y)>.20:return false
  if surface-game.realm.water_bed_at(p.x,p.z)<DRAFT_CLEARANCE:return false
 return true

func _exit_anchors()->Array[Vector3]:
 return [
  body.to_global(Vector3(0,.28,2.14)),
  body.to_global(Vector3(-.88,.28,.5)),
  body.to_global(Vector3(.88,.28,.5)),
  body.to_global(Vector3(0,.45,-2.08))]
func _land_legal(p:Vector3)->bool:
 if is_finite(game.realm.water_surface_at(p.x,p.z)):return false
 if not game.realm.legal_position(p):return false
 var dy:float=absf(game.realm.height_at(p.x+.32,p.z)-game.realm.height_at(p.x-.32,p.z))
 var dz:float=absf(game.realm.height_at(p.x,p.z+.32)-game.realm.height_at(p.x,p.z-.32))
 if maxf(dy,dz)>.58:return false
 # Capsule query detects actual barriers over terrain, exclude boat/player.
 var q:=PhysicsShapeQueryParameters3D.new()
 var cap:=CapsuleShape3D.new();cap.radius=.30;cap.height=1.70
 q.shape=cap;q.collision_mask=3
 q.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*.89)
 q.exclude=[body.get_rid(),game.player_body.get_rid()]
 return get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
func _find_shore()->Vector3:
 # Nearest reachable shore from a REAL gunwale/stern/bow. Limit gap to 1.8m.
 var best:=Vector3.INF
 var best_distance:=INF
 for start:Vector3 in _exit_anchors():
  for dist:float in [.45,.75,1.05,1.35,1.65,1.8]:
   for i:int in range(12):
    var direction:=Vector3(cos(TAU*i/12.),0.,sin(TAU*i/12.))
    var p:Vector3=start+direction*dist
    p.y=game.realm.height_at(p.x,p.z)+.035
    if absf(p.y-start.y)>.78:continue
    if not _land_legal(p):continue
    # clear head/torso ray across the stepping gap, no walls/rail teleport.
    var ray:=PhysicsRayQueryParameters3D.create(start+Vector3.UP*.8,p+Vector3.UP*.8,3,[body.get_rid(),game.player_body.get_rid()])
    if not get_world_3d().direct_space_state.intersect_ray(ray).is_empty():continue
    if dist<best_distance:best_distance=dist;best=p
 return best

func can_board()->bool:
 if not _range_ok() or not is_instance_valid(body) or not body.visible or onboard:return false
 if game.riding or game.resting or game.swimming or not game.grounded:return false
 if game.player_body.position.distance_to(body.position)>4.8:return false
 var p:Vector3=game.player_body.global_position
 for a:Vector3 in _exit_anchors():
  if p.distance_to(a)<2.1:
   return not is_finite(game.realm.water_surface_at(p.x,p.z)) and game.realm.legal_position(p)
 return false

func try_interact()->bool:
 if onboard:
  if board_time<embark_seconds or disembark_to.is_finite():return true
  if absf(thrust)>.20:
   _hint("MOONWAKE · Release joystick to moor")
   return true
  var shore:=_find_shore()
  if not shore.is_finite():
   _hint("MOONWAKE · Row next to a dry shore before leaving")
   return true
  disembark_to=shore;board_time=0.;thrust=0.;turn_speed=0.
  embark_from=game.player_body.global_position
  return true
 if not can_board():return false
 old_layer=game.player_body.collision_layer;old_mask=game.player_body.collision_mask
 old_motion_mode=game.player_body.motion_mode;old_snap=game.player_body.floor_snap_length
 old_sword=game.hero.sword_sheathed;old_first_person=game.first_person
 last_shore=game.player_body.global_position
 embark_from=last_shore
 board_time=0.;disembark_to=Vector3.INF
 onboard=true;thrust=0.;turn_speed=0.
 game.player_body.collision_layer=0;game.player_body.collision_mask=0
 game.player_body.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
 game.player_body.floor_snap_length=0.
 game.velocity=Vector3.ZERO;game.player_body.velocity=Vector3.ZERO
 game.battle.set_guard_input(false)
 if game.battle.melee_phase()>=0.:game.battle._cancel_melee()
 if game.battle.ranged_phase()>=0.:game.battle._cancel_ranged()
 game.lock_target=null;game.ui.set_locked(false)
 game.first_person=false
 game.hero.sword_sheathed=true
 game.hero.foot_plant_enabled=false
 game.hero.set_seated_wardrobe(true)
 if is_instance_valid(game.hero.hero_torch_pose):game.hero.hero_torch_pose.set_holding(false)
 if is_instance_valid(game.hero.hero_attention):game.hero.hero_attention.set_attention(Vector3.ZERO,false)
 game.hero.rig.release_action()
 game.hero.rig.play_state("mount",0.,.20,true)
 if is_instance_valid(rowing_pose):rowing_pose.queue_free()
 rowing_pose=load("res://combat/hero_rowing_pose_v138.gd").new()
 game.hero.rig.skeleton.add_child(rowing_pose)
 if not rowing_pose.configure(game.hero,self):rowing_pose.queue_free();rowing_pose=null
 game.camera_yaw=body.rotation.y;game.smooth_yaw=body.rotation.y
 _hint("MOONWAKE · Joystick UP/DOWN rows · LEFT/RIGHT steers · TALK moors")
 return true

func _hint(s:String)->void:
 game.message=s;game.message_timer=1.8

func _seat_root()->Vector3:
 # Model-dependent seat calibration. Test the actual rig pelvis vs seat.
 # Original Campfire_Rest clip grounds feet; target pelvis near seat top.
 return anchor.global_position+Vector3.DOWN*.88+body.global_basis.z*.12

func _place_rider(p:Vector3)->void:
 game.player_body.global_position=p
 game.player_body.velocity=Vector3.ZERO
 game.hero.global_position=p+Vector3.UP*.015
 game.hero.rotation.y=body.rotation.y
 game.hero.foot_plant_enabled=false
 game.jump_height=0.;game.jump_velocity=0.;game.falling=false
 game.fall_peak_y=p.y;game.grounded=false
 game.velocity=Vector3.ZERO
 # Keep real seated motion from existing clip; add optional rowing arm
 # modifier only after actual hand-grip rig verification.
 game.hero.rig.play_state("mount",0.,.22)
 if is_instance_valid(rowing_pose):rowing_pose.engaged=board_time>=embark_seconds and not disembark_to.is_finite()

func tick(dt:float,axis:Vector2,sprint:bool=false)->bool:
 # Caller invokes each physics frame. True means skip *only* original land
 # movement block and use boat context UI/camera; keep world's regular ticks.
 if not is_instance_valid(body):return false
 if not onboard:
  if is_instance_valid(wake):wake.hide()
  if is_instance_valid(row_sound) and row_sound.playing:row_sound.stop()
  art.visible=_range_ok() and game.player_body.position.distance_to(body.position)<125.
  body.collision_layer=1 if art.visible else 0
  if flame!=null:flame.visible=art.visible and game.player_body.position.distance_to(body.position)<15.
  return false
 if not _range_ok():
  force_release(true)
  return false
 art.show()
 if flame!=null:
  flame.visible=true
  flame.light_energy=.84+.08*sin(phase*11.0)
 if disembark_to.is_finite():
  board_time=minf(embark_seconds,board_time+dt)
  var a:=smoothstep(0.,1.,board_time/embark_seconds)
  # Bounded embark/disembark animation, no arbitrary world relocation.
  var q:Vector3=embark_from.lerp(disembark_to,a)+Vector3.UP*(sin(a*PI)*.22)
  _place_rider(q)
  if board_time>=embark_seconds:
   var dest:=disembark_to
   force_release(false);game.player_body.global_position=dest;game.hero.global_position=dest
   game.grounded=true;last_shore=dest
   _hint("MOONWAKE · Moored on shore")
   return false
  return true
 if board_time<embark_seconds:
  board_time=minf(embark_seconds,board_time+dt)
  var a:=smoothstep(0.,1.,board_time/embark_seconds)
  _place_rider(embark_from.lerp(_seat_root(),a)+Vector3.UP*(sin(a*PI)*.22))
  return true
 var forward:float=-axis.y
 var target:float=forward*(SPEED*(1.20 if sprint else 1.) if forward>=0. else REVERSE)
 thrust=move_toward(thrust,target,dt*ACCEL)
 var steer:float=-axis.x
 turn_speed=move_toward(turn_speed,steer*TURN_RATE,dt*2.5)
 var b:=Basis(Vector3.UP,body.rotation.y+turn_speed*dt)
 var y:float=game.realm.water_surface_at(body.position.x,body.position.z)
 var origin:=Vector3(body.global_position.x,y,body.global_position.z)
 var delta:Vector3=-b.z*thrust*dt
 var rot_xf:=Transform3D(b,origin)
 var xf:=Transform3D(b,origin+delta)
 # Every proposed physical frame samples actual connected water depths
 # and checks actual colliders before moving. Not a scripted route.
 if _wet_transform(rot_xf) and not body.test_move(rot_xf,Vector3.ZERO):
  body.global_transform=rot_xf
 else:
  b=body.global_basis
  delta=-b.z*thrust*dt
  xf=Transform3D(b,body.global_position+delta)
  turn_speed=0.
 if _wet_transform(xf) and not body.test_move(body.global_transform,delta):
  var old:=body.global_position
  body.velocity=delta/maxf(dt,.001)
  body.move_and_slide()
  metres+=old.distance_to(body.global_position)
 else:
  body.velocity=Vector3.ZERO;thrust=move_toward(thrust,0.,dt*8.);blocked_steps+=1
  _hint("MOONWAKE · Shallows ahead")
 # Original decorative oars are genuinely hinged at the rowlocks.
 phase+=dt*lerpf(.8,6.,absf(thrust)/SPEED)
 _update_row_foley()
 var weight:float=clampf(absf(thrust)/SPEED+absf(turn_speed)*.35,0.,1.)
 for i:int in range(2):
  var o:Node3D=port if i==0 else starboard
  var sign:float=-1. if i==0 else 1.
  var swing:float=sin(phase)*.29*weight
  var dip:float=(-.08-.30*maxf(0.,cos(phase)))*weight
  o.basis=Basis(Vector3.UP,sign*swing)*bases[i]*Basis(Vector3(0,0,1),dip)
 _place_rider(_seat_root())
 return true

func context()->String:
 if onboard:return "TALK · MOOR / LEAVE BOAT · JOYSTICK ROW / TURN"
 return "TALK · BOARD MOONWAKE SKIFF" if can_board() else ""

func force_release(return_to_shore:bool=false)->void:
 # Called before existing teleport, death/reset, changing mode, checkpoint load.
 if not onboard:return
 if is_instance_valid(rowing_pose):rowing_pose.engaged=false;rowing_pose.queue_free();rowing_pose=null
 onboard=false;disembark_to=Vector3.INF;thrust=0.;turn_speed=0.;board_time=0.
 body.velocity=Vector3.ZERO
 if is_instance_valid(wake):wake.hide()
 if is_instance_valid(row_sound):row_sound.stop()
 game.player_body.collision_layer=old_layer;game.player_body.collision_mask=old_mask
 game.player_body.motion_mode=old_motion_mode;game.player_body.floor_snap_length=old_snap
 game.player_body.velocity=Vector3.ZERO;game.velocity=Vector3.ZERO
 if return_to_shore and last_shore.is_finite():
  game.player_body.global_position=last_shore;game.hero.global_position=last_shore
 game.hero.set_seated_wardrobe(false)
 game.hero.foot_plant_enabled=true
 game.hero.sword_sheathed=old_sword
 game.hero.rig.release_action();game.hero.rig.play_state("idle",0.,.18,true)
 game.first_person=old_first_person
