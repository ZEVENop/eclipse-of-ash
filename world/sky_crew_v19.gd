extends Node3D
## Ambient castle inhabitants. They have authored rigs and independent routes,
## never consume an enemy AI slot, and are loaded only near the viewer.
const Actor = preload("res://combat/actor.gd")
const BroomPose = preload("res://world/broom_pose.gd")
const SurfaceBatch = preload("res://world/skinned_surface_batches_v103.gd")
const MODELS = [
 "res://assets/actors/b05_25_coven_witch.glb",
 "res://assets/actors/b05_26_dark_warlock.glb",
 "res://assets/actors/b05_28_hollow_winged_knight.glb"
]
const ROLES = ["witch","warlock","sky_patrol"]
const MAX_ACTIVE_CASTLES = 2
const LOAD_DISTANCE = 125.0
const LEAVE_DISTANCE = 145.0
var retro: Node3D
var hero: Node3D
var crews: Array[Dictionary] = []
var material_batching:=true
var age: float = 0.0
var scan: float = 0.0

func build(world: Node3D) -> void:
 retro = world
 name = "AirborneCitadelCrew"
 for f in retro.floaters:
  crews.append({"castle":f.node,"actors":[],"time":0.0,"active":false,"target":Vector3.ZERO})
 set_process(true)

func _process(dt: float) -> void:
 var camera := get_viewport().get_camera_3d()
 if not camera and not is_instance_valid(hero): return
 var viewer: Vector3 = camera.global_position if camera else hero.global_position
 var player: Vector3 = hero.global_position if is_instance_valid(hero) else viewer
 update_crew(dt, viewer, player)

func update_crew(dt: float, viewer: Vector3, player: Vector3) -> void:
 age += dt
 scan += dt
 if scan >= .30:
  scan = 0
  var ranked: Array[Dictionary] = crews.duplicate()
  ranked.sort_custom(func(a,b): return a.castle.global_position.distance_squared_to(viewer) < b.castle.global_position.distance_squared_to(viewer))
  var created := false
  for i in range(ranked.size()):
   var c: Dictionary = ranked[i]
   var distance: float = c.castle.global_position.distance_to(viewer)
   var want: bool = i < MAX_ACTIVE_CASTLES and distance < (LEAVE_DISTANCE if c.active else LOAD_DISTANCE)
   c.active = want
   if not want:
    for a in c.actors:
     remove_child(a)
     a.queue_free()
    c.actors.clear()
   elif c.actors.size() < MODELS.size() and not created:
    _add_resident(c)
    created = true
 for c in crews:
  if not c.active: continue
  c.time += dt
  for i in range(c.actors.size()):
   var a: Node3D = c.actors[i]
   if i == 2: _patrol(c,a,dt)
   else: _caster(c,a,i,player,dt)

func _add_resident(c: Dictionary) -> void:
 var i: int = c.actors.size()
 var a := Actor.new()
 a.name = ["CitadelWitch","CitadelWizard","WingedCitadelGuard"][i]
 add_child(a)
 # Vary actor kind without allowing the source's alternate random witch mesh.
 a.configure(MODELS[i],ROLES[i],100.0,Vector3.ZERO,1.02 if i==0 else (.94 if i==1 else 1.35))
 a.set_meta("citadel_role",ROLES[i])
 a.set_meta("is_ambient_citadel_crew",true)
 a.set_meta("flight_time",0.0)
 a.set_meta("next_departure",age+float(i)*3.0+2.0)
 if i<2: _make_broom(a)
 if i==1:
  # The original skinned book has its own FloatingBook bone and authored
  # movement in every action. Do not create a duplicate large prop.
  var grimoire:=a.visual.find_children("*Grimoire*","MeshInstance3D",true,false)
  if not grimoire.is_empty(): a.set_meta("book",grimoire[0])
  a.set_meta("authored_grimoire",a.rig.skeleton.find_bone("FloatingBook")>=0)
 if i==2 and a.rig:
  a.set_meta("authored_sky_flight",a.rig.install_sky_knight_flight())
  a.rig.play_state("fly",9.0)
 if a.visual:
  for m in a.visual.find_children("*","MeshInstance3D",true,false):
   m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 if a.visual:
  if a.rig:a.rig.begin_surface_layout_change()
  var records:Array[Dictionary]=SurfaceBatch.prepare(a.visual)
  a.set_meta("ambient_skin_batches",records)
  if not material_batching:SurfaceBatch.set_enabled(records,false)
 c.actors.append(a)

