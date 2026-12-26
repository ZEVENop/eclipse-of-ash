extends RefCounted
## Royal hall only: existing wall/door/king/route and all physical collision
## locations stay exactly as authored. New original textiles, real Gothic
## tracery and chair silhouettes are merged material batches.
const W:="res://assets/world/"
const PBR:="res://assets/pbr/"
static func _pbr(p:Node3D,key:String,base:String,tint:Color,strength:float)->void:
 var m:StandardMaterial3D=p.mats[key]
 m.albedo_texture=load(PBR+base+"_diff.jpg");m.albedo_color=tint
 m.normal_texture=load(PBR+base+"_nor_gl.jpg");m.normal_scale=strength
 m.normal_enabled=p.realm.quality=="high"
 m.roughness=.90
 var rough:Texture2D=load(PBR+base+"_rough.jpg")
 m.roughness_texture=rough if p.realm.quality=="high" else null
 m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
 m.set_meta("v22_detail_roughness",rough)
 p.realm.surface_amendments["royal_hall_"+key]=m

static func setup(p:Node3D)->void:
 # Real licensed weathered stone rather than flat checkerboard blocks.
 _pbr(p,"wall","castle_brick_01",Color(.57,.62,.69),.42)
 p.mats.wall.uv1_scale=Vector3.ONE*.52
 _pbr(p,"floor","cobblestone_floor_04",Color(.66,.69,.72),.38)
 p.mats.floor.uv1_scale=Vector3.ONE*.55
 _pbr(p,"trim","castle_brick_01",Color(.76,.79,.83),.32)
 p.mats.trim.uv1_scale=Vector3.ONE*.72
 p._material("hall_chair",PBR+"wood_planks_dirt_diff.jpg",Color(.39,.35,.33))
 _pbr(p,"hall_chair","wood_planks_dirt",Color(.39,.35,.33),.30)
 p.mats.hall_chair.uv1_scale=Vector3.ONE*.86
 p._material("hall_brass","",Color(.54,.39,.20))
 p.mats.hall_brass.metallic=.56;p.mats.hall_brass.roughness=.62
 p._material("hall_velvet",W+"royal_hall_velvet_cu.png",Color(.88,.88,.9))
 p.mats.hall_velvet.uv1_scale=Vector3.ONE*1.3;p.mats.hall_velvet.cull_mode=BaseMaterial3D.CULL_DISABLED
 p._material("hall_carpet",W+"royal_hall_carpet_cu.png",Color(.94,.92,.88))
 p.mats.hall_carpet.uv1_triplanar=false;p.mats.hall_carpet.roughness=1.
 p._material("hall_glass",W+"royal_hall_glass_cu.png",Color(.86,.88,.89))
 var glass:StandardMaterial3D=p.mats.hall_glass
 glass.uv1_triplanar=false;glass.cull_mode=BaseMaterial3D.CULL_DISABLED
 glass.roughness=.42;glass.emission_enabled=true;glass.emission_texture=glass.albedo_texture
 glass.emission=Color(.63,.71,.82);glass.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY;glass.emission_energy_multiplier=.65

# Same original 36 x 45 terrain-supported paving, same ground delta,
# corrected clockwise winding. No new physics bodies.
static func paving(p:Node3D,x:float,z:float,width:float,length:float)->void:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(p.mats.floor)
 var nx:=ceili(width);var nz:=ceili(length)
 for i in range(nx):
  for j in range(nz):
   var x0:=x-width*.5+width*float(i)/nx;var x1:=x-width*.5+width*float(i+1)/nx
   var z0:=z-length*.5+length*float(j)/nz;var z1:=z-length*.5+length*float(j+1)/nz
   for v in [Vector2(x0,z0),Vector2(x1,z0),Vector2(x1,z1),Vector2(x0,z0),Vector2(x1,z1),Vector2(x0,z1)]:
    var world:Vector3=p.grounded(v.x,v.y)
    st.set_uv(v*.26);st.add_vertex(Vector3(v.x,world.y-p.anchor.y+.045,v.y))
 st.generate_normals();st.index()
 var mi:=MeshInstance3D.new();mi.name="RoyalTerrainPaving";mi.mesh=st.commit();mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;p.complex_root.add_child(mi)

static func carpet(p:Node3D)->void:
 # Subtle terrain-conforming runner, never a floating slab or extra step.
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(p.mats.hall_carpet)
 var nx:int=10;var nz:int=48
 for i in range(nx):
  for j in range(nz):
   var x0:=lerpf(-1.575,1.575,float(i)/nx);var x1:=lerpf(-1.575,1.575,float(i+1)/nx)
   var z0:=lerpf(-16.25,4.25,float(j)/nz);var z1:=lerpf(-16.25,4.25,float(j+1)/nz)
   for v in [Vector2(x0,z0),Vector2(x1,z0),Vector2(x1,z1),Vector2(x0,z0),Vector2(x1,z1),Vector2(x0,z1)]:
    var world:Vector3=p.grounded(v.x,v.y)
    st.set_uv(Vector2((v.x+1.575)/3.15,(v.y+16.25)/20.5));st.add_vertex(Vector3(v.x,world.y-p.anchor.y+.071,v.y))
 st.generate_normals();st.index()
 var mi:=MeshInstance3D.new();mi.name="RoyalWovenRunner";mi.mesh=st.commit();mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;p.complex_root.add_child(mi)

