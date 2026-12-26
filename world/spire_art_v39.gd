extends RefCounted
## Original gothic roof and burnished cornice geometry. 20 angular sections,
## proper UVs, no alpha layers or light-node proliferation.
static func _profile(st:SurfaceTool,rows:Array,segments:int=20)->void:
 for j in range(rows.size()-1):
  var lower:Vector2=rows[j];var upper:Vector2=rows[j+1]
  if upper.x-lower.x<.0001:continue
  var slope:float=(upper.y-lower.y)/(upper.x-lower.x)
  for k in segments:
   var a:float=TAU*float(k)/segments;var b:float=TAU*float(k+1)/segments
   var points:Array[Vector3]=[
    Vector3(cos(a)*lower.y,lower.x,sin(a)*lower.y),
    Vector3(cos(b)*lower.y,lower.x,sin(b)*lower.y),
    Vector3(cos(b)*upper.y,upper.x,sin(b)*upper.y),
    Vector3(cos(a)*upper.y,upper.x,sin(a)*upper.y)]
   for v in [0,1,2,0,2,3]:
    var p:=points[v];var ang:=a if v==0 or v==3 else b
    st.set_normal(Vector3(cos(ang),-slope,sin(ang)).normalized())
    st.set_uv(Vector2(float(k+(1 if v==1 or v==2 else 0))/segments,p.y*.5))
    st.add_vertex(p)
# Radius in the roof uses an organic taper, with a low eave and high needle.
static func roof_profile(r:float,h:float)->Array[Vector2]:
 return [Vector2(0.,r*1.15),Vector2(h*.018,r*1.13),Vector2(h*.055,r*.96),Vector2(h*.19,r*.65),Vector2(h*.34,r*.42),Vector2(h*.48,r*.23),Vector2(h*.57,r*.095),Vector2(h*.62,.045)]
static func roof(r:float,h:float)->ArrayMesh:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var rr:=roof_profile(r,h);_profile(st,rr)
 # Actual underside/terminal solid caps; no open physical mesh top.
 for end in [0,rr.size()-1]:
  var row:Vector2=rr[end];var sign_:float=-1. if end==0 else 1.
  for k in 20:
   var a:float=TAU*k/20.;var b:float=TAU*(k+1)/20.
   var pts:Array[Vector3]=[Vector3(0,row.x,0),Vector3(cos(a)*row.y,row.x,sin(a)*row.y),Vector3(cos(b)*row.y,row.x,sin(b)*row.y)]
   if end==0:pts.reverse()
   for p in pts:
    st.set_normal(Vector3.UP*sign_);st.set_uv(Vector2(p.x,p.z)*.25);st.add_vertex(p)
 st.index();return st.commit()
static func _band(st:SurfaceTool,y:float,r:float,thick:float)->void:
 _profile(st,[Vector2(y-thick*.5,r-thick*.38),Vector2(y-thick*.30,r),Vector2(y+thick*.30,r),Vector2(y+thick*.5,r-thick*.38)])
static func jewelry(r:float,h:float)->ArrayMesh:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for t in [.035,.13,.465,.71,.935,.98]:
  _band(st,h*t,r*(1.-.18*t)+.08,r*(.067 if t<.94 else .095))
 # Paired eave/crown stringcourses. A lit warm accent reads at distance;
 # the physical slate/stone still dominates the actual spire silhouette.
 _band(st,h+r*.025,r*1.19,r*.09)
 _band(st,h+h*.055,r*.99,r*.05)
 _band(st,h+h*.19,r*.68,r*.043)
 _band(st,h+h*.34,r*.45,r*.038)
 # Actual crown finial, larger at base, narrow tip. No texture decal.
 _profile(st,[Vector2(h*1.62,.045),Vector2(h*1.632,r*.081),Vector2(h*1.65,r*.10),Vector2(h*1.67,r*.05),Vector2(h*1.70,.009)])
 st.index();return st.commit()
static func lancet()->ArrayMesh:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var outline:Array[Vector2]=[Vector2(-.5,-.5),Vector2(.5,-.5),Vector2(.5,.09)]
 # Two curved Gothic arcs with vertical spring and tall pointed apex.
 for i in range(1,9):
  var t:=float(i)/8.
  outline.append(Vector2(.50*(1.-pow(t,1.60)),.09+.41*t))
 for i in range(7,-1,-1):
  var t:=float(i)/8.
  outline.append(Vector2(-.50*(1.-pow(t,1.60)),.09+.41*t))
 for i in range(outline.size()):
  var pts:Array[Vector2]=[Vector2(0,-.12),outline[(i+1)%outline.size()],outline[i]]
  for p in pts:
   st.set_normal(Vector3.BACK);st.set_uv(p+Vector2(.5,.5));st.add_vertex(Vector3(p.x,p.y,0))
 st.index();return st.commit()
