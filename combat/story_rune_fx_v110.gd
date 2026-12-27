extends RefCounted
## Original in-engine spectral rune. No collider, hit shape or damage.
## One transparent batched thin actual ground ribbon, not an opaque torus.
static var shared_mesh:ArrayMesh
static func _vertex(st:SurfaceTool,r:float,angle:float,c:Color)->void:
 st.set_color(c);st.add_vertex(Vector3(cos(angle)*r,0.,sin(angle)*r))
static func _segment(st:SurfaceTool,a:float,b:float,r0:float,r1:float,c0:Color,c1:Color)->void:
 _vertex(st,r0,a,c0);_vertex(st,r1,b,c1);_vertex(st,r1,a,c1)
 _vertex(st,r0,a,c0);_vertex(st,r0,b,c0);_vertex(st,r1,b,c1)
static func mesh()->ArrayMesh:
 if is_instance_valid(shared_mesh):return shared_mesh
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var color:=Color(.24,.92,.61,.78)
 var transparent:=Color(.12,.60,.43,0.)
 # Soft, very narrow outer and inner arc ribbons; breaks create motion
 # read and visible terrain between them. No solid filled disc.
 for ring in range(2):
  var r:float=1.0 if ring==0 else .77
  var width:float=.048 if ring==0 else .025
  for i in range(48):
   if (i+ring*2)%8==7:continue
   var a:float=TAU*float(i)/48.;var b:float=TAU*float(i+1)/48.
   _segment(st,a,b,r-width,r-width*.24,transparent,color)
   _segment(st,a,b,r-width*.24,r+width*.24,color,color)
   _segment(st,a,b,r+width*.24,r+width,color,transparent)
 # Small angular radial glyphs on the outer ring, in the same mesh/material.
 for i in range(12):
  var a:float=TAU*float(i)/12.;var b:float=a+.025
  _segment(st,a-.025,b,.84,.915,Color(.12,.55,.38,.15),Color(.52,1.,.76,.7))
 st.generate_normals();shared_mesh=st.commit();return shared_mesh
# Keep a planar ribbon inside the actual bridge deck where one exists;
# the ability's original five-meter damage radius is entirely separate.
static func visual_radius(realm:Node3D,pos:Vector3)->float:
 if not is_instance_valid(realm) or not realm.has_method("bridge_surface_at"):return 4.9
 if not is_finite(realm.bridge_surface_at(pos.x,pos.z)):return 4.9
 var limit:float=4.9
 for i in range(24):
  var angle:float=TAU*float(i)/24.
  for step in range(1,34):
   var r:float=float(step)*.15
   if r>=limit:break
   var q:=pos+Vector3(cos(angle)*r,0.,sin(angle)*r)
   if not is_finite(realm.bridge_surface_at(q.x,q.z)):
    limit=minf(limit,maxf(.40,r-.25));break
 return limit
static func spawn(parent:Node3D,pos:Vector3,realm:Node3D)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.name="GuidedEmeraldRuneRibbon";n.mesh=mesh()
 var mat:=StandardMaterial3D.new()
 mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
 mat.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 mat.vertex_color_use_as_albedo=true;mat.albedo_color=Color.WHITE;mat.emission_enabled=false
 n.material_override=mat;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var limit:float=visual_radius(realm,pos)
 n.set_meta("rune_visual_radius",limit)
 parent.add_child(n);n.global_position=pos;n.scale=Vector3(minf(.62,limit),1.,minf(.62,limit))
 return n
static func animate(node:MeshInstance3D,remaining:float)->void:
 var t:float=1.0-clampf(remaining/.48,0.,1.)
 var limit:float=float(node.get_meta("rune_visual_radius",4.9))
 var r:float=lerpf(minf(.62,limit),limit,1.-pow(1.-t,2.))
 node.scale=Vector3(r,1.,r)
 node.rotation.y=t*.28
 var m:StandardMaterial3D=node.material_override
 m.albedo_color=Color(1.,1.,1.,pow(1.-t,1.25))
