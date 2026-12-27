extends Node3D
## A small torn, folded cloth keepsake, not a floating quest icon.
## Existing licensed weathered woven material; a crooked red stitch is its clue.
const CLOTH=preload("res://assets/actors/b03_16_crypt_zombie_zombie_faded_blue_gray_fabric.png")
func build()->void:
 var mesh_instance:=MeshInstance3D.new()
 var st:=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var edge:Array[Vector3]=[
  Vector3(-.19,.025,-.13),Vector3(-.03,.047,-.15),Vector3(.16,.021,-.12),
  Vector3(.19,.036,.04),Vector3(.12,.07,.16),Vector3(-.04,.035,.13),
  Vector3(-.18,.022,.11),Vector3(-.15,.055,-.01)]
 var center:=Vector3(0,.083,0)
 for i in range(edge.size()):
  for p in [center,edge[(i+1)%edge.size()],edge[i]]:
   st.set_uv(Vector2(p.x*.9+.5,p.z*.9+.5))
   st.add_vertex(p)
 st.generate_normals()
 mesh_instance.mesh=st.commit()
 var cloth:=StandardMaterial3D.new()
 cloth.albedo_texture=CLOTH
 cloth.roughness=.93
 cloth.cull_mode=BaseMaterial3D.CULL_DISABLED
 mesh_instance.material_override=cloth
 add_child(mesh_instance)
 # Crooked red thread is rendered as small rounded actual 3D segments.
 var thread:=StandardMaterial3D.new()
 thread.albedo_color=Color(.51,.075,.06)
 thread.roughness=.86
 for i in range(3):
  var a:=Vector3(-.10+.083*i,.097,.012+sin(i*2.1)*.014)
  var b:=a+Vector3(.05,-.007,.045)
  var stitch:=MeshInstance3D.new()
  var tube:=CylinderMesh.new()
  tube.top_radius=.006;tube.bottom_radius=.006;tube.height=a.distance_to(b)
  tube.radial_segments=6;tube.rings=0
  stitch.mesh=tube
  stitch.material_override=thread
  add_child(stitch)
  stitch.position=(a+b)*.5
  stitch.basis=Basis(Quaternion(Vector3.UP,(b-a).normalized()))
 var label:=Label3D.new()
 label.text="TORN COAT PATCH"
 label.font_size=25;label.pixel_size=.0027;label.outline_size=5
 label.modulate=Color(.90,.75,.49)
 label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 label.position.y=.35
 label.no_depth_test=false
 add_child(label)
 hide()
