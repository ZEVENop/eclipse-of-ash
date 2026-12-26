extends Node3D
## Reusable, mobile-friendly crescent made from two thin tapered strips.
## The effect lives on the actual blade's swing window; no particles,
## collision, light, or per-frame allocations.
var veil: MeshInstance3D
var edge: MeshInstance3D
var veil_mat: StandardMaterial3D
var edge_mat: StandardMaterial3D
const SEGMENTS := 18

func _make_strip(inner: float, outer: float, sharp: bool) -> ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(SEGMENTS):
		for at in [[i,inner],[i+1,inner],[i+1,outer],[i,inner],[i+1,outer],[i,outer]]:
			var f:=float(at[0])/float(SEGMENTS)
			var radius:=float(at[1])
			var taper:=pow(sin(f*PI),.75)
			var a:=lerpf(-1.05,1.05,f)
			var c:=Color(1,1,1,taper*(0.94 if sharp else (.72 if radius>inner else .10)))
			st.set_color(c)
			st.add_vertex(Vector3(sin(a)*radius, sin(a)*.11, -cos(a)*radius))
	return st.commit()

func _material(color: Color) -> StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo=true
	m.albedo_color=color
	m.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	return m

func setup() -> void:
	veil=MeshInstance3D.new()
	veil.name="TaperedBladeTrail"
	veil.mesh=_make_strip(1.65,2.20,false)
	veil_mat=_material(Color(.35,.20,1.0,.9))
	veil.material_override=veil_mat
	veil.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(veil)
	edge=MeshInstance3D.new()
	edge.name="SilverCuttingEdge"
	edge.mesh=_make_strip(2.17,2.215,true)
	edge_mat=_material(Color(.75,.89,1.0,1.0))
	edge.material_override=edge_mat
	edge.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(edge)
	hide()

func show_swing(origin: Vector3, yaw: float, progress: float, impact: float, heavy: bool, side: float, galaxy: bool) -> void:
	var start:=impact-.11
	var end:=impact+.30
	if progress<start or progress>end:
		hide()
		return
	var p:=clampf((progress-start)/(end-start),0.0,1.0)
	var fade:=sin(PI*p)
	global_position=origin
	rotation=Vector3(.06 if not heavy else -.20, yaw + side*lerpf(-.64,.66,p), side*(-.11 if not heavy else -.30))
	scale=Vector3.ONE*(1.10 if heavy else 1.0)
	veil_mat.albedo_color=Color(.38,.13,1.0,fade*.74) if galaxy else Color(.20,.54,.94,fade*.65)
	edge_mat.albedo_color=Color(.83,.65,1.0,fade*.95) if galaxy else Color(.83,.94,1.0,fade*.95)
	show()

# Real blade-sampled ribbon (the legacy crescent stays only as mounted fallback).
var blade_history:Array[PackedVector3Array]=[]
var blade_mesh:ImmediateMesh
var blade_visual:MeshInstance3D
var blade_material:StandardMaterial3D
var blade_fade:=1.
const BLADE_HISTORY:=5

func _ensure_blade()->void:
	if is_instance_valid(blade_visual):return
	blade_mesh=ImmediateMesh.new()
	blade_visual=MeshInstance3D.new();blade_visual.name="PhysicallySampledBladeRibbon";blade_visual.mesh=blade_mesh
	blade_visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blade_material=_material(Color(.82,.91,1.,.62));blade_visual.material_override=blade_material
	add_child(blade_visual)

func clear_blade()->void:
	blade_history.clear()
	if is_instance_valid(blade_mesh):blade_mesh.clear_surfaces()
	if is_instance_valid(blade_visual):blade_visual.hide()
	if is_instance_valid(veil):veil.show()
	if is_instance_valid(edge):edge.show()
	blade_fade=1.

func show_blade(line:PackedVector3Array,galaxy:bool,heavy:bool)->void:
	if line.size()!=2:return
	_ensure_blade()
	global_transform=Transform3D.IDENTITY
	veil.hide();edge.hide()
	blade_visual.show();show()
	blade_fade=1.
	# Only outer half of the actual steel leaves a soft luminous trace.
	var end:=line[1]
	var start:=line[0].lerp(end,.44)
	blade_history.append(PackedVector3Array([start,end]))
	if blade_history.size()>BLADE_HISTORY:blade_history.pop_front()
	blade_material.albedo_color=Color(.59,.37,1.,.72 if heavy else .49) if galaxy else Color(.74,.91,1.,.70 if heavy else .44)
	_draw_blade()

func _draw_blade()->void:
	if not is_instance_valid(blade_mesh):return
	blade_mesh.clear_surfaces()
	if blade_history.size()<2:return
	blade_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(blade_history.size()-1):
		var a:PackedVector3Array=blade_history[i]
		var b:PackedVector3Array=blade_history[i+1]
		var f0:=float(i)/float(blade_history.size()-1)*blade_fade
		var f1:=float(i+1)/float(blade_history.size()-1)*blade_fade
		for v in [[a[0],f0*.14],[b[0],f1*.14],[b[1],f1],[a[0],f0*.14],[b[1],f1],[a[1],f0]]:
			blade_mesh.surface_set_color(Color(1.,1.,1.,float(v[1])))
			blade_mesh.surface_add_vertex(v[0])
	blade_mesh.surface_end()

func fade_blade(dt:float)->void:
	if blade_history.is_empty():return
	blade_fade=maxf(0.,blade_fade-dt*8.)
	if blade_fade<=0.:clear_blade();hide()
	else:_draw_blade()
