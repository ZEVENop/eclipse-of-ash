extends Node3D
## Real tapered turbulent volume, one bounded mesh per jaw, no collision or
## added dynamic lights. Uses baked shared 3-D noise and one fetch per sample.
## Tiny sparks complement the coherent flame; no large luminous spheres.
const VOLUME_SHADER=preload("res://world/dragon_flame_volume.gdshader")
const TURBULENCE=preload("res://assets/fx/dragon_turbulence.res")
const COUNT:=18
const GROW_TIME:=0.23
static var _volume_mesh:CylinderMesh
static var _spark_mesh:ArrayMesh
static var _spark_material:StandardMaterial3D
var age:=0.0
var duration:=1.35
var reach:=25.0
var active:=true
var ember_count:=COUNT
var sample_count:=8
var quality_tier:="medium"
var stream:MultiMeshInstance3D
var jet:MeshInstance3D
var jet_mat:ShaderMaterial
var hot:=Color(1,.98,.76)
var warm:=Color(1,.62,.065)
var edge:=Color(1,.18,.014)
var smoke:=Color(.22,.15,.115)
var tip:=Color(.93,.16,.025)
var extent:=0.0
var radius:=0.35
var phase:=0.0
var jaw_actor:WeakRef
var jaw_skeleton:WeakRef
var jaw_index:=-1
var jaw_offset:=-.8
var aim_direction:=Vector3.FORWARD
var ground_realm:WeakRef
var ground_fade_clock:=0.0

func _quality(override:String)->String:
 if override in ["low","medium","high"]:return override
 var mobile:=OS.has_feature("mobile") or OS.has_feature("android")
 var cursor:=get_parent()
 while is_instance_valid(cursor):
  if "realm" in cursor and is_instance_valid(cursor.realm):
   var realm_node:Node=cursor.realm
   if "quality" in realm_node:
    var q:=str(realm_node.quality)
    if q in ["low","medium","high"]:
     if mobile and q=="high":return "medium"
     if mobile and q=="medium" and get_viewport().scaling_3d_scale<.70:return "low"
     return q
  cursor=cursor.get_parent()
 return "low" if mobile else "medium"

static func _make_meshes()->void:
 if not is_instance_valid(_volume_mesh):
  _volume_mesh=CylinderMesh.new()
  _volume_mesh.top_radius=.20
  _volume_mesh.bottom_radius=1.0
  _volume_mesh.height=1.0
  _volume_mesh.radial_segments=14
  _volume_mesh.rings=0
  _volume_mesh.cap_top=true
  _volume_mesh.cap_bottom=true
 if not is_instance_valid(_spark_mesh):
  # Tiny tapered spark diamonds, 8 tris each and visible from any direction.
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  var nose:=Vector3(0,0,-.5);var tail:=Vector3(0,0,.5)
  var cross_ring:=[Vector3(.09,0,.05),Vector3(0,.09,.05),Vector3(-.09,0,.05),Vector3(0,-.09,.05)]
  for i in range(4):
   var j:=(i+1)%4
   for p in [nose,cross_ring[i],cross_ring[j],tail,cross_ring[j],cross_ring[i]]:st.add_vertex(p)
  st.generate_normals();_spark_mesh=st.commit()
 if not is_instance_valid(_spark_material):
  _spark_material=StandardMaterial3D.new()
  _spark_material.albedo_color=Color.WHITE
  _spark_material.vertex_color_use_as_albedo=true
  _spark_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  _spark_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
  _spark_material.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
  _spark_material.cull_mode=BaseMaterial3D.CULL_DISABLED

