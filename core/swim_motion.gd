extends Node3D
## One-player water posture and effects. Physics stays in the CharacterBody.
## Drive a real alternating stroke on the imported skeleton, not a walking
## animation played while floating. Restore imported pose/animation on land.
var actor:Node3D
var visual:Node3D
var skeleton:Skeleton3D
var old_visual_transform:=Transform3D.IDENTITY
var old_pose:Dictionary={}
var old_global_pose:Dictionary={}
var bone_indices:Dictionary={}
var old_capes:Dictionary={}
var old_sheathed:=false
var rig_enabled:=true
var active:=false
var clock:=0.0
var lean:=0.0
var stroke_clock:=0.0
var rings:Array[MeshInstance3D]=[]
var ring_materials:Array[ShaderMaterial]=[]
var splash:AudioStreamPlayer
var head_height:=0.0
const CYCLE:=1.35
const BONE_NAMES:=["Head","Neck","UpperArm.L","LowerArm.L","Wrist.L","UpperArm.R","LowerArm.R","Wrist.R","UpperLeg.L","LowerLeg.L","Foot.L","UpperLeg.R","LowerLeg.R","Foot.R"]

func _ready()->void:
 var mesh:=_ring_mesh()
 var wake_shader:=Shader.new()
 wake_shader.code="""shader_type spatial;
 render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled;
 uniform vec4 wake_tint : source_color=vec4(0.60,0.91,0.93,1.0);
 uniform float wake_alpha=0.18;
 uniform float wake_phase=0.0;
 void fragment(){
  float soft_edge=smoothstep(0.0,0.38,UV.y)*(1.0-smoothstep(0.62,1.0,UV.y));
  float disturbed=0.72+0.28*sin(UV.x*62.8318+wake_phase*4.0);
  ALBEDO=wake_tint.rgb;
  ALPHA=soft_edge*disturbed*wake_alpha;
 }"""
 for i in range(3):
  var node:=MeshInstance3D.new()
  node.name="WaterWake%d"%i
  node.mesh=mesh
  node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  var mat:=ShaderMaterial.new()
  mat.shader=wake_shader
  node.material_override=mat
  add_child(node)
  node.top_level=true
  node.hide()
  rings.append(node)
  ring_materials.append(mat)
 splash=AudioStreamPlayer.new()
 add_child(splash)
 splash.name="SwimmerSplash"
 splash.volume_db=-15
 if ResourceLoader.exists("res://assets/sound/swim_splash.wav"):
  splash.stream=load("res://assets/sound/swim_splash.wav")

func _ring_mesh()->ArrayMesh:
 var st:=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(40):
  var a:=TAU*float(i)/40.0
  var b:=TAU*float(i+1)/40.0
  var pa:=Vector3(cos(a),0,sin(a))
  var pb:=Vector3(cos(b),0,sin(b))
  var u:=float(i)/40.0
  var v:=float(i+1)/40.0
  var verts:Array=[pa,pb,pb*.88,pa,pb*.88,pa*.88]
  var coords:Array=[Vector2(u,0),Vector2(v,0),Vector2(v,1),Vector2(u,0),Vector2(v,1),Vector2(u,1)]
  for j in range(verts.size()):
   st.set_normal(Vector3.UP)
   st.set_uv(coords[j])
   st.add_vertex(verts[j])
 return st.commit()

func begin(a:Node3D)->void:
 if active and visual==a.visual:return
 if active:finish()
 actor=a
 visual=a.visual
 if not is_instance_valid(visual):return
 active=true
 clock=0.0
 lean=0.0
 stroke_clock=0.0
 old_visual_transform=visual.transform
 old_sheathed=actor.sword_sheathed
 actor.sword_sheathed=true
 actor.attack=0.0
 actor._update_weapon_visibility(false)
 for label in ["ThickTatteredCloak","CampfireFoldedCloak","Sword","SheathedSword","EmptyScabbard"]:
  var cape:=visual.find_child(label,true,false) as Node3D
  if is_instance_valid(cape):
   old_capes[cape]=cape.visible
   cape.hide()
 if actor.has_skeleton():
  skeleton=actor.rig.skeleton
  if not is_instance_valid(skeleton):return
  rig_enabled=actor.rig.player.active
  actor.rig.release_action()
  actor.rig.play_state("idle",0.0,0.0,true)
  actor.rig.player.advance(0.0)
  actor.rig.player.active=false
  skeleton.force_update_all_bone_transforms()
  for label in BONE_NAMES:
   var i:=skeleton.find_bone(label)
   if i<0:i=skeleton.find_bone(label.replace(".","_"))
   if i<0:continue
   bone_indices[label]=i
   old_pose[i]=skeleton.get_bone_pose(i)
   old_global_pose[i]=skeleton.get_bone_global_pose(i)
  actor.rig.current_state="swim"
  actor.rig.action_locked=false

