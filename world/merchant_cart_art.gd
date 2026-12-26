extends RefCounted
## Visual-only caravan rig. The existing traffic hulls, routing and gaits remain.
## Reuse existing credited anatomical horse geometry and shared coat materials.
const HorseArt=preload("res://world/royal_cavalry_art.gd")
const COATS=["bay","iron","black"]
static var coat_cache:Dictionary={}
static var driver_materials:Dictionary={}
const LIVERY=[Color(.85,.62,.40),Color(.46,.65,.66),Color(.60,.73,.47),Color(.79,.42,.33),Color(.59,.52,.77)]
static var leather:StandardMaterial3D
static func _coat(mesh:Mesh,style:String,near:bool)->Array:
 var key:String=style+str(near)
 if not coat_cache.has(key):coat_cache[key]=HorseArt._coat_materials(mesh,style)
 return coat_cache[key]
static func _new_materials()->void:
 if leather:return
 leather=StandardMaterial3D.new();leather.albedo_color=Color(.14,.083,.046);leather.roughness=.78;leather.metallic_specular=.23
static func _driver_livery(driver:Node3D,index:int)->void:
 var style:int=index%LIVERY.size()
 for n in driver.find_children("*","MeshInstance3D",true,false):
  var body:=n as MeshInstance3D
  if not body.mesh:continue
  for i in body.mesh.get_surface_count():
   var mat:=body.mesh.surface_get_material(i) as StandardMaterial3D
   if not mat:continue
   var name:String=mat.resource_name.to_lower()
   if not ("lightblue" in name or "red" in name or "beige" in name or "brown2" in name):continue
   var key:String=name+str(style)
   if not driver_materials.has(key):
    var v:=mat.duplicate() as StandardMaterial3D
    v.albedo_color=mat.albedo_color*LIVERY[style] if "lightblue" in name or "red" in name else mat.albedo_color.lerp(LIVERY[style],.23)
    driver_materials[key]=v
   body.set_surface_override_material(i,driver_materials[key])
static func prepare(c:Dictionary,index:int)->void:
 if not HorseArt._get_detail():return
 var horse:Node3D=c.horse
 var body:=horse.find_child("Horse",true,false) as MeshInstance3D
 var saddle:=horse.find_child("RiderSaddle",true,false) as MeshInstance3D
 var fixed:=horse.find_child("RiderReins",true,false) as MeshInstance3D
 var chamfron:=horse.find_child("IronChamfron",true,false) as MeshInstance3D
 var sk:Skeleton3D=c.rig.skeleton
 var head:int=sk.find_bone("Head");var torso:int=sk.find_bone("Torso2")
 if not body or not saddle or not fixed or head<0 or torso<0 or not HorseArt._matches(body.skin,HorseArt.detail_skin):return
 var d:Dictionary={"body":body,"far":body.mesh,"near":HorseArt.detail_mesh,"detail":false,"head":head,"torso":torso}
 var bind:=Transform3D.IDENTITY;var ok:=false
 for i in saddle.skin.get_bind_count():
  if str(saddle.skin.get_bind_name(i))=="Torso2" or saddle.skin.get_bind_bone(i)==torso:
   bind=saddle.skin.get_bind_pose(i);ok=true;break
 if not ok:return
 var bit:Transform3D=sk.get_bone_global_rest(head).affine_inverse()*sk.get_bone_global_rest(torso)*bind
 d.bits=[bit*Vector3(.0034,-.03305,.0379364),bit*Vector3(-.0034,-.03305,.0379364)]
 d.bind=bind;d.bit_bind=bit
 _driver_livery(c.driver,index)
 var coat:String=COATS[index%COATS.size()]
 d.far_materials=_coat(body.mesh,coat,false);d.near_materials=_coat(HorseArt.detail_mesh,coat,true)
 HorseArt._apply(body,d.far,d.far_materials)
 _new_materials()
 # Civilian draft horse: no military chamfron, rider's saddle/loose saddle reins.
 # Actual harness and both real posed driver hand endpoints replace those pieces.
 var harness:=MeshInstance3D.new();harness.name="LivingDraftHarness";harness.mesh=ImmediateMesh.new()
 harness.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 c.root.add_child(harness);harness.top_level=true;harness.global_transform=Transform3D.IDENTITY;harness.hide()
 d.harness=harness;d.saddle=saddle;d.fixed=fixed;d.chamfron=chamfron;d.accum=0.
 c["merchant_art"]=d;c["merchant_coat"]=coat
static func _vertex(mesh:ImmediateMesh,p:Vector3,n:Vector3,uv:Vector2)->void:
 mesh.surface_set_normal(n);mesh.surface_set_uv(uv);mesh.surface_add_vertex(p)
static func _strap(mesh:ImmediateMesh,points:Array[Vector3],width:float,up:Vector3)->void:
 for k in range(points.size()-1):
  var a:Vector3=points[k];var b:Vector3=points[k+1]
  var axis:Vector3=(b-a).normalized()
  if axis.length_squared()<.1:continue
  var w:Vector3=axis.cross(up).normalized()
  if w.length_squared()<.1:w=axis.cross(Vector3.FORWARD).normalized()
  var n:Vector3=w.cross(axis).normalized();w*=width*.5
  var h:Vector3=n*.004
  var offsets:Array[Vector3]=[w+h,-w+h,-w-h,w-h]
  for f in range(4):
   var next:int=(f+1)%4;var norm:Vector3=(offsets[f]+offsets[next]).normalized()
   _vertex(mesh,a+offsets[f],norm,Vector2(0,k));_vertex(mesh,b+offsets[f],norm,Vector2(0,k+1));_vertex(mesh,b+offsets[next],norm,Vector2(1,k+1))
   _vertex(mesh,a+offsets[f],norm,Vector2(0,k));_vertex(mesh,b+offsets[next],norm,Vector2(1,k+1));_vertex(mesh,a+offsets[next],norm,Vector2(1,k))
