extends Node3D
## Small non-combat wildlife population. Never inserted into battle.enemies,
## no loot, aggression or roster count. Near-camera pose/visibility budget.
var realm:Node3D
var wildlife:Array[Dictionary]=[]
var visible_count:=0
var tick:=0.0
var clock:=0.0
var cull_tick:=0.0
var rng:=RandomNumberGenerator.new()
var sphere_mesh:SphereMesh
var mats:Dictionary={}
func build(owner:Node3D)->void:
 realm=owner;name="AmbientForestAndLakeWildlife"
 rng.seed=18308
 sphere_mesh=SphereMesh.new();sphere_mesh.radius=.5;sphere_mesh.height=1.;sphere_mesh.radial_segments=16;sphere_mesh.rings=8
 mats["duck"]=_mat(Color(.33,.23,.13));mats["mallard"]=_mat(Color(.055,.33,.20));mats["white"]=_mat(Color(.81,.79,.68))
 mats["bill"]=_mat(Color(.82,.37,.065));mats["dark"]=_mat(Color(.025,.020,.028));mats["crow"]=_mat(Color(.049,.055,.082))
 mats["sparrow"]=_mat(Color(.41,.28,.19));mats["fish"]=_mat(Color(.12,.45,.39),.36)
 mats["monkey"]=_mat(Color(.31,.23,.14));mats["face"]=_mat(Color(.63,.47,.33));mats["elephant"]=_mat(Color(.36,.39,.37));mats["ivory"]=_mat(Color(.81,.76,.59))
 mats["tiger"]=_tiger_material();mats["tiger_white"]=_mat(Color(.84,.77,.65))
 for i in range(3):_duck(i)
 _fish()
 _forest_birds(Vector2(-126,188),"crow",2)
 _forest_birds(Vector2(82,112),"sparrow",3)
 _forest_birds(Vector2(91,-88),"crow",1)
 _monkey(_land_site(Vector2(-120,193)))
 _elephant(_land_site(Vector2(-136,219)))
 _tiger(_land_site(Vector2(91,-92)))
 set_process(true)

func _mat(c:Color,rough:float=.81)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=c;m.roughness=rough;m.metallic_specular=.23
 return m
func _tiger_material()->ShaderMaterial:
 var s:=Shader.new()
 s.code="""shader_type spatial;
varying vec3 localp;
void vertex(){localp=VERTEX;}
void fragment(){
 float stripes=sin(localp.z*27.+localp.x*7.+sin(localp.y*17.)*2.8+sin(localp.z*41.+localp.x*19.)*.5);
 float pattern=smoothstep(.35,.66,stripes);
 float fur=.83+.17*sin(localp.x*81.+localp.z*96.);
 ALBEDO=mix(vec3(.77,.31,.063)*fur,vec3(.038,.022,.025),pattern*.96);
 ROUGHNESS=.87;SPECULAR=.18;
}
"""
 var m:=ShaderMaterial.new();m.shader=s;return m
func _root(species:String)->Node3D:
 var n:=Node3D.new();n.name="Wildlife_"+species;n.set_meta("species",species);add_child(n);n.visible=false
 return n
func _part(parent:Node3D,p:Vector3,size:Vector3,material:Material)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.mesh=sphere_mesh;n.material_override=material;n.position=p;n.scale=size
 n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(n)
 return n
func _taper(parent:Node3D,a:Vector3,b:Vector3,r0:float,r1:float,m:Material)->MeshInstance3D:
 var geo:=CylinderMesh.new();geo.bottom_radius=r0;geo.top_radius=r1;geo.height=a.distance_to(b);geo.radial_segments=10
 var n:=MeshInstance3D.new();n.mesh=geo;n.material_override=m;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(n);n.position=(a+b)*.5
 var direction:=(b-a).normalized()
 var other:=Vector3.RIGHT if absf(direction.dot(Vector3.UP))>.96 else Vector3.UP
 var x:=other.cross(direction).normalized();var z:=x.cross(direction).normalized()
 n.basis=Basis(x,direction,z)
 return n
