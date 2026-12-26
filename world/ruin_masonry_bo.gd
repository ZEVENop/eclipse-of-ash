extends RefCounted
## One closed, weathered ruin mesh: individually broken ashlar stones, bevels,
## staggered bond, chipped upper silhouette. Uses original licensed stone
## scan, one material, same existing six camp transforms.
static func build()->ArrayMesh:
 var st:=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 # Each course has uneven heights and interrupted top. Keep all geometry
 # inside the original unit wall envelope and small dark mortar grooves.
 var courses:Array=[
  {"y0":-.50,"y1":-.28,"edges":[-.50,-.22,.06,.31,.50],"top":[-.28,-.28,-.28,-.28]},
  {"y0":-.28,"y1":-.06,"edges":[-.50,-.35,-.04,.23,.50],"top":[-.06,-.06,-.06,-.06]},
  {"y0":-.06,"y1":.16,"edges":[-.48,-.21,.06,.32,.48],"top":[.15,.16,.16,.12]},
  {"y0":.16,"y1":.38,"edges":[-.43,-.13,.19,.38],"top":[.29,.37,.22]},
  {"y0":.38,"y1":.50,"edges":[-.13,.04,.19],"top":[.43,.49]}
 ]
 var rng:=RandomNumberGenerator.new();rng.seed=560184
 for course in courses:
  var edges:Array=course.edges
  for i in range(edges.size()-1):
   var y0:float=course.y0+(.007 if course.y0>-.5 else 0.)
   var y1:float=course.top[i]
   if y1-y0<.035:continue
   var x0:float=edges[i]+.006;var x1:float=edges[i+1]-.006
   var z0:float=-.46+rng.randf_range(-.025,.026)
   var z1:float=.46+rng.randf_range(-.026,.025)
   _stone(st,x0,x1,y0,y1,z0,z1,rng)
 # Recessed compact backing within the joints. Keeps the ruin physically
 # solid without obscuring the weathered front faces or broken silhouette.
 _stone(st,-.46,.46,-.50,.12,-.35,.35,rng)
 st.generate_tangents()
 return st.commit()
static func _stone(st:SurfaceTool,x0:float,x1:float,y0:float,y1:float,z0:float,z1:float,rng:RandomNumberGenerator):
 var b:float=minf(.025,(x1-x0)*.13)
 var h:float=minf(.022,(y1-y0)*.17)
 var ring:Array[Vector2]=[
  Vector2(x0+b,z0),Vector2(x1-b,z0),Vector2(x1,z0+b),Vector2(x1,z1-b),
  Vector2(x1-b,z1),Vector2(x0+b,z1),Vector2(x0,z1-b),Vector2(x0,z0+b)
 ]
 var rings:Array=[]
 var cx:float=(x0+x1)*.5;var cz:float=(z0+z1)*.5
 for row in range(4):
  var rr:Array[Vector3]=[]
  for j in range(8):
   var p:Vector2=ring[j]
   var inset:float=.10 if row in [0,3] else 0.
   var x:float=lerpf(p.x,cx,inset)
   var z:float=lerpf(p.y,cz,inset)
   var y:float=[y0,y0+h,y1-h,y1][row]
   if row>=2:y+=rng.randf_range(-.008,.008)
   rr.append(Vector3(x,y,z))
  rings.append(rr)
 var shade:float=rng.randf_range(.81,1.0)
 # Godot clockwise front-facing triangles. Compute outward normals
 # independently so nonplanar chipped stones are genuinely faceted.
 for r in range(3):
  for j in range(8):
   var k:int=(j+1)%8
   _quad(st,rings[r][j],rings[r+1][j],rings[r+1][k],rings[r][k],shade)
 for j in range(1,7):
  _tri(st,rings[0][0],rings[0][j],rings[0][j+1],shade*.88)
  _tri(st,rings[3][0],rings[3][j+1],rings[3][j],shade)
static func _quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,shade:float):
 _tri(st,a,b,c,shade);_tri(st,a,c,d,shade)
static func _tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,shade:float):
 var n:Vector3=(b-a).cross(c-a).normalized()
 for p in [a,c,b]:
  var uv:Vector2
  # Planar mapping with fixed density, using existing seamless rock chroma.
  if absf(n.y)>.55:uv=Vector2(p.x,p.z)*2.3
  elif absf(n.x)>.55:uv=Vector2(p.z,p.y)*2.3
  else:uv=Vector2(p.x,p.y)*2.3
  st.set_normal(n);st.set_uv(uv);st.set_color(Color(shade,shade,shade));st.add_vertex(p)
