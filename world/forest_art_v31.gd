extends RefCounted
## Shared actual tree geometry, seeded independently of world placement.
## The broadleaf and needle cards use cropped CC0 Poly Haven atlas islands,
## not opaque polygon blobs, billboards, or a full high-poly imported tree.
const BARK = preload("res://assets/world/forest_bark_v31.jpg")
const BARK_NORMAL = preload("res://assets/world/forest_bark_normal_v31.jpg")
const TWIGS = preload("res://assets/world/forest_twigs_v31.png")

static func bark_material(high:bool=false)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_texture=BARK;m.albedo_color=Color(.90,.88,.82)
 m.vertex_color_use_as_albedo=true
 m.normal_texture=BARK_NORMAL;m.normal_scale=.62;m.normal_enabled=high
 m.roughness=.91;m.metallic_specular=.17
 m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 m.cull_mode=BaseMaterial3D.CULL_DISABLED
 return m

static func foliage_material()->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.albedo_texture=TWIGS;m.albedo_color=Color(.73,.85,.68)
 m.vertex_color_use_as_albedo=true
 m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
 m.alpha_scissor_threshold=.37
 # Pixel distance, not object origin: forests are instanced by tile.
 # Fade only soft foliage intersecting the lens, never physical trunks.
 camera_clearance(m,1.20,3.0)
 m.cull_mode=BaseMaterial3D.CULL_DISABLED
 m.roughness=.96;m.metallic_specular=.10
 m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
 return m

static func camera_clearance(m:StandardMaterial3D,near:float,far:float)->void:
 m.distance_fade_mode=BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
 m.distance_fade_min_distance=near
 m.distance_fade_max_distance=far

