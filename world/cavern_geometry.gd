extends Node3D
## Original connected rock shell and anchored exposed cliff faces.
## Geometry only: uses the already-verified original realm road and physical shelf.
var realm:Node3D
var cave_mesh:MeshInstance3D
var cave_body:StaticBody3D
var cliff_faces:Array[MeshInstance3D]=[]
var cave_open_z:float=-114.2
var cave_exit_z:float=-152.4
const ARC_STEPS:int=16

func _material(texture_path:String,tint:Color,roughness:float=0.92)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=tint
	m.roughness=roughness
	m.metallic_specular=0.16
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists(texture_path):m.albedo_texture=load(texture_path)
	return m

func build(owner:Node3D)->void:
	realm=owner
	_build_cavern()
	_build_ascent_face(-154.0,-183.8,-1.0)
	_build_ascent_face(-154.0,-183.8,1.0)
	_build_ascent_face(-183.8,-201.5,-1.0)
	_build_ascent_face(-183.8,-201.5,1.0)

func _section(z:float,outer:bool)->Array[Vector3]:
	var center:float=realm.path_x(z)
	var floor:float=realm.road_y(z)
	var depth:float=-z
	# Real interior broadens near the chamber. Wall always beyond legal shelf, not in it.
	var chamber:float=smoothstep(124.0,134.0,depth)*(1.0-smoothstep(143.0,151.5,depth))
	var w:float=realm.ascent_shelf_half(z)+1.0+chamber*1.10
	var spring:float=4.1+chamber*0.65
	var rise:float=4.5+chamber*1.28
	var thickness:float=1.65+0.52*sin(z*0.45)+chamber*0.65 if outer else 0.0
	var ring:Array[Vector3]=[]
	var left_outer:float=center-w-thickness
	var right_outer:float=center+w+thickness
	var left_ground:float=realm.height_at(left_outer,z)
	var right_ground:float=realm.height_at(right_outer,z)
	# Anchored outer flanks extend below existing terrain. There is no horizontal floor slab.
	var left_low:float=minf(floor-2.35,left_ground-0.45)
	var right_low:float=minf(floor-2.35,right_ground-0.45)
	if outer:
		left_low=minf(left_low,floor-4.0)
		right_low=minf(right_low,floor-4.0)
	ring.append(Vector3(left_outer,left_low,z))
	ring.append(Vector3(left_outer-0.18*sin(z*0.77),floor+1.25,z))
	# The pointed/rounded stone ceiling is continuous between both walls, no disconnected roof rocks.
	for j in range(ARC_STEPS+1):
		var theta:float=PI-float(j)*PI/float(ARC_STEPS)
		var rag:float=sin(z*0.78+float(j)*2.07)*0.22+cos(z*0.33-float(j)*1.21)*0.16
		var x:float=center+cos(theta)*(w+thickness+rag)
		var y:float=floor+spring+sin(theta)*(rise+0.85*thickness)+rag
		# On the inward face minimum spring clearance is >3.7m; player/horse travel below.
		ring.append(Vector3(x,y,z))
	ring.append(Vector3(right_outer+0.18*sin(z*0.73),floor+1.25,z))
	ring.append(Vector3(right_outer,right_low,z))
	return ring

func _quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,uv0:Vector2,uv1:Vector2,uv2:Vector2,uv3:Vector2,tint:Color=Color.WHITE)->void:
	var verts:Array[Vector3]=[a,b,c,d]
	var uv:Array[Vector2]=[uv0,uv1,uv2,uv3]
	for k in [0,2,1,0,3,2]:
		st.set_color(tint)
		st.set_uv(uv[k])
		st.add_vertex(verts[k])