func configure(kind:String,length_:float=25.0,quality_override:String="")->void:
 reach=maxf(1.0,length_)
 # World-space plume length and width must not inherit an actor's model
 # scaling (flyby effects are parented to dragons, battle FX to Battle).
 top_level=true
 global_transform=Transform3D(Basis.IDENTITY,global_position)
 phase=fmod(float(get_instance_id()%10007)*.6180339,6.2831853)
 var scope:=get_parent()
 while is_instance_valid(scope):
  if "realm" in scope and is_instance_valid(scope.realm) and scope.realm.has_method("height_at"):
   ground_realm=weakref(scope.realm)
   break
  scope=scope.get_parent()
 quality_tier=_quality(quality_override)
 var mobile:=OS.has_feature("mobile") or OS.has_feature("android")
 sample_count=5 if quality_tier=="low" else ((7 if mobile else 9) if quality_tier=="medium" else 12)
 ember_count=6 if quality_tier=="low" else (10 if quality_tier=="medium" else COUNT)
 if kind=="dragon_frost":
  hot=Color(.97,1,1);warm=Color(.48,.83,1);edge=Color(.08,.28,.85);smoke=Color(.29,.41,.53);tip=Color(.22,.49,1)
 elif kind=="dragon_emerald":
  hot=Color(1,1,.8);warm=Color(.53,1,.22);edge=Color(.13,.58,.08);smoke=Color(.22,.29,.14);tip=Color(.62,.94,.09)
 elif kind in ["dragon_onyx","dragon_sky_patrol"]:
  hot=Color(1,.96,.70);warm=Color(1,.48,.045);edge=Color(.85,.085,.018);smoke=Color(.18,.105,.15);tip=Color(.9,.10,.025)
 _make_meshes()
 jet=MeshInstance3D.new()
 jet.name="BoundedTurbulentFlame"
 jet.mesh=_volume_mesh
 jet.rotation.x=PI*.5
 jet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 jet_mat=ShaderMaterial.new();jet_mat.shader=VOLUME_SHADER
 jet_mat.set_shader_parameter("turbulence",TURBULENCE)
 jet_mat.set_shader_parameter("hot_color",hot)
 jet_mat.set_shader_parameter("warm_color",warm)
 jet_mat.set_shader_parameter("edge_color",edge)
 jet_mat.set_shader_parameter("smoke_color",smoke)
 jet_mat.set_shader_parameter("phase",phase)
 jet_mat.set_shader_parameter("samples",sample_count)
 jet.material_override=jet_mat
 add_child(jet)
 stream=MultiMeshInstance3D.new();stream.name="TinyEmberStreaks"
 var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true
 mm.mesh=_spark_mesh;mm.instance_count=ember_count;stream.multimesh=mm
 stream.material_override=_spark_material
 var spark_bounds:=.30+reach*.13
 stream.custom_aabb=AABB(Vector3(-spark_bounds,-spark_bounds,-reach-.5),Vector3(spark_bounds*2.0,spark_bounds*2.0,reach+1.0))
 stream.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(stream)
 name="AnimatedDragonFireBreath"
 # Creation happens before the first placement; don't briefly render a unit
 # box at the world origin.
 jet.visible=false;stream.visible=false

## Optional render-frame jaw binding. Combat still owns the attack vector,
## duration and damage cone through step(). Animation can interpolate after
## physics; refreshing only the source plane prevents a visible floating
## mouth gap on fast-moving/flying bosses.
func bind_jaw(actor:Node3D,bone_name:String,forward_offset:float=-.8)->void:
 jaw_actor=weakref(actor)
 jaw_offset=forward_offset
 if "rig" not in actor or not is_instance_valid(actor.rig) or not is_instance_valid(actor.rig.skeleton):return
 var sk:Skeleton3D=actor.rig.skeleton
 jaw_index=sk.find_bone(bone_name)
 if jaw_index<0:return
 jaw_skeleton=weakref(sk)
 process_priority=100
 set_process(true)

