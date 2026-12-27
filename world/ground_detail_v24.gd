extends RefCounted
## One low-cost geometry batch per species and cell. No alpha cards,
## billboard popping, per-blade nodes or new gameplay obstacles.
static func grass()->ArrayMesh:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for j in range(9):
  var a:float=j*2.39996;var f:=Vector3(cos(a),0,sin(a));var side:=Vector3(-f.z,0,f.x)
  var h:float=.15+.035*(j%5);var w:float=.012+.004*(j%3)
  var p:=f*(.015+.013*(j%4));var q:=p+f*.035+Vector3.UP*h*.48;var r:=p+f*.093+Vector3.UP*h*.82;var tip:=p+f*.17+Vector3.UP*h
  var points:Array[Vector3]=[p-side*w,p+side*w,q+side*w*.68,p-side*w,q+side*w*.68,q-side*w*.68,q-side*w*.68,q+side*w*.68,r+side*w*.31,q-side*w*.68,r+side*w*.31,r-side*w*.31,r-side*w*.31,r+side*w*.31,tip]
  for v in points:
   var u:float=clampf(v.y/h,0.,1.)
   st.set_color(Color(.13,.19,.065).lerp(Color(.40,.46,.21),u)*Color(1.-.07*(j%3),1.,.93+.035*(j%3)))
   st.set_uv(Vector2(v.x+.5,u));st.add_vertex(v)
 st.generate_normals();return st.commit()
static func fern()->ArrayMesh:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 # Fronds with slender curved leaflets and continuous central rachis.
 # Separate tapered blades, not large flat triangle fans.
 for j in range(7):
  var a:float=j*TAU/7.+.10*(j%3);var f:=Vector3(cos(a),0,sin(a));var side:=Vector3(-f.z,0,f.x)
  var length:float=.38+.065*(j%3);var height:float=.27+.06*(j%4)
  for i in range(7):
   var u:float=float(i)/7.;var next:float=float(i+1)/7.
   var p:=f*(length*u)+Vector3.UP*(.015+height*sin(u*PI*.82));var q:=f*(length*next)+Vector3.UP*(.015+height*sin(next*PI*.82))
   var sw:float=.006*(1.-u*.82)
   for v in [p-side*sw,p+side*sw,q+side*sw,p-side*sw,q+side*sw,q-side*sw]:
    st.set_color(Color(.12,.22,.08));st.set_uv(Vector2(v.x+.5,v.z+.5));st.add_vertex(v)
   var spread:float=.115*sin((u+.13)*PI)*(.90-.29*u)+.008
   for sign:float in [-1.,1.]:
    var delta:=side*sign*spread+f*(.049*(1.-u)+.014)
    var tip:=p+delta+Vector3.UP*(.018-.035*u)
    var center:=p+delta*.49+Vector3.UP*.008
    var across:=Vector3(-delta.z,0,delta.x).normalized()*(.023*sin((u+.12)*PI)+.003)
    var l:=center-across;var r:=center+across;var ridge:=center+Vector3.UP*.010
    for v in [p,l,ridge,p,ridge,r,l,tip,ridge,ridge,tip,r]:
     var h:float=clampf(v.y/height,0.,1.)
     st.set_color(Color(.085,.175,.065).lerp(Color(.28,.38,.16),h)*Color(.95+.04*(j%3),1.,.91))
     st.set_uv(Vector2(v.x+.5,v.z+.5));st.add_vertex(v)
 st.generate_normals();return st.commit()
static func foliage_material()->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.vertex_color_use_as_albedo=true;m.albedo_color=Color(.90,.95,.85);m.roughness=.98;m.cull_mode=BaseMaterial3D.CULL_DISABLED
 return m
static func weathered_rock()->ArrayMesh:
 var sphere:=SphereMesh.new();sphere.radius=1.;sphere.height=1.55;sphere.radial_segments=9;sphere.rings=5
 var a:Array=sphere.surface_get_arrays(0);var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
 for i in vertices.size():
  var v:=vertices[i];var r:float=1.+.11*sin(v.x*3.2+v.y*5.1+v.z*4.2)+.07*cos(v.z*6.3-v.x*2.8)
  vertices[i]=Vector3(v.x*r+v.y*.12,clampf(v.y*r,-.78,.71),v.z*r-v.y*.09)
 a[Mesh.ARRAY_VERTEX]=vertices
 a[Mesh.ARRAY_NORMAL]=null;a[Mesh.ARRAY_TANGENT]=null
 var st:=SurfaceTool.new();st.create_from_arrays(a);st.generate_normals();return st.commit()

## Low, original geometric wildflower cluster with curved blades and
## small curved daisies/seedheads. No billboards or image cutouts.
static func hamlet_meadow()->ArrayMesh:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var grass_mesh:=grass();st.append_from(grass_mesh,0,Transform3D(Basis.IDENTITY,Vector3.ZERO))
 for j in range(5):
  var a:float=float(j)*2.39996
  var f:=Vector3(cos(a),0,sin(a));var side:=Vector3(-f.z,0,f.x)
  var h:float=.26+.049*float(j%4)
  var base:Vector3=f*(.07+.021*(j%3));var middle:=base+f*.027+Vector3.UP*h*.57
  var top:=base+f*.055+Vector3.UP*h
  for segment in [[base,middle],[middle,top]]:
   var p:Vector3=segment[0];var q:Vector3=segment[1];var w:float=.007
   for v in [p-side*w,p+side*w,q+side*w,p-side*w,q+side*w,q-side*w]:
    st.set_color(Color(.18,.29,.09));st.add_vertex(v)
  # Two tapered leaves keep the silhouette visibly botanical.
  for sign_:float in [-1.,1.]:
   var leaf:=middle+side*sign_*.085+f*.038+Vector3.UP*.038
   var ridge:=middle.lerp(leaf,.48)+Vector3.UP*.008
   for v in [middle,ridge-f*.016,leaf,middle,leaf,ridge+f*.016]:
    st.set_color(Color(.22,.34,.105));st.add_vertex(v)
  # Petals are curved individual triangles around a small ochre center.
  # Muted ivory / dusty mauve field flowers, not bright emissive props.
  var petals:int=6 if j%2==0 else 5
  var col:Color=Color(.91,.84,.65) if j%2==0 else Color(.66,.42,.46)
  var radius:float=.060+.009*float(j%3)
  for k in range(petals):
   var angle:float=TAU*k/petals+a*.31
   var d:=Vector3(cos(angle),0,sin(angle));var n:=Vector3(-d.z,0,d.x)
   var inner:=top+d*.008;var tip:=top+d*radius+Vector3.UP*.011
   var left:=top+d*radius*.66-n*.019+Vector3.UP*.004
   var right:=top+d*radius*.66+n*.019+Vector3.UP*.004
   for v in [inner,left,tip,inner,tip,right]:
    st.set_color(col.lerp(Color(.95,.85,.66),.12 if v==tip else 0.));st.add_vertex(v)
   var e:=top+d*.014+Vector3.UP*.004
   var e2:=top+Vector3(cos(angle+TAU/petals),.30,sin(angle+TAU/petals))*.014
   for v in [top+Vector3.UP*.009,e,e2]:
    st.set_color(Color(.57,.38,.13));st.add_vertex(v)
 st.generate_normals();return st.commit()
