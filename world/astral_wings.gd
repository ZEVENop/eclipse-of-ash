extends Node3D
## An articulated pair of original membrane wings. Meshes are shared and only
## each wing's root and secondary hinge are animated; no particles or per-frame
## instance creation are required.
var wings:Array[Node3D]=[]
var panels:Array[Node3D]=[]
var renderables:Array[MeshInstance3D]=[]
var live_material:Material
var rib_material:Material
var wing_span:=0.0

func build(body_height:float,material:Material,ribs:Material=null)->void:
 live_material=material
 rib_material=ribs if ribs else material
 wing_span=body_height*1.56
 var h:=body_height
 position=Vector3(0,h*.69,h*.12)
 for side in [-1.0,1.0]:
  var wing:=Node3D.new();wing.name="MembraneWingLeft" if side<0 else "MembraneWingRight"
  add_child(wing);wing.position.x=side*h*.12
  wings.append(wing)
  var panel:=Node3D.new();wing.add_child(panel);panels.append(panel)
  var rootp:=Vector3.ZERO
  var wrist:=Vector3(side*h*.37,h*.28,h*.10)
  var tips:Array[Vector3]=[
   Vector3(side*h*.93,h*.30,h*.18),
   Vector3(side*h*.77,-h*.07,h*.29),
   Vector3(side*h*.59,-h*.30,h*.35),
   Vector3(side*h*.34,-h*.39,h*.30),
   Vector3(side*h*.12,-h*.34,h*.15)]
  # Scalloped sail boundaries with explicit curved spans between bony digits.
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
  for i in range(tips.size()-1):
   var a:Vector3=tips[i];var b:Vector3=tips[i+1]
   var previous:=a
   for k in range(1,8):
    var u:=float(k)/7.0
    var edge:=a.lerp(b,u).lerp(wrist,sin(PI*u)*.21)
    _tri(st,wrist,previous,edge,h);previous=edge
  _tri(st,rootp,wrist,tips[-1],h)
  _tri(st,rootp,Vector3(side*h*.035,-h*.24,h*.03),tips[-1],h)
  st.generate_normals()
  var sail:=MeshInstance3D.new();sail.name="SerratedAstralMembrane";sail.mesh=st.commit();sail.material_override=live_material;sail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  panel.add_child(sail);renderables.append(sail)
  _rib(panel,rootp,wrist,.032*h,.016*h)
  for i in range(tips.size()):
   _rib(panel,wrist,tips[i],.015*h,.003*h)
  _rib(panel,wrist+Vector3(side*h*.02,h*.012,0),wrist+Vector3(side*h*.065,h*.115,h*.009),.02*h,.001*h)

func _tri(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,h:float)->void:
 for p in [a,b,c]:
  st.set_uv(Vector2(absf(p.x)/h,(p.y/h)+.5));st.add_vertex(p)

func _rib(parent:Node3D,a:Vector3,b:Vector3,r0:float,r1:float)->void:
 var mesh:=CylinderMesh.new();mesh.radial_segments=7;mesh.rings=1;mesh.bottom_radius=r0;mesh.top_radius=r1;mesh.height=a.distance_to(b)
 var node:=MeshInstance3D.new();node.mesh=mesh;node.material_override=rib_material;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(node);node.position=(a+b)*.5
 node.basis=Basis(Quaternion(Vector3.UP,(b-a).normalized()))
 renderables.append(node)

func animate(t:float,strength:float=1.0,stone:bool=false)->void:
 for i in range(wings.size()):
  var side:float=-1.0 if i==0 else 1.0
  var angle:float=sin(t*2.7)*.31*strength if not stone else 0.0
  wings[i].rotation.z=side*(.18+angle)
  wings[i].rotation.y=side*(-.28+cos(t*2.7+.45)*.22*strength if not stone else -.28)
  panels[i].rotation.x=sin(t*2.7+.75)*.065*strength if not stone else 0.0

func stone_skin(material:Material)->void:
 for node in renderables:node.material_override=material
 animate(0,0,true)
func live_skin()->void:
 for node in renderables:node.material_override=live_material if node.name=="SerratedAstralMembrane" else rib_material