func finish()->void:
 if not active:return
 if is_instance_valid(visual):
  visual.transform=old_visual_transform
  for cape in old_capes:
   if is_instance_valid(cape):cape.visible=old_capes[cape]
  if is_instance_valid(skeleton):
   for i in old_pose:_restore_one(i)
   skeleton.force_update_all_bone_transforms()
  if is_instance_valid(actor):
   actor.sword_sheathed=old_sheathed
   actor._update_weapon_visibility(false)
   if actor.has_skeleton():
    actor.rig.player.active=rig_enabled
    actor.rig.release_action()
    actor.rig.play_state("idle",0.0,0.10,true)
 active=false
 actor=null
 visual=null
 skeleton=null
 bone_indices.clear()
 old_pose.clear()
 old_global_pose.clear()
 old_capes.clear()
 for ring in rings:ring.hide()
 if is_instance_valid(splash):splash.stop()

func _restore_one(i:int)->void:
 var p:Transform3D=old_pose[i]
 skeleton.set_bone_pose_position(i,p.origin)
 skeleton.set_bone_pose_rotation(i,p.basis.get_rotation_quaternion())
 skeleton.set_bone_pose_scale(i,p.basis.get_scale())

func _aim(segment:String,child:String,local_direction:Vector3)->void:
 if not bone_indices.has(segment):return
 var i:int=bone_indices[segment]
 var p:=skeleton.get_bone_global_pose(i)
 var old_direction:=p.basis.y.normalized()
 if bone_indices.has(child):
  var delta:=skeleton.get_bone_global_pose(int(bone_indices[child])).origin-p.origin
  if delta.length()>.00001:old_direction=delta.normalized()
 var target_world:=actor.global_basis*local_direction
 var target:Vector3=(skeleton.global_basis.inverse()*target_world).normalized()
 if old_direction.length()<.01 or target.length()<.01:return
 var rotate:=Quaternion(old_direction,target)
 var desired:=rotate*p.basis.orthonormalized().get_rotation_quaternion()
 var parent:=skeleton.get_bone_parent(i)
 if parent>=0:
  desired=skeleton.get_bone_global_pose(parent).basis.orthonormalized().get_rotation_quaternion().inverse()*desired
 skeleton.set_bone_pose_rotation(i,desired.normalized())

func _foot_at_ankle(side:String)->void:
 var foot_name:="Foot."+side
 var shin_name:="LowerLeg."+side
 if not bone_indices.has(foot_name) or not bone_indices.has(shin_name):return
 var foot:int=bone_indices[foot_name]
 var shin:int=bone_indices[shin_name]
 if skeleton.get_bone_parent(foot)==shin:return
 # These imported characters use independently parented foot skin joints.
 # Preserve the original ankle-to-knee offset so the moving kick never
 # leaves a disconnected shoe behind on the original idle clip.
 var rest_shin:Transform3D=old_global_pose[shin]
 var rest_foot:Transform3D=old_global_pose[foot]
 var desired:Transform3D=skeleton.get_bone_global_pose(shin)*rest_shin.affine_inverse()*rest_foot
 var parent:=skeleton.get_bone_parent(foot)
 if parent>=0:desired=skeleton.get_bone_global_pose(parent).affine_inverse()*desired
 skeleton.set_bone_pose_position(foot,desired.origin)
 skeleton.set_bone_pose_rotation(foot,desired.basis.orthonormalized().get_rotation_quaternion())