func _tube(parent:Node3D,points:Array[Vector3],radii:Array[float],m:Material)->MeshInstance3D:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_smooth_group(0)
 var rings:Array=[]
 for i in range(points.size()):
  var t:Vector3=(points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
  var x:=t.cross(Vector3.UP).normalized()
  if x.length_squared()<.1:x=t.cross(Vector3.RIGHT).normalized()
  var z:=x.cross(t).normalized();var ring:Array[Vector3]=[]
  for j in range(10):
   var a:=TAU*j/10.;ring.append(points[i]+(x*cos(a)+z*sin(a))*radii[i])
  rings.append(ring)
 for i in range(rings.size()-1):
  for j in range(10):
   var k:=(j+1)%10
   for v in [rings[i][j],rings[i+1][j],rings[i+1][k],rings[i][j],rings[i+1][k],rings[i][k]]:
    st.set_uv(Vector2(float(j)/10.,float(i)/rings.size()));st.add_vertex(v)
 st.index();st.generate_normals()
 var n:=MeshInstance3D.new();n.mesh=st.commit();n.material_override=m;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(n);return n
func _pivot(parent:Node3D,p:Vector3)->Node3D:
 var n:=Node3D.new();n.position=p;parent.add_child(n);return n

func _batch_static(parent:Node3D)->void:
 # Merge the immobile body pieces by material into a handful of surfaces.
 # Leg, wings, tails and trunk pivots stay individual for animation.
 var groups:Dictionary={}
 for child in parent.get_children():
  if child is MeshInstance3D and child.mesh and child.material_override:
   var key:int=child.material_override.get_instance_id()
   if not groups.has(key):
    var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(child.material_override)
    groups[key]={"tool":st,"nodes":[]}
   groups[key].tool.append_from(child.mesh,0,child.transform)
   groups[key].nodes.append(child)
 for g in groups.values():
  if g.nodes.size()<2:continue
  var n:=MeshInstance3D.new();n.mesh=g.tool.commit();n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  for child in g.nodes:parent.remove_child(child);child.queue_free()
  parent.add_child(n)
func _record(n:Node3D,kind:String,base:Vector3,range_:float,extra:Dictionary={})->void:
 var r:Dictionary={"node":n,"kind":kind,"base":base,"range":range_,"phase":rng.randf_range(0.,TAU),"active":false}
 r.merge(extra,true);wildlife.append(r)
 n.position=base
func _land_site(q:Vector2)->Vector3:
 for r in [0.,3.,6.,10.,15.,22.]:
  for a in range(1 if r==0. else 10):
   var at:Vector2=q+Vector2.from_angle(TAU*float(a)/10.)*r
   var y:float=realm.height_at(at.x,at.y);var p:=Vector3(at.x,y,at.y)
   if realm.legal_position(p) and not realm.is_hamlet_pad(at.x,at.y) and not realm.terrain_fill._on_trail(at.x,at.y) and not realm.lake_water_contains(at.x,at.y):
    if absf(realm.height_at(at.x+1.,at.y)-y)<.75 and absf(realm.height_at(at.x,at.y+1.)-y)<.75:return p
 return Vector3(q.x,realm.height_at(q.x,q.y),q.y)

func _duck(i:int)->void:
 var n:=_root("Duck_%d"%i)
 var brown:Material=mats.duck;var teal:Material=mats.mallard if i%2==0 else mats.duck
 _part(n,Vector3(0,.09,.04),Vector3(.37,.23,.65),brown)
 _part(n,Vector3(0,.19,-.18),Vector3(.20,.27,.23),teal)
 _part(n,Vector3(0,.31,-.25),Vector3(.22,.21,.24),teal)
 _part(n,Vector3(0,.28,-.41),Vector3(.17,.058,.21),mats.bill)
 _part(n,Vector3(0,.18,.09),Vector3(.32,.07,.43),mats.white if i==0 else brown)
 for side in [-1.,1.]:_part(n,Vector3(side*.102,.333,-.288),Vector3(.027,.027,.027),mats.dark)
 _batch_static(n)
 # Two slim transparent ripple wakes move with the actual swimmer.
 var wake:=_pivot(n,Vector3(0,.008,.35))
 var geo:=TorusMesh.new();geo.inner_radius=.30;geo.outer_radius=.32;geo.rings=24;geo.ring_segments=4
 var wake_mat:=StandardMaterial3D.new();wake_mat.albedo_color=Color(.27,.61,.46,.28);wake_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;wake_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 var ring:=MeshInstance3D.new();ring.mesh=geo;ring.material_override=wake_mat;ring.scale=Vector3(1.0,.18,1.7);ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;wake.add_child(ring)
 _record(n,"duck",Vector3(-66+i*2.3,realm.MOON_LAKE_LEVEL,132+i*1.5),75,{"wake":wake,"index":i})
func _fish()->void:
 var n:=_root("LakeFish")
 _part(n,Vector3.ZERO,Vector3(.25,.19,.62),mats.fish)
 var tail:=_pivot(n,Vector3(0,0,.28))
 var geo:=PrismMesh.new();geo.size=Vector3(.33,.045,.28)
 var fin:=MeshInstance3D.new();fin.mesh=geo;fin.material_override=mats.fish;fin.rotation.x=PI*.5;tail.add_child(fin);fin.position.z=.10
 _part(n,Vector3(0,.12,0),Vector3(.06,.14,.23),mats.fish)
 for side in [-1.,1.]:_part(n,Vector3(side*.10,.015,-.23),Vector3(.025,.025,.025),mats.dark)
 _batch_static(n);_record(n,"fish",Vector3(-62,realm.MOON_LAKE_LEVEL,121),58,{"tail":tail})
func _wing(parent:Node3D,side:float,color:Material)->Node3D:
 var piv:=_pivot(parent,Vector3(side*.07,0,0))
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_smooth_group(0)
 # Curved feather contour, not a rigid triangular silhouette.
 var base:=Vector3.ZERO
 var edge:Array[Vector3]=[Vector3(side*.08,.03,-.10),Vector3(side*.22,.055,-.16),Vector3(side*.35,.045,-.10),Vector3(side*.42,.015,.055),Vector3(side*.31,-.016,.13),Vector3(side*.20,-.025,.17),Vector3(side*.10,-.012,.12)]
 for i in range(edge.size()-1):
  for v in [base,edge[i],edge[i+1],base,edge[i+1],edge[i]]:st.add_vertex(v)
 st.generate_normals()
 var mesh:=MeshInstance3D.new();mesh.mesh=st.commit();mesh.material_override=color;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;piv.add_child(mesh);return piv
func _forest_birds(q:Vector2,kind:String,count:int)->void:
 var site:=_land_site(q)
 # Real low fallen perch: birds return to visible timber, never floating.
 var perch_root:=Node3D.new();perch_root.name="WoodlandPerch";add_child(perch_root);perch_root.position=site
 _taper(perch_root,Vector3(-.85,.45,0),Vector3(.85,.64,0),.13,.10,realm.terrain_fill.bark_material)
 for side in [-1.,1.]:_taper(perch_root,Vector3(side*.7,0,0),Vector3(side*.7,.5,0),.09,.07,realm.terrain_fill.bark_material)
 for i in range(count):
  var n:=_root(kind.capitalize()+"_"+str(i)+"_"+str(int(q.x)))
  var material:Material=mats[kind]
  _part(n,Vector3(0,0,0),Vector3(.18,.19,.35),material)
  _part(n,Vector3(0,.07,-.15),Vector3(.14,.14,.14),material)
  _taper(n,Vector3(0,.055,-.20),Vector3(0,.025,-.30),.045,.013,mats.dark if kind=="crow" else mats.bill)
  _part(n,Vector3(0,-.015,.18),Vector3(.11,.045,.20),material)
  for side in [-1.,1.]:_part(n,Vector3(side*.060,.085,-.20),Vector3(.023,.023,.023),mats.dark)
  var wings:Array=[_wing(n,-1.,material),_wing(n,1.,material)]
  for side in [-1.,1.]:_taper(n,Vector3(side*.04,-.07,0),Vector3(side*.04,-.13,.01),.012,.008,mats.dark)
  _batch_static(n)
  if kind=="sparrow":n.scale=Vector3.ONE*.62
  _record(n,"bird",site+Vector3((float(i)-.5)*.38,.75,0),68,{"wings":wings,"index":i,"site":site})

func _leg(parent:Node3D,hip:Vector3,height:float,radius:float,m:Material,footmat:Material)->Node3D:
 var p:=_pivot(parent,hip)
 _taper(p,Vector3.ZERO,Vector3(0,-height*.55,.025),radius,radius*.84,m)
 _taper(p,Vector3(0,-height*.55,.025),Vector3(0,-height+.10,-.04),radius*.84,radius*.72,m)
 _part(p,Vector3(0,-height+.055,-.035),Vector3(radius*2.15,.16,radius*2.5),footmat)
 _batch_static(p)
 return p

func _monkey(site:Vector3)->void:
 var n:=_root("Monkey")
 var brown:Material=mats.monkey;var face:Material=mats.face
 _part(n,Vector3(0,.51,0),Vector3(.32,.52,.25),brown)
 _part(n,Vector3(0,.79,-.05),Vector3(.29,.27,.27),brown)
 _part(n,Vector3(0,.765,-.16),Vector3(.22,.18,.13),face)
 for side in [-1.,1.]:
  _part(n,Vector3(side*.15,.79,-.03),Vector3(.11,.14,.075),brown)
  _part(n,Vector3(side*.098,.80,-.206),Vector3(.035,.033,.03),mats.dark)
  var arm:=_pivot(n,Vector3(side*.16,.65,0))
  _tube(arm,[Vector3.ZERO,Vector3(side*.1,-.20,.025),Vector3(side*.075,-.36,-.045)],[.066,.045,.034],brown)
  _part(arm,Vector3(side*.075,-.36,-.045),Vector3(.085,.095,.09),face)
 var legs:Array=[]
 for side in [-1.,1.]:legs.append(_leg(n,Vector3(side*.09,.32,0),.30,.065,brown,face))
 var tail:=_pivot(n,Vector3(0,.27,.1));_tube(tail,[Vector3.ZERO,Vector3(.09,-.03,.15),Vector3(.13,.08,.34),Vector3(.04,.27,.50),Vector3(-.12,.34,.56)],[.043,.04,.031,.022,.006],brown)
 _batch_static(n)
 _record(n,"monkey",site,62,{"legs":legs,"tail":tail})

func _elephant(site:Vector3)->void:
 var n:=_root("Elephant")
 var gray:Material=mats.elephant
 _part(n,Vector3(0,1.55,.20),Vector3(1.42,1.62,2.72),gray)
 _part(n,Vector3(0,1.66,-.69),Vector3(1.09,1.35,.98),gray)
 _part(n,Vector3(0,1.77,-1.20),Vector3(.88,.94,.90),gray)
 var ears:Array=[]
 for side in [-1.,1.]:
  var ear:=_pivot(n,Vector3(side*.39,1.77,-1.02))
  var e:=_part(ear,Vector3(side*.27,-.06,.03),Vector3(.62,1.02,.20),gray);e.rotation.z=-side*.20;ears.append(ear)
  _part(n,Vector3(side*.38,1.91,-1.48),Vector3(.07,.07,.065),mats.dark)
  _tube(n,[Vector3(side*.24,1.46,-1.49),Vector3(side*.29,1.27,-1.80),Vector3(side*.33,1.30,-2.08),Vector3(side*.35,1.43,-2.29)],[.085,.071,.045,.008],mats.ivory)
 var trunk:=_pivot(n,Vector3(0,1.45,-1.52))
 _tube(trunk,[Vector3.ZERO,Vector3(0,-.21,-.12),Vector3(.035,-.55,-.22),Vector3(.09,-.84,-.34),Vector3(.14,-.97,-.55)],[.22,.19,.13,.093,.067],gray)
 var legs:Array=[]
 for x in [-.46,.46]:
  for z in [-.70,.96]:legs.append(_leg(n,Vector3(x,1.37,z),1.35,.185,gray,gray))
 var tail:=_pivot(n,Vector3(0,1.46,1.56))
 _tube(tail,[Vector3.ZERO,Vector3(0,-.24,.16),Vector3(.075,-.48,.28),Vector3(.11,-.65,.36)],[.075,.06,.042,.025],gray)
 _part(tail,Vector3(.11,-.66,.36),Vector3(.09,.21,.08),mats.dark)
 _batch_static(n)
 _record(n,"elephant",site,103,{"legs":legs,"trunk":trunk,"ears":ears,"tail":tail})

func _tiger(site:Vector3)->void:
 var n:=_root("Tiger")
 var stripe:Material=mats.tiger;var white:Material=mats.tiger_white
 _part(n,Vector3(0,.78,0),Vector3(.58,.67,1.78),stripe)
 _part(n,Vector3(0,.84,-.65),Vector3(.62,.75,.89),stripe)
 _part(n,Vector3(0,.76,.68),Vector3(.56,.64,.70),stripe)
 _part(n,Vector3(0,.98,-1.04),Vector3(.49,.47,.64),stripe)
 _part(n,Vector3(0,.87,-1.36),Vector3(.42,.29,.34),white)
 _part(n,Vector3(0,.91,-1.53),Vector3(.17,.09,.085),mats.dark)
 for side in [-1.,1.]:
  _part(n,Vector3(side*.19,1.15,-.92),Vector3(.15,.17,.12),stripe)
  _part(n,Vector3(side*.19,1.16,-.984),Vector3(.095,.10,.045),mats.dark)
  _part(n,Vector3(side*.164,1.015,-1.31),Vector3(.07,.052,.045),mats.bill)
  _part(n,Vector3(side*.165,.87,-1.34),Vector3(.22,.18,.17),white)
 var legs:Array=[]
 for x in [-.20,.20]:
  for z in [-.58,.64]:legs.append(_leg(n,Vector3(x,.66,z),.64,.10,stripe,stripe))
 var tail:=_pivot(n,Vector3(0,.84,.96))
 _tube(tail,[Vector3.ZERO,Vector3(.06,.02,.25),Vector3(.20,.11,.55),Vector3(.35,.25,.79),Vector3(.39,.38,1.0),Vector3(.31,.45,1.16)],[.095,.083,.070,.048,.037,.024],stripe)
 _batch_static(n);_record(n,"tiger",site,93,{"legs":legs,"tail":tail})

func _process(dt:float)->void:
 clock+=dt;tick+=dt;cull_tick+=dt
 var cam:=get_viewport().get_camera_3d()
 if not cam:return
 if cull_tick>.24:
  cull_tick=0.
  var candidates:Array=[]
  var cap:int=6 if realm.quality=="low" else (10 if realm.quality=="medium" else 13)
  for r in wildlife:
   var d:float=cam.global_position.distance_squared_to(r.base)
   r.active=false;r.node.visible=false
   if d<float(r.range)*float(r.range):candidates.append({"item":r,"d":d})
  candidates.sort_custom(func(a,b):return a.d<b.d)
  visible_count=mini(cap,candidates.size())
  for j in range(visible_count):
   var r:Dictionary=candidates[j].item;r.active=true;r.node.visible=true
 var threshold:float=.090 if realm.quality=="low" else .045
 if tick<threshold:return
 tick=0.0
 for r in wildlife:
  if not r.active:continue
  var n:Node3D=r.node
  var t:float=clock+float(r.phase)
  var base:Vector3=r.base
  match str(r.kind):
   "duck":
    var angle:float=t*.22
    var center:=Vector2(-68+float(r.index)*2.2,132+float(r.index)*1.5)
    n.position=Vector3(center.x+cos(angle)*9.,realm.MOON_LAKE_LEVEL+.035+.015*sin(t*2.8),center.y+sin(angle)*7.5)
    n.rotation.y=atan2(sin(angle),-cos(angle));r.wake.scale=Vector3.ONE*(.86+.20*sin(t*3.2))
   "fish":
    var phase:=fposmod(t,9.5)
    n.visible=phase<1.05
    if n.visible:
     var a:float=phase/1.05
     n.position=base+Vector3(sin(t*.21)*2.0+a*1.25,sin(a*PI)*.83-.09,cos(t*.21)*2.0)
     n.rotation=Vector3(-.75*cos(a*PI),PI*.5,0);r.tail.rotation.y=sin(t*16.)*.46
   "bird":
    var phase:=fposmod(t+float(r.index)*2.1,19.0)
    var flying:=phase>4.0 and phase<17.0
    if flying:
     var u:float=(phase-4.)/13.;var a:float=u*TAU
     var p:Vector3=base+Vector3(sin(a)*8.,0,(1.-cos(a))*5.0)
     p.y=maxf(base.y,realm.height_at(p.x,p.z)+1.1)+sin(u*PI)*4.1
     n.position=p;n.rotation.y=atan2(-cos(a)*8.,-sin(a)*5.)
    else:n.position=base;n.rotation.y=sin(t*.4)*.25
    for j in range(r.wings.size()):r.wings[j].rotation.z=(-1. if j==0 else 1.)*(sin(t*17.)*.78 if flying else -1.12)
   "monkey","elephant","tiger":
    var speed:float=.27 if r.kind=="elephant" else (.54 if r.kind=="tiger" else .72)
    var radius:float=5.0 if r.kind=="elephant" else (6.0 if r.kind=="tiger" else 2.0)
    var a:float=t*speed*.22
    var current:=base+Vector3(cos(a)*radius,0,sin(a)*radius)
    current.y=realm.height_at(current.x,current.z)
    if realm.legal_position(current) and not realm.is_hamlet_pad(current.x,current.z) and not realm.terrain_fill._on_trail(current.x,current.z):n.position=current
    n.rotation.y=atan2(sin(a),-cos(a))
    var stride:float=t*(2.5 if r.kind=="elephant" else (5.3 if r.kind=="tiger" else 6.1))
    for j in range(r.legs.size()):r.legs[j].rotation.x=sin(stride+(0.0 if j%2==0 else PI))*(.25 if r.kind=="elephant" else .43)
    r.tail.rotation.y=sin(t*2.2)*.32
    if r.kind=="elephant":
     r.trunk.rotation.x=sin(t*.9)*.13;r.trunk.rotation.z=sin(t*1.3)*.12
     for j in range(2):r.ears[j].rotation.y=sin(t*1.7)*.13*(1. if j==0 else -1.)