# Continuous tapered bark rings with irregular ridges and length-based UVs.
# Roots start slightly below the existing ground and use original trunk radius.
static func _tube(st:SurfaceTool,points:Array[Vector3],radii:Array[float],sides:int,phase:float,scale_uv:float)->void:
 var rings:Array[PackedVector3Array]=[]
 var normals:Array[PackedVector3Array]=[]
 var along:Array[float]=[]
 var length:float=0.
 for i in range(points.size()):
  if i>0:length+=points[i].distance_to(points[i-1])
  along.append(length*scale_uv)
  var axis:Vector3=(points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
  var right:=Vector3.RIGHT.cross(axis).normalized()
  if right.length_squared()<.1:right=Vector3.FORWARD.cross(axis).normalized()
  var forward:=axis.cross(right).normalized()
  var ring:=PackedVector3Array();var ns:=PackedVector3Array()
  for j in range(sides):
   var ang:float=float(j)*TAU/float(sides)
   var radial:Vector3=right*cos(ang)+forward*sin(ang)
   var uneven:float=1.+.11*sin(ang*3.+phase+float(i)*.43)+.065*cos(ang*5.-phase)
   ring.append(points[i]+radial*radii[i]*uneven);ns.append(radial)
  rings.append(ring);normals.append(ns)
 for i in range(points.size()-1):
  for j in range(sides):
   var k:int=(j+1)%sides
   var vs:Array[Vector3]=[rings[i][j],rings[i+1][j],rings[i+1][k],rings[i][k]]
   var nn:Array[Vector3]=[normals[i][j],normals[i+1][j],normals[i+1][k],normals[i][k]]
   var uv:Array[Vector2]=[Vector2(float(j)/sides,along[i]),Vector2(float(j)/sides,along[i+1]),Vector2(float(j+1)/sides,along[i+1]),Vector2(float(j+1)/sides,along[i])]
   for k2 in [0,2,1,0,3,2]:
    var tint:float=.81+.18*sin(phase+float(j)*.9+float(i)*.24)
    st.set_color(Color(tint,tint*.98,tint*.90))
    st.set_normal(nn[k2]);st.set_uv(uv[k2]);st.add_vertex(vs[k2])
 # Close the upper cut end; thin fork tips remain capped in every quality.
 var end:int=points.size()-1
 for j in range(sides):
  for v in [points[end],rings[end][j],rings[end][(j+1)%sides]]:
   st.set_color(Color(.78,.73,.64));st.set_normal((points[end]-points[end-1]).normalized());st.set_uv(Vector2(.5,along[end]));st.add_vertex(v)

# High-detail rings sample a smooth Catmull spline through exact authored
# trunk attachment points. The far trunk has the original six segments.
static func _main_trunk(st:SurfaceTool,pts:Array[Vector3],rr:Array[float],phase:float,far:bool)->void:
 if far:
  _tube(st,pts,rr,6,phase,.61)
  return
 var path:Array[Vector3]=[];var radius:Array[float]=[]
 for i in range(pts.size()-1):
  var p0:Vector3=pts[maxi(0,i-1)];var p1:Vector3=pts[i]
  var p2:Vector3=pts[i+1];var p3:Vector3=pts[mini(pts.size()-1,i+2)]
  for q in range(2):
   var t:float=float(q)/2.0
   var mid:Vector3=.5*((2.*p1)+(-p0+p2)*t+(2.*p0-5.*p1+4.*p2-p3)*t*t+(-p0+3.*p1-3.*p2+p3)*t*t*t)
   path.append(mid);radius.append(lerpf(rr[i],rr[i+1],t))
 path.append(pts[-1]);radius.append(rr[-1])
 _tube(st,path,radius,9,phase,.61)

static func _trunk_at(pts:Array[Vector3],height:float)->Vector3:
 for i in range(1,pts.size()):
  if height<=pts[i].y:return pts[i-1].lerp(pts[i],clampf((height-pts[i-1].y)/(pts[i].y-pts[i-1].y),0.,1.))
 return pts[-1]

# Real oriented scene planes, rooted at a branch tip; never face the camera.
# Each card is a cropped intact twig with individual leaves/needles.
static func _card(st:SurfaceTool,base:Vector3,axis:Vector3,roll:float,length:float,shade:float,pine:bool,flip:bool)->void:
 var direction:=axis.normalized()
 var across:=direction.cross(Vector3.UP).normalized()
 if across.length_squared()<.1:across=direction.cross(Vector3.RIGHT).normalized()
 across=across.rotated(direction,roll)*length*.245
 var end:Vector3=base+direction*length
 var vs:Array[Vector3]=[base-across,base+across,end+across,end-across]
 var lo:float=.502 if pine else .002;var hi:float=.998 if pine else .498
 if flip:
  var q:=lo;lo=hi;hi=q
 var uv:Array[Vector2]=[Vector2(lo,.998),Vector2(hi,.998),Vector2(hi,.002),Vector2(lo,.002)]
 # A mild upward bias keeps the foliage readable at blue-hour while the
 # original day/night renderer supplies real lighting.
 var normal:Vector3=across.cross(direction).normalized()
 if normal.y<0.:normal=-normal
 normal=(normal+Vector3.UP*.32).normalized()
 for k in [0,2,1,0,3,2]:
  st.set_color(Color(shade*.96,shade,shade*.91))
  st.set_normal(normal);st.set_uv(uv[k]);st.add_vertex(vs[k])

static func _sprays(st:SurfaceTool,r:RandomNumberGenerator,base:Vector3,outward:Vector3,count:int,pine:bool,far:bool,scale:float)->void:
 for j in range(count):
  var dir:=outward.rotated(Vector3.UP,r.randf_range(-1.3,1.3))+Vector3.UP*r.randf_range(.12,.96)
  if pine:dir.y=r.randf_range(-.28,.58)
  var loc:Vector3=base+Vector3(r.randf_range(-.25,.25),r.randf_range(-.09,.22),r.randf_range(-.25,.25))*scale
  var roll:float=r.randf_range(-PI,PI)
  var length:float=r.randf_range(1.18,1.91)*scale
  var shade:float=r.randf_range(.73,1.10)
  if not far or j%2==0:_card(st,loc,dir,roll,length*(1.12 if far else 1.),shade,pine,j%2==0)

static func build(seed:int,pine:bool,far:bool=false)->Array:
 var r:=RandomNumberGenerator.new();r.seed=seed
 var wood:=SurfaceTool.new();wood.begin(Mesh.PRIMITIVE_TRIANGLES)
 var leaf:=SurfaceTool.new();leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
 var h:float=r.randf_range(5.5,7.9)
 var phase:float=r.randf_range(0.,TAU)
 var turn:float=r.randf_range(-.18,.18)
 var pts:Array[Vector3]=[Vector3(0,-.07,0),Vector3(.08,.62,.09),Vector3(-.13,h*.25,.18),Vector3(.12,h*.43,-.06),Vector3(.29,h*.62,.09),Vector3(.11,h*.81,.19),Vector3(.29,h,.22)]
 if pine:
  pts=[Vector3(0,-.07,0),Vector3(.04,.65,.01),Vector3(-.06,h*.31,.08),Vector3(.07,h*.52,-.05),Vector3(.09,h*.73,.03),Vector3(.07,h*.88,.06),Vector3(.13,h,.10)]
 _main_trunk(wood,pts,[.57,.40,.32,.25,.18,.105,.022],phase,far)
 for i in range(5):
  var a:float=phase+float(i)*TAU/5.+r.randf_range(-.21,.21)
  var d:=Vector3(cos(a),0,sin(a));var extension:float=r.randf_range(.96,1.35)
  _tube(wood,[Vector3(0,.52,0),d*.46+Vector3.UP*.21,d*.80+Vector3.UP*.045,d*extension-Vector3.UP*.07],[.20,.15,.082,.025],4 if far else 6,a,.80)
 var branches:int=12 if pine else 9
 for i in range(branches):
  var fraction:float=lerpf(.35,.91,float(i)/float(branches-1))
  var y:float=h*fraction
  var a:float=phase+float(i)*2.399963+r.randf_range(-.22,.22)
  var d:=Vector3(cos(a),0,sin(a))
  var l:float=r.randf_range(1.78,2.75)
  if pine:l*=lerpf(1.13,.28,float(i)/float(branches-1))
  else:l*=lerpf(1.0,.55,smoothstep(.65,1.,fraction))
  var start:=_trunk_at(pts,y)
  var mid:Vector3=start+d*l*.46+Vector3.UP*(.46 if not pine else .12)
  var tip:Vector3=start+d*l+Vector3.UP*(r.randf_range(.74,1.27) if not pine else r.randf_range(-.08,.35))
  _tube(wood,[start,mid,tip],[.17 if not pine else .115,.085,.014],4 if far else 6,a,1.10)
  # Two real secondary forks growing from each main limb.
  for j in range(2):
   var fork_dir:=d.rotated(Vector3.UP,(-1. if j==0 else 1.)*r.randf_range(.52,1.08))
   var fork_base:=mid.lerp(tip,.26+.30*float(j))
   var fork_end:=fork_base+fork_dir*r.randf_range(.65,1.13)+Vector3.UP*r.randf_range(.35,.72)
   if not far:_tube(wood,[fork_base,fork_end],[.052,.012],4,a+float(j),1.5)
   _sprays(leaf,r,fork_end,fork_dir,5 if not pine else 4,pine,far,.92 if not pine else .91)
  _sprays(leaf,r,tip,d,5 if not pine else 4,pine,far,1.)
  _sprays(leaf,r,mid,d,3,pine,far,.78)
 # A small irregular crown at the top that remains filled in from above.
 for j in range(11):
  var a:float=phase+float(j)*2.4
  var d:=Vector3(cos(a),0,sin(a))
  _sprays(leaf,r,pts[-1]-Vector3.UP*.50+d*.37,d,2,pine,far,.75 if not pine else .57)
 wood.index();wood.generate_tangents()
 leaf.index()
 return [wood.commit(),leaf.commit()]