func tick(dt:float,a:Node3D,surface:float,speed:float,audio_enabled:bool)->void:
 if not active or a.visual!=visual:begin(a)
 if not active:return
 var moving:=clampf(speed/1.65,0.0,1.0)
 clock+=dt*(.70+moving*.68)
 lean=lerpf(lean,moving,1.0-exp(-dt*5.0))
 # Move from head-up treading to a prone, extended swimmer.
 var tilt:float=-lerpf(.10,1.12,lean)
 visual.rotation=old_visual_transform.basis.get_euler()+Vector3(tilt,0,0.045*sin(clock*TAU/CYCLE)*lean)
 visual.position=old_visual_transform.origin
 if is_instance_valid(skeleton):
  for i in old_pose:_restore_one(i)
  # Synchronized breaststroke sweep and leg kick: reach, pull, recover.
  var cycle:float=fposmod(clock/CYCLE,1.0)
  var pull:=sin(cycle*TAU)
  var recovery:=cos(cycle*TAU)
  var sweep:=.15+.85*(.5-.5*recovery)
  var reach:=lerpf(.96,-.30,sweep)
  for side in ["L","R"]:
   var s:float=-1.0 if side=="L" else 1.0
   var arm_dir:=Vector3(s*lerpf(.70,.16+.78*sweep,lean),lerpf(-.44,-.05-.20*maxf(0,pull),lean),-lerpf(.12,reach,lean))
   _aim("UpperArm."+side,"LowerArm."+side,arm_dir)
   var lower_dir:=Vector3(s*lerpf(.24,.06+.32*(1.0-sweep),lean),lerpf(.4,-.10+.18*pull,lean),-lerpf(.62,.80,lean))
   _aim("LowerArm."+side,"Wrist."+side,lower_dir)
   var kick:float=sin(cycle*TAU+(0.0 if side=="L" else PI))
   _aim("UpperLeg."+side,"LowerLeg."+side,Vector3(s*.09,lerpf(-.96,-.14+kick*.22,lean),lerpf(.08,.96,lean)))
   _aim("LowerLeg."+side,"",Vector3(s*.07,lerpf(-.8,-.28-kick*.25,lean),lerpf(.12,.91,lean)))
   _foot_at_ankle(side)
  # Lift the head to breathe during the forward stroke rather than looking
  # down through the riverbed as the body leans onto the surface.
  _aim("Neck","Head",Vector3(0,1.0,-.14*lean))
  skeleton.force_update_all_bone_transforms()
  if bone_indices.has("Head"):
   var head:=skeleton.global_transform*skeleton.get_bone_global_pose(int(bone_indices["Head"])).origin
   var target_height:=surface+.27+.12*lean+sin(cycle*TAU)*.035
   visual.position.y+=clampf(target_height-head.y,-1.2,1.2)
   head_height=target_height
 else:
  head_height=surface+.25
  visual.position.y+=lerpf(-.40,.48,lean)
  # Fallback model pivot stroke if a skeletal hero asset is unavailable.
  for side in ["L","R"]:
   var arm=actor.pivots.get("Arm_"+side)
   if arm is Node3D:arm.rotation.x=-.8+sin(clock*TAU/CYCLE)*.65
   var leg=actor.pivots.get("Leg_"+side)
   if leg is Node3D:leg.rotation.x=.3*sin(clock*TAU/CYCLE+(PI if side=="R" else 0.0))
 actor.attack=maxf(0.0,actor.attack-dt*2.0)
 actor.poise=maxf(0.0,actor.poise-dt)
 _effects(dt,surface,moving,audio_enabled)

func _effects(dt:float,surface:float,moving:float,audio_enabled:bool)->void:
 var forward:Vector3=-actor.global_basis.z.normalized()
 for i in range(rings.size()):
  var phase:float=fposmod(clock*.78+float(i)/float(rings.size()),1.0)
  var radius:=.20+phase*lerpf(.70,1.22,moving)
  var ring:=rings[i]
  var p:=actor.global_position+forward*(lean*.68-phase*.64*moving)
  p.y=surface+.06+float(i)*.006
  ring.global_position=p
  ring.scale=Vector3(radius,1.0,radius*(1.0+.24*moving))
  ring.rotation.y=actor.rotation.y
  ring_materials[i].set_shader_parameter("wake_alpha",(1.0-phase)*lerpf(.19,.32,moving))
  ring_materials[i].set_shader_parameter("wake_phase",phase)
  ring.show()
 stroke_clock-=dt
 if stroke_clock<=0.0 and moving>.10:
  stroke_clock=lerpf(.95,.58,moving)
  if audio_enabled and splash.stream:
   splash.pitch_scale=.95+.13*sin(clock*2.0)
   splash.play()
 if not audio_enabled and splash.playing:splash.stop()