func _build_cavern()->void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Deliberately faceted surfaces so seam transitions read as a natural rocky fracture.
	st.set_smooth_group(-1)
	var rows:int=ceili((cave_open_z-cave_exit_z)/1.30)
	var inner_rings:Array=[]
	var outer_rings:Array=[]
	for j in range(rows+1):
		var z:float=lerpf(cave_open_z,cave_exit_z,float(j)/float(rows))
		inner_rings.append(_section(z,false))
		outer_rings.append(_section(z,true))
	var n:int=inner_rings[0].size()
	for j in range(rows):
		for k in range(n-1):
			var za:float=inner_rings[j][k].z
			var zb:float=inner_rings[j+1][k].z
			var u0:float=float(k)*0.24
			var u1:float=float(k+1)*0.24
			var shade:float=0.85+0.12*sin(float(j)*0.88+float(k)*0.53)
			var tint:=Color(shade,shade,shade)
			_quad(st,inner_rings[j][k],inner_rings[j][k+1],inner_rings[j+1][k+1],inner_rings[j+1][k],Vector2(u0,za*0.22),Vector2(u1,za*0.22),Vector2(u1,zb*0.22),Vector2(u0,zb*0.22),tint)
			var ot:=Color(0.95,0.99,1.0)
			_quad(st,outer_rings[j][k],outer_rings[j+1][k],outer_rings[j+1][k+1],outer_rings[j][k+1],Vector2(u0,za*0.22),Vector2(u0,zb*0.22),Vector2(u1,zb*0.22),Vector2(u1,za*0.22),ot)
	# Both visible cave mouths contain a thick ring of real rock; don't close the aperture.
	for j in [0,rows]:
		for k in range(n-1):
			var a:Vector3=inner_rings[j][k];var b:Vector3=inner_rings[j][k+1]
			var c:Vector3=outer_rings[j][k+1];var d:Vector3=outer_rings[j][k]
			_quad(st,a,b,c,d,Vector2(a.x,a.y)*0.32,Vector2(b.x,b.y)*0.32,Vector2(c.x,c.y)*0.32,Vector2(d.x,d.y)*0.32,Color(0.89,0.91,0.95))
	# Join underside of both side walls into the hillside along the entire length.
	for j in range(rows):
		for k in [0,n-1]:
			var a:Vector3=inner_rings[j][k];var b:Vector3=outer_rings[j][k]
			var c:Vector3=outer_rings[j+1][k];var d:Vector3=inner_rings[j+1][k]
			_quad(st,a,b,c,d,Vector2(a.x,a.z)*0.22,Vector2(b.x,b.z)*0.22,Vector2(c.x,c.z)*0.22,Vector2(d.x,d.z)*0.22)
	st.index();st.generate_normals()
	cave_mesh=MeshInstance3D.new();cave_mesh.name="ConnectedStoneCavern"
	cave_mesh.mesh=st.commit()
	var m:=_material("res://assets/world/cliff_CliffRock.png",Color(0.57,0.62,0.72),0.96)
	m.vertex_color_use_as_albedo=true
	cave_mesh.material_override=m
	cave_mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(cave_mesh)
	# Concave shell collision is real; ring leaves unobstructed route from entrance to exit.
	cave_body=StaticBody3D.new();cave_body.name="SolidCavernShell"
	preload("res://world/traversal_surfaces_v19.gd").tag(cave_body,"cave_stone_shell")
	add_child(cave_body)
	var col:=CollisionShape3D.new();var shape:ConcavePolygonShape3D=cave_mesh.mesh.create_trimesh_shape()
	shape.backface_collision=true;col.shape=shape;cave_body.add_child(col)

func _face_vertex(z:float,side:float,offset:float,index:int)->Vector3:
	var x:float=realm.path_x(z)+side*(realm.ascent_shelf_half(z)+offset)
	# Follow terrain actual positions. A small surface relief never projects into playable lane.
	var y:float=realm.original_height(x,z)
	var relief:float=(0.11*sin(z*1.7+float(index)*1.51)+0.085*cos(x*0.8-z*0.9))*smoothstep(0.15,1.2,offset)
	return Vector3(x,y+0.065+relief,z)

func _build_ascent_face(z0:float,z1:float,side:float)->void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_smooth_group(-1)
	var rows:int=ceili((z0-z1)/1.45)
	var offsets:Array[float]=[0.36,1.15,2.1,3.7,5.8,8.0,10.0]
	for i in range(rows):
		var a:float=lerpf(z0,z1,float(i)/float(rows));var b:float=lerpf(z0,z1,float(i+1)/float(rows))
		for k in range(offsets.size()-1):
			var p:=_face_vertex(a,side,offsets[k],k)
			var q:=_face_vertex(a,side,offsets[k+1],k+1)
			var r:=_face_vertex(b,side,offsets[k+1],k+1)
			var s:=_face_vertex(b,side,offsets[k],k)
			_quad(st,p,q,r,s,Vector2(p.z,p.y)*0.27,Vector2(q.z,q.y)*0.27,Vector2(r.z,r.y)*0.27,Vector2(s.z,s.y)*0.27)
	st.index();st.generate_normals()
	var n:=MeshInstance3D.new();n.name="AnchoredRuggedCliffFace"
	n.mesh=st.commit()
	n.material_override=_material("res://assets/world/cliff_CliffRock.png",Color(0.61,0.66,0.72),0.96)
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(n);cliff_faces.append(n)

func update_visibility(camera:Vector3)->void:
	if cave_mesh:cave_mesh.visible=camera.z<-75.0 and camera.z>-193.0
	for n in cliff_faces:n.visible=camera.z<-112.0 and camera.z>-260.0