func _process(_dt:float)->void:
 if not active or jaw_index<0 or jaw_actor==null or jaw_skeleton==null:return
 var a:Node3D=jaw_actor.get_ref()
 var sk:Skeleton3D=jaw_skeleton.get_ref()
 if not is_instance_valid(a) or not is_instance_valid(sk):return
 var origin:Vector3=sk.global_transform*sk.get_bone_global_pose(jaw_index).origin+a.global_transform.basis.z*jaw_offset
 if origin.distance_squared_to(global_position)>0.000001:_place(origin,aim_direction)

func _place(origin:Vector3,direction:Vector3)->void:
 global_position=origin
 look_at(origin+direction,Vector3.UP if absf(direction.dot(Vector3.UP))<.95 else Vector3.FORWARD)

func _terrain_fade(dt:float,origin:Vector3)->void:
 if ground_realm==null or aim_direction.y>-.10:return
 ground_fade_clock-=dt
 if ground_fade_clock>0.0:return
 ground_fade_clock=.12
 var terrain:Node=ground_realm.get_ref()
 if not is_instance_valid(terrain):return
 var target:=origin+aim_direction*extent
 var floor_y:float=terrain.height_at(target.x,target.z)
 if target.y>floor_y+1.8 or origin.y<floor_y+.6:
  jet_mat.set_shader_parameter("terrain_fade",0.0);return
 var travel:=clampf((origin.y-floor_y)/maxf(.1,-aim_direction.y),0.0,extent)
 var impact:=origin+aim_direction*travel
 floor_y=terrain.height_at(impact.x,impact.z)
 jet_mat.set_shader_parameter("terrain_floor",floor_y)
 jet_mat.set_shader_parameter("terrain_fade",1.0 if origin.y>floor_y+.6 else 0.0)

func step(dt:float,origin:Vector3,direction:Vector3)->bool:
 age+=dt
 if age>=duration:
  active=false;queue_free();return false
 aim_direction=direction.normalized() if direction.length()>.001 else Vector3.FORWARD
 _place(origin,aim_direction)
 extent=clampf(age/GROW_TIME,.08,1.0)*reach
 radius=.30+extent*.13
 var tail_fade:=clampf((duration-age)/.30,0.0,1.0)
 # Closed frustum local +Y mouth -> global here, local -Y tip -> -Z.
 jet.position=Vector3(0,0,-extent*.5)
 jet.scale=Vector3(radius,extent,radius)
 jet.visible=true
 jet_mat.set_shader_parameter("physical_aspect",extent/radius)
 jet_mat.set_shader_parameter("clock",age)
 jet_mat.set_shader_parameter("opacity",tail_fade)
 _terrain_fade(dt,origin)
 stream.visible=true
 # A near-camera spark can project into an enormous luminous triangle.
 # Fade each instance in actual camera space, without extra draw calls.
 var camera:=get_viewport().get_camera_3d()
 var eye:=to_local(camera.global_position) if is_instance_valid(camera) else Vector3.INF
 for i in range(ember_count):
  # Deterministically advected tiny sparks, never large fireballs. Fade at
  # both ends; sparks follow the hot gas but stay within the visual cone.
  var t:=fposmod(float(i)/float(ember_count)+age*1.55+phase*.07,1.0)
  var spin:=float(i)*2.399963+age*3.6+phase
  var r:=radius*(.08+.8*t)*sqrt(fmod(float(i)*.618034,.98))*.80
  var p:=Vector3(cos(spin)*r,sin(spin)*r,-extent*t)
  var size:=.11+.22*t
  var col:=hot.lerp(warm,smoothstep(.0,.40,t)).lerp(tip,smoothstep(.4,1.0,t))
  col.a=tail_fade*smoothstep(.02,.10,t)*(1.-smoothstep(.72,1.0,t))*.73
  if eye.is_finite():col.a*=smoothstep(.9,3.0,eye.distance_to(p))
  var xform:=Transform3D(Basis.from_scale(Vector3(size,size,size*2.7)),p)
  stream.multimesh.set_instance_transform(i,xform);stream.multimesh.set_instance_color(i,col)
 return true
