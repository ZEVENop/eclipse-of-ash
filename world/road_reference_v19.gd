extends RefCounted
## Original forged gold-star route markers. Two batched meshes, zero extra dynamic
## lights or bodies; existing parapets and deck collisions remain authoritative.
static func _gold()->ShaderMaterial:
 # One two-sided mesh/material using vertex alpha as the opaque
 # metal/glass selector. No transparent draw, no extra light or pass.
 var shader:=Shader.new()
 shader.code="""shader_type spatial;
 render_mode cull_disabled;
 void fragment(){
  float glass=step(.5,COLOR.a);
  ALBEDO=COLOR.rgb;
  METALLIC=mix(.80,.08,glass);
  ROUGHNESS=mix(.35,.27,glass);
  SPECULAR=.42;
  EMISSION=COLOR.rgb*mix(.09,.54,glass);
 }
 """
 var m:=ShaderMaterial.new();m.shader=shader
 return m

static func _iron()->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=Color(.10,.12,.16);m.metallic=.38;m.roughness=.73
 return m

static func _outline(outer:float,inner:float,z:float)->Array[Vector3]:
 var points:Array[Vector3]=[]
 for i in range(10):
  var a:=PI*.5+TAU*float(i)/10.
  var r:=outer if i%2==0 else inner
  points.append(Vector3(cos(a)*r,sin(a)*r,z))
 return points

static func _quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3)->void:
 for v in [a,b,c,a,c,d]:st.add_vertex(v)

static func _star()->ArrayMesh:
 # Extruded, narrow bevel and continuous metal border, not a flat emissive
 # cutout. Same original footprint and paired perpendicular visibility.
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 st.set_color(Color(.57,.33,.095,.10))
 var outer_front:=_outline(.46,.20,.047);var outer_back:=_outline(.46,.20,-.047)
 var inner_front:=_outline(.395,.165,.064);var inner_back:=_outline(.395,.165,-.064)
 var bevel_front:=_outline(.442,.190,.070);var bevel_back:=_outline(.442,.190,-.070)
 for i in range(10):
  var j:=(i+1)%10
  _quad(st,outer_front[i],outer_front[j],bevel_front[j],bevel_front[i])
  _quad(st,bevel_front[i],bevel_front[j],inner_front[j],inner_front[i])
  _quad(st,outer_back[j],outer_back[i],bevel_back[i],bevel_back[j])
  _quad(st,bevel_back[j],bevel_back[i],inner_back[i],inner_back[j])
  _quad(st,outer_front[j],outer_front[i],outer_back[i],outer_back[j])
  _quad(st,inner_front[i],inner_front[j],inner_back[j],inner_back[i])
 var front:=_outline(.395,.165,.052);var back:=_outline(.395,.165,-.052)
 for i in range(10):
  var j:=(i+1)%10
  var tone:=Color(.76+.045*(i%4),.44+.055*(i%4),.075+.030*(i%4),.90)
  for v in [front[i],front[j],Vector3(0,0,.087),back[j],back[i],Vector3(0,0,-.087)]:
   st.set_color(tone.lerp(Color(1.,.74,.21,.90),.45 if absf(v.z)>.08 else 0.))
   st.add_vertex(v)
 st.generate_normals();return st.commit()

static func _batch(parent:Node3D,label:String,mesh:Mesh,material:Material,transforms:Array[Transform3D])->void:
 if transforms.is_empty():return
 var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh;mm.instance_count=transforms.size()
 for i in range(transforms.size()):mm.set_instance_transform(i,transforms[i])
 var visual:=MultiMeshInstance3D.new();visual.name=label;visual.multimesh=mm;visual.material_override=material;visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(visual)

static func build_ascent(realm:Node3D)->void:
 var poles:Array[Transform3D]=[];var stars:Array[Transform3D]=[];var collars:Array[Transform3D]=[]
 for z in [-154.,-163.,-172.,-181.,-190.,-199.]:
  for side in [-1.,1.]:
   var p:Vector3=realm._ascent_edge(z,side)
   p.y+=1.27
   poles.append(Transform3D(Basis.from_scale(Vector3(.13,1.75,.13)),p+Vector3.UP*.875))
   collars.append(Transform3D(Basis.from_scale(Vector3(.32,.16,.32)),p+Vector3.UP*.11))
   collars.append(Transform3D(Basis.from_scale(Vector3(.24,.12,.24)),p+Vector3.UP*1.63))
   var top:=p+Vector3.UP*1.89
   for yaw in [0.,PI*.5]:stars.append(Transform3D(Basis(Vector3.UP,yaw),top))
 var group:=Node3D.new();group.name="GoldStarAscentMarkerLamps";realm.add_child(group)
 var shaft:=CylinderMesh.new();shaft.height=1.;shaft.top_radius=.43;shaft.bottom_radius=.50;shaft.radial_segments=10;shaft.rings=1
 _batch(group,"IronPolesAndCollars",shaft,_iron(),poles+collars)
 _batch(group,"DoubleFacetGoldStars",_star(),_gold(),stars)
 group.set_meta("marker_count",poles.size())
