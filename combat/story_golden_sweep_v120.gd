extends Node3D
## Original guided-story gold sword energy, not a giant opaque floating prop.
## The original five projectile hit tests and class power costs stay in Battle.
static var shared_wave:ArrayMesh
static var shared_cast:ArrayMesh
var age:=0.
var ribbon:MeshInstance3D
const DURATION:=1.25
const TONES:Array[Color]=[Color(.62,.25,.055,0.),Color(.91,.42,.12,.26),Color(1.,.83,.40,.82),Color(.99,.94,.71,.91),Color(.87,.41,.095,.22),Color(.55,.19,.035,0.)]
const BANDS:Array[float]=[-1.,-.56,-.13,.10,.55,1.]

static func _point(a:float,t:float,band:int,cast_arc:bool)->Vector3:
 var taper:float=pow(maxf(0.,sin(PI*t)),.42)
 var centre:float=2.05 if cast_arc else 1.02
 var width:float=(.30 if cast_arc else .11)*maxf(.015,taper)
 var r:float=centre+BANDS[band]*width
 var y:float=(.55*sin(a*.82)+.14*sin(2.*a)) if cast_arc else (.095*sin(a*.85))
 y+=BANDS[band]*(.038 if cast_arc else .014)*taper
 return Vector3(sin(a)*r,y,-cos(a)*r)

static func _v(st:SurfaceTool,t:float,band:int,cast_arc:bool)->void:
 var a:float=lerpf(-1.60,1.60,t) if cast_arc else lerpf(-.95,.95,t)
 var c:Color=TONES[band]
 c.a*=pow(maxf(0.,sin(PI*t)),.45)
 st.set_color(c)
 st.add_vertex(_point(a,t,band,cast_arc))

static func _mesh(cast_arc:bool)->ArrayMesh:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var n:int=36 if cast_arc else 24
 for i in range(n):
  var t:float=float(i)/float(n)
  var u:float=float(i+1)/float(n)
  for k in range(BANDS.size()-1):
   _v(st,t,k,cast_arc);_v(st,u,k,cast_arc);_v(st,u,k+1,cast_arc)
   _v(st,t,k,cast_arc);_v(st,u,k+1,cast_arc);_v(st,t,k+1,cast_arc)
 st.generate_normals()
 return st.commit()

static func wave_mesh()->ArrayMesh:
 if not is_instance_valid(shared_wave):shared_wave=_mesh(false)
 return shared_wave

static func cast_mesh()->ArrayMesh:
 if not is_instance_valid(shared_cast):shared_cast=_mesh(true)
 return shared_cast

static func material()->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
 m.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
 m.cull_mode=BaseMaterial3D.CULL_DISABLED
 m.vertex_color_use_as_albedo=true
 m.albedo_color=Color.WHITE
 return m

func configure(origin:Vector3,facing:Vector3)->void:
 name="GuidedGoldenSwordSweep"
 global_position=origin
 rotation.y=atan2(-facing.x,-facing.z)
 ribbon=MeshInstance3D.new()
 ribbon.name="FeatheredArc"
 ribbon.mesh=cast_mesh();ribbon.material_override=material()
 ribbon.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(ribbon)
 ribbon.position=Vector3(0,1.08,0)
 _pose(0.)

func _pose(t:float)->void:
 var swing:float=smoothstep(.02,.62,t)
 ribbon.rotation.y=lerpf(-1.03,.65,swing)
 ribbon.rotation.z=lerpf(-.36,.21,swing)
 var sc:float=lerpf(.58,1.52,smoothstep(.0,.56,t))
 ribbon.scale=Vector3(sc,sc,sc)
 var m:StandardMaterial3D=ribbon.material_override
 m.albedo_color=Color(1.,1.,1.,smoothstep(0.,.10,t)*pow(1.-smoothstep(.37,1.,t),1.45))

func _process(dt:float)->void:
 age+=dt
 _pose(clampf(age/DURATION,0.,1.))
 if age>=DURATION:queue_free()
