extends Node3D
## Reused one-draw-call, directional contact streaks. Brief angular metal
## flecks (not fireworks or floating opaque spheres); camera-facing tapered
## triangles with actual gravity and transparency.
var geometry:ImmediateMesh
var mesh_node:MeshInstance3D
var velocities:=PackedVector3Array()
var age:=0.
var duration:=.19
var active_burst:=false
var tint:=Color(1.,.72,.32)
const COUNT:=7

func _ready()->void:
 geometry=ImmediateMesh.new();mesh_node=MeshInstance3D.new();mesh_node.mesh=geometry
 mesh_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD;m.cull_mode=BaseMaterial3D.CULL_DISABLED;m.vertex_color_use_as_albedo=true;m.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
 mesh_node.material_override=m;add_child(mesh_node);hide();set_process(false)

func burst(p:Vector3,direction:Vector3,heavy:bool,color:Color)->void:
 global_position=p;tint=color;age=0.;duration=.23 if heavy else .17
 var out:=direction.normalized()
 if out.length_squared()<.001:out=Vector3.FORWARD
 var tangent:=out.cross(Vector3.UP).normalized()
 if tangent.length_squared()<.001:tangent=Vector3.RIGHT
 velocities.clear()
 for i in range(COUNT):
  var f:float=float(i)/float(COUNT-1)
  var v:Vector3=(out*.58+tangent*lerpf(-.92,.92,f)+Vector3.UP*(.28+.46*sin(f*PI))).normalized()
  velocities.append(v*(2.15+f*.64)*(1.15 if heavy else 1.))
 active_burst=true;show();set_process(true);_draw()

func _process(dt:float)->void:
 age+=dt
 if age>=duration:
  active_burst=false;hide();set_process(false);geometry.clear_surfaces();return
 _draw()

func _draw()->void:
 geometry.clear_surfaces()
 var camera:Camera3D=get_viewport().get_camera_3d()
 var view:Vector3=(camera.global_position-global_position).normalized() if is_instance_valid(camera) else Vector3.FORWARD
 var fade:=pow(1.-clampf(age/duration,0.,1.),1.35)
 geometry.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(velocities.size()):
  var v:Vector3=velocities[i]
  var point:Vector3=v*age+Vector3.DOWN*age*age*3.
  var tip:Vector3=point+v.normalized()*(.08+.045*fade)
  var tail:Vector3=point-v.normalized()*.045
  var cross:Vector3=v.cross(view).normalized()*(.010+.006*fade)
  if cross.length_squared()<.000001:cross=Vector3.RIGHT*.012
  var warm:=tint.lerp(Color(1.,.98,.84),.60)
  for vertex in [[tail,Color(warm.r,warm.g,warm.b,0.)],[point+cross,Color(warm.r,warm.g,warm.b,fade*.8)],[tip,Color(warm.r,warm.g,warm.b,fade*.18)],[tail,Color(warm.r,warm.g,warm.b,0.)],[tip,Color(warm.r,warm.g,warm.b,fade*.18)],[point-cross,Color(warm.r,warm.g,warm.b,fade*.8)]]:
   geometry.surface_set_color(vertex[1]);geometry.surface_add_vertex(vertex[0])
 geometry.surface_end()