func set_material_batching(enabled:bool)->void:
 material_batching=enabled
 for c in crews:
  for a in c.actors:
   if is_instance_valid(a):
    if a.rig:a.rig.begin_surface_layout_change()
    SurfaceBatch.set_enabled(a.get_meta("ambient_skin_batches",[]),enabled)

func _make_broom(a: Node3D) -> void:
 var broom:=Node3D.new()
 broom.name="CitadelBroom"
 a.add_child(broom)
 a.set_meta("broom",broom)
 a.set_meta("broom_scale",a.visual.scale.x)
 var wood:=StandardMaterial3D.new()
 wood.albedo_color=Color(.31,.17,.075);wood.roughness=.9
 var straw:=StandardMaterial3D.new()
 straw.albedo_color=Color(.62,.43,.19);straw.roughness=1.0
 straw.vertex_color_use_as_albedo=true
 var binding:=StandardMaterial3D.new()
 binding.albedo_color=Color(.44,.32,.15);binding.metallic=.35;binding.roughness=.73
 # Three batched surfaces: tapered wood shaft, visibly separated straw
 # reeds and two genuine bindings. Only visible in aerial travel.
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(wood)
 _broom_cylinder(st,.034,.045,2.18,8,Vector3(0,0,-.13),Vector3(PI*.5,0,0))
 var mesh:=st.commit()
 var brush:=SurfaceTool.new();brush.begin(Mesh.PRIMITIVE_TRIANGLES);brush.set_material(straw)
 for j in range(19):
  var angle:=float(j)*TAU/19.0
  var radius:=.045+float(j%4)*.016
  var pt:=Vector3(cos(angle)*radius,sin(angle)*radius,1.07)
  var tip:=Vector3(cos(angle)*(.15+.025*float(j%3)),sin(angle)*(.15+.025*float(j%3)),1.49+.09*sin(float(j)*2.3))
  _broom_reed(brush,pt,tip,.024+.005*float(j%3),j)
 brush.commit(mesh)
 var belt:=SurfaceTool.new();belt.begin(Mesh.PRIMITIVE_TRIANGLES);belt.set_material(binding)
 for z in [.98,1.055]:_broom_cylinder(belt,.115,.099,.045,12,Vector3(0,0,z),Vector3(PI*.5,0,0))
 belt.commit(mesh)
 var m:=MeshInstance3D.new();m.mesh=mesh;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 broom.add_child(m);broom.hide()

func _broom_cylinder(st:SurfaceTool,r1:float,r2:float,h:float,sides:int,p:Vector3,r:Vector3)->void:
 var c:=CylinderMesh.new();c.top_radius=r1;c.bottom_radius=r2;c.height=h;c.radial_segments=sides
 st.append_from(c,0,Transform3D(Basis.from_euler(r),p))

func _broom_reed(st:SurfaceTool,p:Vector3,q:Vector3,rad:float,index:int)->void:
 var axis:Vector3=(q-p).normalized()
 var u:Vector3=axis.cross(Vector3.UP).normalized()
 var v:Vector3=axis.cross(u)
 var color:Color=Color(.72+.025*float(index%5),.65+.045*float(index%5),.47+.06*float(index%5))
 for side in range(5):
  var a:float=float(side)*TAU/5.0;var b:float=float(side+1)*TAU/5.0
  var n1:Vector3=(u*cos(a)+v*sin(a));var n2:Vector3=(u*cos(b)+v*sin(b))
  var pts:Array[Vector3]=[p+n1*rad,p+n2*rad,q+n2*rad*.18,p+n1*rad,q+n2*rad*.18,q+n1*rad*.18]
  for k in range(6):
   st.set_color(color);st.set_normal(n1 if k in [0,3,5] else n2);st.add_vertex(pts[k])

func _patrol(c: Dictionary,a: Node3D,dt: float) -> void:
 var castle: Node3D = c.castle
 var ang: float = age*.32 + float(crews.find(c))*2.1
 var pos: Vector3 = castle.to_global(Vector3(22.0*cos(ang),9.0+1.4*sin(ang*2),-2.0+22.0*sin(ang)))
 _move(a,pos,dt)
 if a.rig: a.rig.play_state("fly",9.0)

