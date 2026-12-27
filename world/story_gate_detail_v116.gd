extends RefCounted
# Original ornamental raised iron portcullis, visibly open. The gate
# remains completely open and original collision and arch are untouched.
static func tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,ua:Vector2,ub:Vector2,uc:Vector2):
 st.set_uv(ua);st.add_vertex(a);st.set_uv(ub);st.add_vertex(b);st.set_uv(uc);st.add_vertex(c)
static func quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,uv_scale:Vector2=Vector2.ONE):
 tri(st,a,b,c,Vector2.ZERO,Vector2(1,0)*uv_scale,uv_scale)
 tri(st,a,c,d,Vector2.ZERO,uv_scale,Vector2(0,1)*uv_scale)
static func bar(st:SurfaceTool,a:Vector3,b:Vector3,width:float,depth:float,spike:bool=false):
 var axis:Vector3=(b-a).normalized()
 var u:Vector3=Vector3.FORWARD.cross(axis).normalized()
 var v:Vector3=axis.cross(u).normalized()
 var profile:Array[Vector2]=[Vector2(-.36,-.5),Vector2(.36,-.5),Vector2(.5,-.36),Vector2(.5,.36),Vector2(.36,.5),Vector2(-.36,.5),Vector2(-.5,.36),Vector2(-.5,-.36)]
 var lower:Array[Vector3]=[];var upper:Array[Vector3]=[]
 for q in profile:
  var off:Vector3=u*q.x*width+v*q.y*depth
  lower.append(a+off);upper.append(b+off)
 for i in range(8):
  var j:int=(i+1)%8
  quad(st,lower[i],lower[j],upper[j],upper[i],Vector2(.35,maxf(.2,a.distance_to(b)*.4)))
  if spike:tri(st,lower[j],lower[i],a-axis*.34,Vector2(0,0),Vector2(1,0),Vector2(.5,.5))
  else:tri(st,lower[j],lower[i],a,Vector2(0,0),Vector2(1,0),Vector2(.5,.5))
  tri(st,upper[i],upper[j],b,Vector2(0,0),Vector2(1,0),Vector2(.5,.5))
static func build(gate:Node3D)->Node3D:
 var root:=Node3D.new();root.name="GuidedOpenIronGateDetail";gate.add_child(root)
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(11):
  var x:float=(float(i)-5.)*.49
  bar(st,Vector3(x,6.04+absf(x)*.055,0.),Vector3(x,9.65,0.),.13,.16,true)
 for y:float in [6.83,7.52,8.18]:
  bar(st,Vector3(-2.58,y,.0),Vector3(2.58,y,.0),.15,.18,false)
 # Iron counter-bracing in the upper section; below it, unobstructed arch.
 for side:float in [-1.,1.]:
  bar(st,Vector3(side*2.41,6.86,.0),Vector3(side*.1,8.22,.0),.10,.14,false)
 st.generate_normals()
 var iron:=StandardMaterial3D.new();iron.resource_name="Original weathered raised iron"
 iron.albedo_texture=load("res://assets/world/house_Iron.png");iron.albedo_color=Color(.52,.50,.47)
 iron.roughness=.91;iron.metallic=.48;iron.metallic_specular=.22;iron.cull_mode=BaseMaterial3D.CULL_DISABLED
 st.set_material(iron);var mi:=MeshInstance3D.new();mi.name="RaisedPortcullisOpen";mi.mesh=st.commit();mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;root.add_child(mi)
 return root