static func _lancet(width:float,base:float,spring:float,peak:float)->Array[Vector2]:
 var q:Array[Vector2]=[Vector2(-width,base),Vector2(width,base)]
 for i in range(9):
  var t:float=float(i)/8.;q.append(Vector2(width*pow(1.-t,.8),lerpf(spring,peak,sin(t*PI*.5))))
 for i in range(7,-1,-1):
  var t:float=float(i)/8.;q.append(Vector2(-width*pow(1.-t,.8),lerpf(spring,peak,sin(t*PI*.5))))
 return q

static func window(p:Node3D,side:float,z:float)->void:
 # Pointed actual window silhouette and inset glass texture. Existing solid
 # wall collider remains. Original panes were plain emissive rectangles.
 var q:Array[Vector2]=_lancet(.70,-2.4,1.18,2.4)
 var center:=Vector3(side*7.485,3.85,z)
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(1,q.size()-1):
  for idx in [0,i,i+1]:
   var v:Vector2=q[idx];st.set_normal(Vector3(-side,0,0));st.set_uv(Vector2((v.x+.70)/1.40,1.-(v.y+2.4)/4.8))
   st.add_vertex(center+Vector3(0,v.y,v.x))
 st.index();p._append(st.commit(),"hall_glass",Transform3D.IDENTITY)
 var inset:=center-Vector3(side*.10,0,0)
 for i in q.size():
  var a:Vector2=q[i];var b:Vector2=q[(i+1)%q.size()]
  p.beam(inset+Vector3(0,a.y,a.x),inset+Vector3(0,b.y,b.x),.13,.18,"trim")
 # recessed vertical mullion plus branching stone tracery.
 p.beam(inset+Vector3(0,-2.34,0),inset+Vector3(0,1.39,0),.105,.14,"trim")
 for x in [-.68,.68]:
  p.beam(inset+Vector3(0,1.07,x),inset+Vector3(0,1.72,0),.075,.115,"trim")
 p.box(inset+Vector3(0,-2.48,0),Vector3(.31,.20,1.75),"trim")

static func rib(p:Node3D,z:float)->void:
 # Actual pointed ribs below the existing ceiling, joined to the original
 # six column capitals. No new collision in the walking route.
 for side in [-1.,1.]:
  var pts:Array[Vector3]=[]
  for i in range(13):
   var t:float=float(i)/12.
   pts.append(Vector3(side*5.5*(1.-t),6.40+1.73*sin(t*PI*.46),z))
  for i in range(pts.size()-1):
   p.beam(pts[i],pts[i+1],.34,.34,"trim")
   p.beam(pts[i]+Vector3(0,-.15,0),pts[i+1]+Vector3(0,-.15,0),.14,.16,"hall_brass")
 p.cylinder(Vector3(0,7.91,z),.19,.31,.20,"trim",10)

# Closed beveled convex backrest in actual royal chair silhouette.
static func _panel(p:Node3D,q:Array[Vector2],z:float,depth:float,key:String)->void:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var xmin:=INF;var xmax:=-INF;var ymin:=INF;var ymax:=-INF
 for v in q:xmin=minf(xmin,v.x);xmax=maxf(xmax,v.x);ymin=minf(ymin,v.y);ymax=maxf(ymax,v.y)
 for i in range(1,q.size()-1):
  for idx in [0,i+1,i]:
   var v:Vector2=q[idx];st.set_uv(Vector2((v.x-xmin)/(xmax-xmin),1.-(v.y-ymin)/(ymax-ymin)));st.add_vertex(Vector3(v.x,v.y,z+depth*.5))
  for idx in [0,i,i+1]:
   var v:Vector2=q[idx];st.set_uv(Vector2((v.x-xmin)/(xmax-xmin),1.-(v.y-ymin)/(ymax-ymin)));st.add_vertex(Vector3(v.x,v.y,z-depth*.5))
 for i in q.size():
  var a:Vector2=q[i];var b:Vector2=q[(i+1)%q.size()]
  for v in [Vector3(a.x,a.y,z-depth*.5),Vector3(b.x,b.y,z-depth*.5),Vector3(b.x,b.y,z+depth*.5),Vector3(a.x,a.y,z-depth*.5),Vector3(b.x,b.y,z+depth*.5),Vector3(a.x,a.y,z+depth*.5)]:
   st.set_uv(Vector2(v.x,v.y));st.add_vertex(v)
 st.generate_normals();st.index();p._append(st.commit(),key,Transform3D.IDENTITY)

