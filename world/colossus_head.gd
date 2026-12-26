extends Node3D
## Two distinct silhouettes for the cursed giants: a pointed plate-visored
## knight and a hooded, long-bearded star demon. They follow the actual Head
## joint throughout skeletal animations and turn to stone with the body.
var face_parts:Array[Dictionary]=[]
var actor:Node3D
var skeleton:Skeleton3D
var head_index:=-1
var initial_basis:=Basis.IDENTITY
var astral:Material
var trim:Material
var shade:StandardMaterial3D
var red:StandardMaterial3D
var cold:StandardMaterial3D

func build(owner:Node3D,material:Material,monster:bool)->void:
 actor=owner;astral=material
 skeleton=actor.rig.skeleton
 head_index=skeleton.find_bone("Head")
 if head_index<0:return
 for child in actor.visual.find_children("*","MeshInstance3D",true,false):
  var label:=str(child.name).to_lower()
  if label.contains("king_head") or label.contains("wolfbeasthelmet") or label.contains("demonhorncrown"):child.visible=false
 var rel:=actor.global_transform.affine_inverse()*skeleton.global_transform*skeleton.get_bone_global_pose(head_index)
 initial_basis=rel.basis.orthonormalized()
 shade=_mat(Color(.018,.011,.037),.12,false)
 trim=_mat(Color(.13,.11,.29) if not monster else Color(.19,.044,.07),.52,false)
 red=_mat(Color(1.0,.045,.07),.4,true)
 cold=_mat(Color(.27,.51,1.0),.5,true)
 if monster:_hood()
 else:_helmet()
 sync_pose()

func _mat(color:Color,metal:float,glow:bool)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=color;m.metallic=metal;m.roughness=.52;m.cull_mode=BaseMaterial3D.CULL_DISABLED
 if glow:m.emission_enabled=true;m.emission=color;m.emission_energy_multiplier=2.9
 return m

func _hood()->void:
 # Angular, curved cowl opening follows the brow and lets the red eyes glow
 # in a deep recess. Successive rings create cloth folds and pointed crest.
 var prof:Array[Vector3]=[Vector3(-6.0,7.5,5.5),Vector3(-3.0,6.8,5.1),Vector3(1.0,5.9,4.8),Vector3(5.0,6.0,4.8),Vector3(10.0,5.2,4.55),Vector3(15.0,3.8,3.1),Vector3(21.0,.28,.28)]
 _loft(prof,.79,astral,"AstralCowl")
 _oval(Vector3(0,3.2,-2.2),Vector3(4.8,6.1,2.9),shade)
 # Rigid ridges define unnaturally stern brow, cheekbones and tapered beard.
 for sign in [-1.0,1.0]:
  var brow:=_oval(Vector3(sign*2.15,5.2,-4.63),Vector3(2.7,.74,.68),trim);brow.rotation.z=sign*.26
  var eye:=_oval(Vector3(sign*2.02,4.62,-5.05),Vector3(2.02,.49,.43),red);eye.rotation.z=sign*.22
  _oval(Vector3(sign*2.95,2.55,-4.53),Vector3(1.42,1.2,.65),trim)
  _ribbon(Vector3(sign*4.0,.4,-4.13),Vector3(sign*2.75,-8.1,-4.05),Vector3(sign*4.1,-2.5,-4.8),1.9,astral)
 _oval(Vector3(0,3.0,-5.1),Vector3(.92,2.0,1.15),trim)
 _oval(Vector3(0,-.2,-4.65),Vector3(2.15,.62,.38),shade)
 for i in range(7):
  var x:float=(float(i)-3.0)*.73
  _ribbon(Vector3(x,-.45,-4.5),Vector3(x*.52,-14.0+absf(x)*.75,-2.8),Vector3(x*.92,-6.8,-5.1),.82,astral)

func _helmet()->void:
 _loft([Vector3(-3.7,5.1,4.15),Vector3(.6,5.45,4.6),Vector3(4.2,5.65,4.65),Vector3(8.2,4.8,4.0),Vector3(13.7,3.1,2.9),Vector3(18.8,.18,.18)],.52,astral,"NeedleCrestHelmet")
 _oval(Vector3(0,3.0,-1.3),Vector3(4.6,5.2,2.75),shade)
 _oval(Vector3(0,2.2,-4.1),Vector3(3.6,4.3,.65),astral)
 for i in range(5):
  var v:=_oval(Vector3((i-2)*1.36,6.35,-4.27),Vector3(.33,2.7,.68),trim)
  v.rotation.z=(i-2)*.12
 # An opaque faceplate with real luminous concentric star geometry at its center.
 for n in range(3):
  _arc(Vector3(0,1.8,-4.9-n*.05),.78+n*.63,n*.62,cold if n==0 else trim)
 for sign in [-1.0,1.0]:
  _ribbon(Vector3(sign*4.45,2.8,-3.55),Vector3(sign*3.45,-5.5,-2.8),Vector3(sign*4.4,-2.8,-3.8),1.45,astral)
  _ribbon(Vector3(sign*4.2,7.5,-1.0),Vector3(sign*5.4,12.5,1.2),Vector3(sign*4.75,10.3,.0),1.2,trim)