func _caster(c: Dictionary,a: Node3D,i: int,player: Vector3,dt: float) -> void:
 var castle: Node3D = c.castle
 var lane: float = -2.8 if i==0 else 2.8
 # Occupy the side aisles, not the player's central walking/camera lane.
 # Narrow to the original doorway offset only on departure and return.
 var lane_side:float=signf(lane)
 var home: Vector3 = castle.to_global(Vector3(lane,.10,4.8+sin(age*.60+float(i)*2)*.75))
 var gate: Vector3 = castle.to_global(Vector3(lane_side*1.15,.12,12.3))
 var exit: Vector3 = castle.to_global(Vector3(lane_side*1.15,4.0,20.0))
 var t: float = a.get_meta("flight_time")
 if t<=0 and age>=float(a.get_meta("next_departure")) and castle.global_position.distance_to(player)<105.0:
  # Player snapshot, never fly downward through the terrain or directly into them.
  var away:=Vector3(player.x-exit.x,0,player.z-exit.z)
  if away.length()<7.0:away=castle.global_basis.z*12.0
  if away.length()>75.0:away=away.normalized()*75.0
  var target:=Vector3(exit.x+away.x, maxf(player.y+5.0,5.0),exit.z+away.z)
  a.set_meta("flight_target",target)
  t=.001
 if t>0: t+=dt
 var pos: Vector3=home
 var flying:=false
 if t>0 and t<=2.0:
  pos=home.lerp(gate,smoothstep(0,2,t))
 elif t>2.0 and t<=4.0:
  flying=true
  pos=gate.lerp(exit,smoothstep(2,4,t))
 elif t>4.0 and t<=15.0:
  flying=true
  var u:=clampf((t-4.0)/11.0,0,1)
  if u>.5:u=1.0-u
  u*=2.0
  var dest: Vector3 = a.get_meta("flight_target",exit)
  var side:=Vector3(dest.z-exit.z,0,exit.x-dest.x).normalized()
  pos=exit.lerp(dest,smoothstep(0,1,u))+side*sin(u*TAU*1.5)*sin(u*PI)*4.0+Vector3.UP*sin(u*PI)*2.2
 elif t>15.0 and t<=17.0:
  flying=true
  pos=exit.lerp(gate,smoothstep(15,17,t))
 elif t>17.0 and t<=19.0:
  pos=gate.lerp(home,smoothstep(17,19,t))
 elif t>19.0:
  t=0.0
  a.set_meta("next_departure",age+12.0+float(i)*4)
 a.set_meta("flight_time",t)
 var broom: Node3D = a.get_meta("broom")
 broom.visible=flying
 # The authored grimoire follows its original skeletal animation.
 if not flying and a.rig and is_instance_valid(a.rig.skeleton):
  a.rig.skeleton.clear_bones_global_pose_override()
 var motion:Vector3=(pos-a.global_position)/maxf(dt,.001)
 var lateral:float=motion.dot(a.global_basis.x)
 _move(a,pos,dt)
 if flying:
  a.rotation.z=lerpf(a.rotation.z,clampf(-lateral*.045,-.24,.24),minf(1.0,dt*4.0))
  a.rotation.x=lerpf(a.rotation.x,clampf(-motion.y*.018,-.16,.16),minf(1.0,dt*4.0))
  if a.rig: a.rig.play_state("idle")
  BroomPose.apply(a)
 elif a.rig:
  a.rotation.z=lerpf(a.rotation.z,0.0,minf(1.0,dt*5.0))
  a.rotation.x=lerpf(a.rotation.x,0.0,minf(1.0,dt*5.0))
  a.rig.locomotion(clampf(Vector2(motion.x,motion.z).length(),0.0,2.9),1.85,5.5)

func _move(a: Node3D,p: Vector3,dt: float) -> void:
 var delta:=p-a.global_position
 if Vector2(delta.x,delta.z).length()>.02:
  var yaw:=atan2(-delta.x,-delta.z)
  a.rotation.y=lerp_angle(a.rotation.y,yaw,minf(1.0,dt*6.0))
 a.global_position=p