static func throne(p:Node3D)->void:
 # Three original physical collision volumes retained byte-for-byte in
 # shape and local transforms. The occupant still stands at dialogue point.
 p.box(Vector3(0,.21,-15.3),Vector3(4.2,.42,2.3),"trim",true)
 p.collider(Vector3(0,.82,-15.7),Vector3(1.58,.90,1.3))
 p.collider(Vector3(0,2.35,-16.20),Vector3(1.8,2.1,.28))
 p.box(Vector3(0,.47,-15.7),Vector3(1.55,.12,1.25),"hall_chair")
 p.box(Vector3(0,1.18,-15.7),Vector3(1.58,.20,1.3),"hall_chair")
 p.box(Vector3(0,1.35,-15.7),Vector3(1.36,.18,1.11),"hall_velvet")
 p.box(Vector3(0,.58,-15.04),Vector3(1.38,.14,.10),"hall_brass")
 for side in [-1.,1.]:
  for z in [-15.25,-16.13]:
   p.cylinder(Vector3(side*.63,.82,z),.10,.14,.64,"hall_chair",12)
   p.cylinder(Vector3(side*.63,.54,z),.15,.18,.12,"hall_brass",10)
  p.cylinder(Vector3(side*.74,1.58,-15.24),.105,.13,.55,"hall_chair",12)
  p.box(Vector3(side*.74,1.92,-15.69),Vector3(.19,.14,1.14),"hall_chair")
  p.box(Vector3(side*.74,1.99,-15.67),Vector3(.21,.055,1.10),"hall_velvet")
  p.cylinder(Vector3(side*.86,2.48,-16.16),.12,.16,2.02,"hall_chair",12)
  p.cylinder(Vector3(side*.86,3.40,-16.16),.13,.11,.18,"hall_brass",12)
  p.cylinder(Vector3(side*.86,3.57,-16.16),.025,.12,.22,"hall_brass",10)
 var outline:Array[Vector2]=_lancet(.79,1.34,2.74,3.46)
 _panel(p,outline,-16.20,.27,"hall_chair")
 var pad:Array[Vector2]=_lancet(.61,1.51,2.67,3.24)
 _panel(p,pad,-16.035,.105,"hall_velvet")
 for i in outline.size():
  var a:Vector2=outline[i];var b:Vector2=outline[(i+1)%outline.size()]
  p.beam(Vector3(a.x,a.y,-16.04),Vector3(b.x,b.y,-16.04),.055,.065,"hall_brass")
 # Subtle central original eclipse crown medallion, no external symbols.
 p.cylinder(Vector3(0,3.30,-16.06),.095,.13,.19,"hall_brass",12)

static func seal(p:Node3D,z:float,r:float)->void:
 # Preserve the circular crown seal's original position/radius while
 # replacing the old neon glowing rings with engraved antique brass.
 for radius in [r,r-.48]:
  for i in range(48):
   var a:float=TAU*float(i)/48.;var b:float=TAU*float(i+1)/48.
   p.beam(Vector3(radius*cos(a),.093,z+radius*sin(a)),Vector3(radius*cos(b),.093,z+radius*sin(b)),.045 if radius==r else .023,.018,"hall_brass")
 for q in range(4):
  var a:float=TAU*float(q)/4.+PI*.25
  var pt:=Vector3(cos(a)*(r-.24),.097,z+sin(a)*(r-.24))
  var side:=Vector3(-sin(a),0.,cos(a))*.09
  var out:=Vector3(cos(a),0.,sin(a))*.13
  p.beam(pt-side,pt+out,.025,.015,"hall_brass");p.beam(pt+out,pt+side,.025,.015,"hall_brass")
  p.beam(pt+side,pt-out,.025,.015,"hall_brass");p.beam(pt-out,pt-side,.025,.015,"hall_brass")

static func banner(p:Node3D,center:Vector3,width:float,height:float,side_wall:bool)->void:
 # Original banner location, hand-folded silhouette with an antique border.
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var n:int=14;var top:Array[Vector3]=[];var bottom:Array[Vector3]=[]
 for i in range(n+1):
  var u:float=float(i)/n;var x:float=(u-.5)*width
  var fold:float=.045*sin(u*TAU*3.)+.014*cos(u*TAU*5.)
  var cut:float=.20*(1.-absf(u-.5)*2.)
  var hi:=Vector3(x,height*.5,fold);var lo:=Vector3(x,-height*.5-cut,fold*.6)
  if side_wall:
   var sign_value:float=-1. if center.x>0. else 1.
   hi=Vector3(sign_value*hi.z,hi.y,hi.x);lo=Vector3(sign_value*lo.z,lo.y,lo.x)
  top.append(center+hi);bottom.append(center+lo)
 for i in range(n):
  for idx in [0,2,1,0,3,2]:
   var points:Array[Vector3]=[top[i],top[i+1],bottom[i+1],bottom[i]]
   st.set_uv(Vector2(float(i+(1 if idx==1 or idx==2 else 0))/n,0. if idx<2 else 1.));st.add_vertex(points[idx])
 st.generate_normals();st.index()
 p._append(st.commit(),"hall_velvet",Transform3D.IDENTITY)
 for i in range(n):
  p.beam(bottom[i],bottom[i+1],.035,.04,"hall_brass")
 p.beam(top[0],bottom[0],.03,.04,"hall_brass");p.beam(top[-1],bottom[-1],.03,.04,"hall_brass")