func _loft(profile:Array,front_gap:float,mat:Material,label:String)->void:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var count:=20
 for i in range(profile.size()-1):
  var lo:Vector3=profile[i];var hi:Vector3=profile[i+1]
  var gap:float=front_gap if i<4 else lerpf(front_gap,.035,float(i-3)/float(profile.size()-4))
  var hi_gap:float=front_gap if i+1<4 else lerpf(front_gap,.035,float(i-2)/float(profile.size()-4))
  for j in range(count):
   var a:float=gap+(TAU-gap*2)*float(j)/count
   var b:float=gap+(TAU-gap*2)*float(j+1)/count
   var c:float=hi_gap+(TAU-hi_gap*2)*float(j)/count
   var d:float=hi_gap+(TAU-hi_gap*2)*float(j+1)/count
   var p0:=_ring_point(lo,a);var p1:=_ring_point(lo,b);var p2:=_ring_point(hi,c);var p3:=_ring_point(hi,d)
   for tri in [p0,p2,p1,p1,p2,p3]:
    st.set_uv(Vector2(tri.x*.093+.5,tri.y*.065+.3));st.add_vertex(tri)
 st.generate_normals();_mesh(st.commit(),Vector3.ZERO,mat,label)
func _ring_point(r:Vector3,a:float)->Vector3:
 var ripple:=1.0+.07*sin(a*7.0+r.x*.22)+.035*cos(a*13.0)
 return Vector3(sin(a)*r.y*ripple,r.x,-cos(a)*r.z*ripple)
func _oval(p:Vector3,r:Vector3,mat:Material)->MeshInstance3D:
 var s:=SphereMesh.new();s.radial_segments=14;s.rings=8
 var m:=_mesh(s,p,mat,"SculptedRidge");m.scale=r*2.0;return m
func _ribbon(a:Vector3,b:Vector3,c:Vector3,width:float,mat:Material)->void:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for v in [a+Vector3.LEFT*width*.5,c+Vector3.LEFT*width*.43,c+Vector3.RIGHT*width*.43,a+Vector3.LEFT*width*.5,c+Vector3.RIGHT*width*.43,a+Vector3.RIGHT*width*.5,c+Vector3.LEFT*width*.43,b,c+Vector3.RIGHT*width*.43]:
  st.set_uv(Vector2(v.x*.18+.5,v.y*.07+.6));st.add_vertex(v)
 st.generate_normals();_mesh(st.commit(),Vector3.ZERO,mat,"CowlPlate")
func _arc(p:Vector3,r:float,offset:float,mat:Material)->void:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(31):
  var a:float=offset+float(i)*TAU/35.0
  var b:float=offset+float(i+1)*TAU/35.0
  var aa:=Vector3(cos(a)*(r-.09),sin(a)*(r-.09),0);var ab:=Vector3(cos(a)*(r+.09),sin(a)*(r+.09),0)
  var ba:=Vector3(cos(b)*(r-.09),sin(b)*(r-.09),0);var bb:=Vector3(cos(b)*(r+.09),sin(b)*(r+.09),0)
  for v in [aa,ab,bb,aa,bb,ba]:
   st.set_uv(Vector2(v.x*.2+.5,v.y*.2+.5));st.add_vertex(v)
 st.generate_normals();_mesh(st.commit(),p,mat,"GalaxyVisorRing")
func _mesh(mesh:Mesh,p:Vector3,mat:Material,label:String)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.name=label;n.mesh=mesh;n.material_override=mat;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(n);n.position=p
 face_parts.append({"node":n,"mat":mat});return n
func sync_pose()->void:
 if head_index<0:return
 var rel:=actor.global_transform.affine_inverse()*skeleton.global_transform*skeleton.get_bone_global_pose(head_index)
 position=rel.origin
 basis=rel.basis.orthonormalized()*initial_basis.inverse()
func apply_stone(mat:Material,stone:bool)->void:
 for part in face_parts:part.node.material_override=mat if stone else part.mat
 sync_pose()