static func _curve(a:Vector3,b:Vector3,up:Vector3,sag:float,wide:Vector3=Vector3.ZERO)->Array[Vector3]:
 var points:Array[Vector3]=[]
 for i in range(7):
  var f:float=float(i)/6.;points.append(a.lerp(b,f)+(-up*sag+wide)*sin(f*PI))
 return points
static func update(c:Dictionary,viewer:Vector3,quality:String,near:bool,dt:float)->void:
 if not c.has("merchant_art"):return
 var d:Dictionary=c.merchant_art;var body:MeshInstance3D=d.body;var h:MeshInstance3D=d.harness
 if not near:
  h.hide();return
 var horse:Node3D=c.horse;var ds:float=horse.global_position.distance_squared_to(viewer)
 var threshold:float=25. if quality=="high" else 16.
 if d.detail:threshold+=4.
 var want:bool=quality!="low" and ds<threshold*threshold
 if want!=bool(d.detail):
  HorseArt._apply(body,d.near if want else d.far,d.near_materials if want else d.far_materials);d.detail=want
 # Update only visible near rigs. Coarse far harness updates at 12 Hz,
 # but retain the two true rig endpoints and same 1-surface submission.
 d.accum+=dt
 if ds>32.*32. and d.accum<.083 and h.visible:return
 d.accum=0.
 var sk:Skeleton3D=c.rig.skeleton;var rsk:Skeleton3D=c.driver_rig.skeleton
 if not sk or not rsk:return
 sk.force_update_all_bone_transforms();rsk.force_update_all_bone_transforms()
 var pose:Transform3D=sk.global_transform*sk.get_bone_global_pose(d.torso)*d.bind
 var hp:Transform3D=sk.global_transform*sk.get_bone_global_pose(d.head)
 var up:Vector3=horse.global_basis.y.normalized();var rt:Vector3=horse.global_basis.x.normalized()
 var mesh:ImmediateMesh=h.mesh
 var left:int=rsk.find_bone("Middle1.L");var right:int=rsk.find_bone("Middle1.R")
 if left<0 or right<0:return
 var endpoints:Array[Vector3]=[]
 mesh.clear_surfaces();mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,leather)
 # Broad breast collar follows actual live torso rig, well outside the coat.
 var collar:Array[Vector3]=[]
 for v in [Vector3(.0055,-.012,.030),Vector3(.0047,-.017,.027),Vector3(0.,-.0205,.026),Vector3(-.0047,-.017,.027),Vector3(-.0055,-.012,.030)]:
  collar.append(pose*v)
 _strap(mesh,collar,.065,up)
 # Visible bridle remains attached to the same head and bit coordinate frame.
 var head_frame:Transform3D=hp*d.bit_bind
 var nose:Array[Vector3]=[]
 for v in [Vector3(.0034,-.03305,.0379364),Vector3(.0024,-.0339,.0388),Vector3(0.,-.03435,.0390),Vector3(-.0024,-.0339,.0388),Vector3(-.0034,-.03305,.0379364)]:
  nose.append(head_frame*v)
 _strap(mesh,nose,.027,up)
 for side in [-1.,1.]:
  var cheek:Array[Vector3]=[]
  for v in [Vector3(side*.0034,-.03305,.0379364),Vector3(side*.0033,-.0298,.0403),Vector3(side*.0029,-.0268,.0442)]:
   cheek.append(head_frame*v)
  _strap(mesh,cheek,.022,up)
 # Belly girth wraps around torso, a real draft animal harness.
 var girth:Array[Vector3]=[]
 for v in [Vector3(.0057,-.008,.032),Vector3(.0060,-.008,.028),Vector3(.0048,-.008,.023),Vector3(0.,-.008,.020),Vector3(-.0048,-.008,.023),Vector3(-.006,-.008,.028),Vector3(-.0057,-.008,.032),Vector3(0.,-.008,.037),Vector3(.0057,-.008,.032)]:
  girth.append(pose*v)
 _strap(mesh,girth,.055,up)
 for i in range(2):
  var side:float=1. if i==0 else -1.
  var start:Vector3=hp*d.bits[i]
  var hand:Vector3=rsk.global_transform*rsk.get_bone_global_pose(left if i==0 else right).origin
  # Reins start at the existing actual bit ring location and terminate inside posed hands.
  _strap(mesh,_curve(start,hand,up,.15,rt*-side*.08),.017,up)
  var trace_start:Vector3=pose*Vector3(side*.0055,-.012,.030)
  var to:Vector3=c.wagon.to_global(Vector3(-side*.42,.92,-2.24))
  _strap(mesh,_curve(trace_start,to,up,.045),.032,up)
  endpoints.append(hand);endpoints.append(to)
 mesh.surface_end()
 d.endpoints=endpoints
 h.show();d.saddle.hide();d.fixed.hide()
 if is_instance_valid(d.chamfron):d.chamfron.hide()
