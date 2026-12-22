extends Node3D
## Widened original realm only. Indexed playable ground and coarse visual horizon;
## the external streamed kingdom and original GLB assets remain independent.
const Z_START:float=26.0
const Z_END:float=-210.0
const Z_STEP:float=2.0
var OFFSETS:PackedFloat32Array=PackedFloat32Array([-64,-56,-48,-40,-34,-30,-26,-22,-18,-15,-12,-10,-8,-6,-5,-4,-3,-2.75,-1.4,0,1.4,2.75,3,4,5,6,8,10,12,15,18,22,26,30,34,40,48,56,64])
const BRANCHES:Array=[{"z0":9.0,"z1":-42.0,"side":-1.0,"reach":17.5,"stone":true},{"z0":9.0,"z1":-42.0,"side":1.0,"reach":18.4,"stone":true},{"z0":-83.2,"z1":-108.7,"side":-1.0,"reach":15.0,"stone":false},{"z0":-83.2,"z1":-108.7,"side":1.0,"reach":16.8,"stone":false}]
var realm:Node3D
var terrain_mesh:MeshInstance3D
var horizon_meshes:Array[MeshInstance3D]=[]
var terrain_material:ShaderMaterial
var grass_material:StandardMaterial3D
var bark_material:StandardMaterial3D
var leaf_material:StandardMaterial3D
var stone_material:StandardMaterial3D
var moss_material:StandardMaterial3D
var shade_material:StandardMaterial3D
var earth_path:StandardMaterial3D
var stone_path:StandardMaterial3D
var low_cap:StandardMaterial3D
var low_stem:StandardMaterial3D
var tree_templates:Array[Array]=[]
var groups:Array[Dictionary]=[]
var branch_meshes:Array[MeshInstance3D]=[]
var stream_meshes:Array[MeshInstance3D]=[]
var quality:String="medium"
var rand:=RandomNumberGenerator.new()

func _mat(tex:String,tint:Color,rough:float=0.92)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=tint
	m.roughness=rough
	m.metallic_specular=0.18
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if ResourceLoader.exists(tex):m.albedo_texture=load(tex)
	return m

func build_ground(owner:Node3D)->void:
	realm=owner
	terrain_material=ShaderMaterial.new()
	var shader:=Shader.new()
	shader.code="""shader_type spatial;
uniform sampler2D ground_tex: source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D rock_tex: source_color, repeat_enable, filter_linear_mipmap;
uniform float detail_gain=1.0;
varying vec4 weights;
void vertex(){weights=COLOR;}
void fragment(){
    vec3 earth=texture(ground_tex,UV).rgb;
    vec3 rocky=texture(rock_tex,UV*0.76).rgb;
    float grit=earth.r*0.65+0.19;
    float stone=clamp(weights.r*1.10+earth.r*0.12,0.0,1.0);
    float moss_pattern=smoothstep(0.22,0.60,earth.r+weights.g*0.26);
    vec3 grass=mix(vec3(0.13,0.20,0.108),vec3(0.18,0.34,0.12),moss_pattern);
    vec3 lo=grass*(0.50+earth.r*1.46);
    vec3 hi=rocky*vec3(0.47,0.48,0.57)+vec3(0.038,0.042,0.067);
    vec3 dirt=vec3(0.25,0.19,0.14)*(grit+0.30);
    ALBEDO=mix(mix(lo,hi,stone),dirt,smoothstep(0.1,0.9,weights.b));
    ROUGHNESS=0.91-detail_gain*stone*0.08;
    SPECULAR=0.18+detail_gain*stone*0.09;
}
"""
	terrain_material.shader=shader
	terrain_material.set_shader_parameter("ground_tex",load("res://assets/sky/earth.jpg"))
	terrain_material.set_shader_parameter("rock_tex",load("res://assets/sky/rock.jpg"))
	terrain_mesh=_grid_strip(Z_START,Z_END,OFFSETS,Z_STEP,true)
	terrain_mesh.name="FullPlayableTerrain_128m"
	# Physically playable terrain is the same single indexed mesh used by core's ConcavePolygonShape.
	for side in [-1.0,1.0]:
		var off:=PackedFloat32Array()
		for i in range(11):off.append(side*(64.0+float(i)*12.0))
		if side<0:off.reverse()
		var hm:=_grid_strip(Z_START,Z_END,off,6.0,false)
		hm.name="DistantRidgeWest" if side<0 else "DistantRidgeEast"
		horizon_meshes.append(hm)
	# Behind the spawn, low-cost hills cover the rear skyline rather than ending at the road.
	var far:=PackedFloat32Array()
	for i in range(47):far.append(-184.0+float(i)*8.0)
	var north:=_grid_strip(146.0,Z_START,far,6.0,false,true)
	north.name="DistantNorthernHills"
	horizon_meshes.append(north)

func _ground(x:float,z:float,back:bool=false)->float:
	var y:float=realm.original_height(x,z)
	if back and z>Z_START:
		var t:float=smoothstep(Z_START,92.0,z)
		y+=t*(3.0+5.4*sin(z*0.055+x*0.047)+4.7*cos(x*0.085-z*0.021)+0.08*absf(x))
	return y-0.04

func _vertex(z:float,off:float,back:bool=false)->Vector3:
	var x:float=realm.path_x(z)+off
	return Vector3(x,_ground(x,z,back),z)

func _color(v:Vector3)->Color:
	var d:float=absf(v.x-realm.path_x(v.z))
	var a:float=realm.original_height(v.x-1.0,v.z)
	var b:float=realm.original_height(v.x+1.0,v.z)
	var steep:float=absf(a-b)*0.5
	var rock:float=clampf(smoothstep(0.18,0.94,steep)+smoothstep(52.0,112.0,d)*0.64+realm._cliff_weight(v.z)*smoothstep(2.8,7.2,d)*0.55,0.0,1.0)
	var moss:float=0.50+0.36*sin(v.x*0.18+v.z*0.17)*cos(v.z*0.13-v.x*0.11)
	var road:float=(1.0-smoothstep(2.15,3.05,d))*0.83
	return Color(rock,moss,road,1.0)

func _grid_strip(z0:float,z1:float,offsets:PackedFloat32Array,step:float,physical:bool,back:bool=false)->MeshInstance3D:
	var rows:int=ceili((z0-z1)/step)
	var count:int=offsets.size()
	# Shared indexed grid, compact vertex payload and smoothly averaged normals.
	var verts:=PackedVector3Array()
	var uvs:=PackedVector2Array()
	var colors:=PackedColorArray()
	var indices:=PackedInt32Array()
	for j in range(rows+1):
		var z:float=lerpf(z0,z1,float(j)/float(rows))
		for o in offsets:
			var v:=_vertex(z,o,back)
			verts.append(v)
			uvs.append(Vector2(v.x,v.z)*0.23)
			colors.append(_color(v))
	for j in range(rows):
		for i in range(count-1):
			var a:int=j*count+i
			var b:int=a+1
			var d:int=a+count
			var c:int=d+1
			indices.append_array(PackedInt32Array([a,c,b,a,d,c]))
	var normals:=PackedVector3Array()
	normals.resize(verts.size())
	for j in range(0,indices.size(),3):
		var ia:int=indices[j]
		var ib:int=indices[j+1]
		var ic:int=indices[j+2]
		var n:Vector3=(verts[ic]-verts[ia]).cross(verts[ib]-verts[ia])
		normals[ia]+=n
		normals[ib]+=n
		normals[ic]+=n
	for j in range(normals.size()):normals[j]=normals[j].normalized()
	var arrays:Array=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uvs
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var n:=MeshInstance3D.new()
	n.mesh=mesh
	n.material_override=terrain_material
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if physical else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n

func mesh_height(x:float,z:float)->float:
	# Exact barycentric sample of the playable collider for branch ribbons and vegetation.
	var jj:int=clampi(int(floor((Z_START-z)/Z_STEP)),0,int((Z_START-Z_END)/Z_STEP)-1)
	var z0:float=Z_START-float(jj)*Z_STEP
	var z1:float=z0-Z_STEP
	var t:float=clampf((z0-z)/Z_STEP,0.0,1.0)
	var xbase:float=lerpf(realm.path_x(z0),realm.path_x(z1),t)
	var o:float=x-xbase
	var i:int=0
	while i<OFFSETS.size()-2 and o>OFFSETS[i+1]:i+=1
	var u:float=clampf((o-OFFSETS[i])/(OFFSETS[i+1]-OFFSETS[i]),0.0,1.0)
	var a:float=_vertex(z0,OFFSETS[i]).y
	var b:float=_vertex(z0,OFFSETS[i+1]).y
	var c:float=_vertex(z1,OFFSETS[i+1]).y
	var d:float=_vertex(z1,OFFSETS[i]).y
	if t<=u:return a*(1.0-u)+b*(u-t)+c*t
	return a*(1.0-t)+d*(t-u)+c*u

func branch_offset(cfg:Dictionary,z:float)->float:
	var t:float=clampf((cfg.z0-z)/(cfg.z0-cfg.z1),0.0,1.0)
	var bend:float=smoothstep(0.0,0.19,t)*(1.0-smoothstep(0.77,1.0,t))
	var wobble:float=1.55*sin(t*TAU+cfg.side*0.8)*bend
	return cfg.side*(cfg.reach*bend+wobble)

func _near_branch(x:float,z:float,padding:float=2.1)->bool:
	for c in BRANCHES:
		if z<=c.z0 and z>=c.z1:
			var bx:float=realm.path_x(z)+branch_offset(c,z)
			if absf(x-bx)<padding:return true
	return false

func _make_branch(cfg:Dictionary)->void:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows:int=ceili((cfg.z0-cfg.z1)/0.72)
	var width:float=1.02 if cfg.stone else 0.94
	for i in range(rows):
		var z0:float=lerpf(cfg.z0,cfg.z1,float(i)/float(rows))
		var z1:float=lerpf(cfg.z0,cfg.z1,float(i+1)/float(rows))
		var dx0:float=realm.path_x(z0)+branch_offset(cfg,z0)
		var dx1:float=realm.path_x(z1)+branch_offset(cfg,z1)
		# Subdivide across width and use exact physics mesh sample so path is flush on slopes.
		for j in range(4):
			var s0:float=-width+2.0*width*float(j)/4.0
			var s1:float=-width+2.0*width*float(j+1)/4.0
			var x0:float=dx0+s0
			var x1:float=dx0+s1
			var x2:float=dx1+s1
			var x3:float=dx1+s0
			var a:=Vector3(x0,mesh_height(x0,z0)+0.035,z0)
			var b:=Vector3(x1,mesh_height(x1,z0)+0.035,z0)
			var c:=Vector3(x2,mesh_height(x2,z1)+0.035,z1)
			var d:=Vector3(x3,mesh_height(x3,z1)+0.035,z1)
			for v in [a,c,b,a,d,c]:
				var edge:float=1.0-smoothstep(0.64,1.0,absf((v.x-(dx0 if absf(v.z-z0)<0.01 else dx1))/width))
				st.set_color(Color(0.72+edge*0.28,0.72+edge*0.28,0.74+edge*0.26,1.0 if cfg.stone else edge))
				st.set_uv(Vector2(v.x,v.z)*0.30)
				st.add_vertex(v)
	st.index();st.generate_normals()
	var n:=MeshInstance3D.new()
	n.name="VillageCobbleLoop" if cfg.stone else "ForestDirtTrail"
	n.mesh=st.commit()
	n.material_override=stone_path if cfg.stone else earth_path
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n);branch_meshes.append(n)

func _stream(z0:float,z1:float,side:float)->void:
	# Shallow non-walkable side stream on the rolling valley floor.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count:int=ceili((z0-z1)/1.4)
	for i in range(count):
		var za:float=lerpf(z0,z1,float(i)/float(count))
		var zb:float=lerpf(z0,z1,float(i+1)/float(count))
		var xa:float=realm.path_x(za)+side*(30.5+2.0*sin(za*0.11))
		var xb:float=realm.path_x(zb)+side*(30.5+2.0*sin(zb*0.11))
		var wa:float=1.24+0.26*sin(za*0.23)
		var wb:float=1.24+0.26*sin(zb*0.23)
		var ya:float=mesh_height(xa,za)+0.23
		var yb:float=mesh_height(xb,zb)+0.23
		for v in [Vector3(xa-wa,ya,za),Vector3(xb+wb,yb,zb),Vector3(xa+wa,ya,za),Vector3(xa-wa,ya,za),Vector3(xb-wb,yb,zb),Vector3(xb+wb,yb,zb)]:
			st.set_uv(Vector2(v.x*0.1,v.z*0.065));st.add_vertex(v)
	st.index();st.generate_normals()
	var n:=MeshInstance3D.new()
	n.mesh=st.commit();n.material_override=realm.water_material(false);n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n);stream_meshes.append(n)

func _tube(st:SurfaceTool,pts:Array[Vector3],radii:Array[float],sides:int=7)->void:
	var rings:Array=[]
	for i in range(pts.size()):
		var direction:Vector3=(pts[mini(i+1,pts.size()-1)]-pts[maxi(i-1,0)]).normalized()
		var ax:=Vector3.RIGHT.cross(direction).normalized()
		if ax.length_squared()<0.1:ax=Vector3.FORWARD.cross(direction).normalized()
		var by:=direction.cross(ax).normalized();var ring:Array[Vector3]=[]
		for j in range(sides):
			var a:float=float(j)*TAU/float(sides)
			ring.append(pts[i]+radii[i]*(ax*cos(a)+by*sin(a)))
		rings.append(ring)
	for i in range(pts.size()-1):
		for j in range(sides):
			var next:int=(j+1)%sides
			var vs:Array[Vector3]=[rings[i][j],rings[i+1][j],rings[i+1][next],rings[i][next]]
			var uv:Array[Vector2]=[Vector2(float(j)/sides,float(i)*0.37),Vector2(float(j)/sides,float(i+1)*0.37),Vector2(float(j+1)/sides,float(i+1)*0.37),Vector2(float(j+1)/sides,float(i)*0.37)]
			for k in [0,2,1,0,3,2]:
				st.set_uv(uv[k]);st.add_vertex(vs[k])

func _tree_model(seed:int)->Array:
	var r:=RandomNumberGenerator.new();r.seed=seed
	var wood:=SurfaceTool.new();wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf:=SurfaceTool.new();leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h:float=r.randf_range(5.5,7.9)
	var pts:Array[Vector3]=[Vector3.ZERO,Vector3(0.10,1.1,0.08),Vector3(-0.18,h*0.39,0.16),Vector3(0.20,h*0.62,-0.09),Vector3(0.33,h*0.82,0.05),Vector3(0.04,h,0.25)]
	_tube(wood,pts,[0.58,0.37,0.30,0.24,0.15,0.035],8)
	for i in range(4):
		var a:float=float(i)*TAU/4.0+0.4
		var d:=Vector3(cos(a),0,sin(a))
		_tube(wood,[Vector3(0,0.63,0),d*0.58+Vector3(0,0.13,0),d*1.35],[0.23,0.17,0.035],6)
	var ellipsoid:=SphereMesh.new();ellipsoid.radius=1.0;ellipsoid.height=2.0;ellipsoid.radial_segments=7;ellipsoid.rings=3
	for i in range(7):
		var a:float=float(i)*TAU/7.0+r.randf_range(-0.3,0.3)
		var v:=Vector3(cos(a),0,sin(a))
		var y:float=h*(0.38+float(i%4)*0.115)
		var l:float=r.randf_range(1.22,2.25)
		var tip:Vector3=v*l+Vector3(0,y+r.randf_range(1.1,1.75),0)
		_tube(wood,[Vector3(0,y,0),v*l*0.42+Vector3(0,y+0.45,0),tip],[0.22,0.14,0.028],6)
		var fork:Vector3=tip+v.rotated(Vector3.UP,0.8)*0.72+Vector3(0,0.68,0)
		_tube(wood,[tip-v*0.4,fork],[0.075,0.015],5)
		if seed%3!=0 or i%3==0:
			var sc:=Vector3(r.randf_range(0.82,1.30),r.randf_range(0.54,0.90),r.randf_range(0.83,1.37))
			leaf.append_from(ellipsoid,0,Transform3D(Basis.from_euler(Vector3(0,a,0)).scaled(sc),tip+Vector3(0,0.32,0)))
	leaf.append_from(ellipsoid,0,Transform3D(Basis.IDENTITY.scaled(Vector3(1.25,1.0,1.15)),pts[-1]+Vector3(0,-0.18,0)))
	wood.index();wood.generate_normals()
	return [wood.commit(),leaf.commit()]

func _multi(mesh:Mesh,material:Material,trans:Array[Transform3D],tag:String,center:Vector3,tier:int)->void:
	if trans.is_empty():return
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh;mm.instance_count=trans.size()
	for i in range(trans.size()):mm.set_instance_transform(i,trans[i])
	var n:=MultiMeshInstance3D.new()
	n.name=tag;n.multimesh=mm;n.material_override=material;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n);groups.append({"node":n,"center":center,"count":trans.size(),"tier":tier})

func _forest_patch(z0:float,z1:float,side:float,near_min:float,near_max:float,count:int,tier:int)->void:
	var transforms:Array[Transform3D]=[]
	var sum:=Vector3.ZERO
	for i in range(count):
		var z:float=rand.randf_range(z1,z0)
		var d:float=rand.randf_range(near_min,near_max)
		var x:float=realm.path_x(z)+side*d
		if _near_branch(x,z,2.4):continue
		if z<-48 and z>-74 and d<38.0:continue
		# Existing eyes / face-tree focal areas and main route remain unobstructed.
		if d<12.8 and z<-76.0 and z>-107.0:continue
		var p:=Vector3(x,mesh_height(x,z) if d<61.0 else _ground(x,z),z)
		var s:float=rand.randf_range(0.71,1.25) if tier==0 else rand.randf_range(0.92,1.61)
		var basis:=Basis(Vector3.UP,rand.randf_range(-PI,PI)).scaled(Vector3(s,rand.randf_range(0.86,1.25)*s,s))
		transforms.append(Transform3D(basis,p));sum+=p
		if tier==0 and d<realm.exploration_limit(z)-0.6:
			if realm.legal_position(p):realm.obstacles.append(Vector3(p.x,p.z,0.63*s))
	if transforms.is_empty():return
	var center:Vector3=sum/float(transforms.size())
	var model:Array=tree_templates[roundi(rand.randf_range(0,tree_templates.size()-1))]
	_multi(model[0],bark_material,transforms,"GnarledTrunks",center,tier)
	_multi(model[1],leaf_material,transforms,"DarkCanopy",center,tier)

func _mushroom_patch(z0:float,z1:float,side:float)->void:
	var caps:Array[Transform3D]=[];var stems:Array[Transform3D]=[];var sum:=Vector3.ZERO
	for i in range(32):
		var z:float=rand.randf_range(z1,z0);var x:float=realm.path_x(z)+side*rand.randf_range(8.5,23.5)
		if _near_branch(x,z,1.45):continue
		var p:=Vector3(x,mesh_height(x,z),z);var s:float=rand.randf_range(0.48,1.16)
		var basis:=Basis.IDENTITY.scaled(Vector3.ONE*s)
		stems.append(Transform3D(basis,p+Vector3(0,s*0.33,0)))
		caps.append(Transform3D(basis,p+Vector3(0,s*0.68,0)));sum+=p
	if caps.is_empty():return
	var stem:=CylinderMesh.new();stem.height=0.66;stem.top_radius=0.065;stem.bottom_radius=0.10;stem.radial_segments=7
	var top:=SphereMesh.new();top.radius=0.39;top.height=0.27;top.radial_segments=8;top.rings=4
	var c:=sum/float(caps.size());_multi(stem,low_stem,stems,"MossvaleMushroomStems",c,0);_multi(top,low_cap,caps,"MossvaleMushroomCaps",c,0)

func _fern_mesh()->ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(8):
		var a:float=float(i)*TAU/8.0
		var forward:=Vector3(cos(a),0,sin(a))
		var across:=Vector3(-sin(a),0,cos(a))
		for j in range(5):
			var u:float=float(j)/5.0
			var v:float=float(j+1)/5.0
			var p:Vector3=forward*(u*0.72)+Vector3(0,0.12+sin(u*PI*0.87)*0.48,0)
			var q:Vector3=forward*(v*0.72)+Vector3(0,0.12+sin(v*PI*0.87)*0.48,0)
			var w:float=0.13*(1.0-u*0.90)
			for side in [-1.0,1.0]:
				var tip:Vector3=p+forward*0.13+across*side*w+Vector3.UP*0.04
				for vert in [p,tip,q]:
					st.set_uv(Vector2(vert.x,vert.z)*1.8)
					st.add_vertex(vert)
	st.index();st.generate_normals();return st.commit()

func _undergrowth(z0:float,z1:float,side:float)->void:
	var ferns:Array[Transform3D]=[];var rocks:Array[Transform3D]=[];var sum:=Vector3.ZERO
	for i in range(35):
		var z:float=rand.randf_range(z1,z0)
		var x:float=realm.path_x(z)+side*rand.randf_range(11.0,25.0)
		if _near_branch(x,z,1.20):continue
		var p:=Vector3(x,mesh_height(x,z),z)
		var s:float=rand.randf_range(0.58,1.3)
		var b:=Basis(Vector3.UP,rand.randf_range(-PI,PI)).scaled(Vector3.ONE*s)
		ferns.append(Transform3D(b,p));sum+=p
		if i%4==0:
			var q:=p+Vector3(side*0.42,0.07,0.34)
			rocks.append(Transform3D(Basis(Vector3.UP,float(i)).scaled(Vector3(0.52,0.32,0.38)*s),q))
	if ferns.is_empty():return
	var c:=sum/float(ferns.size())
	_multi(_fern_mesh(),leaf_material,ferns,"LowMossFerns",c,0)
	var rock:=SphereMesh.new();rock.radius=1.0;rock.height=2.0;rock.radial_segments=7;rock.rings=3
	_multi(rock,stone_material,rocks,"WeatheredLooseRocks",c,0)

func _ruin(z:float,side:float)->void:
	# A broken, weathered stone shrine fragment off the branching trail.
	var x:float=realm.path_x(z)+side*21.7
	var root:=Node3D.new();root.position=Vector3(x,mesh_height(x,z),z);add_child(root)
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var brick:=BoxMesh.new();brick.size=Vector3(0.79,0.44,0.75)
	for ix in range(4):
		for j in range(2+(ix%3)):
			var p:=Vector3(float(ix-2)*0.78,0.20+float(j)*0.43,0.1*sin(float(ix+j)))
			st.append_from(brick,0,Transform3D(Basis(Vector3.UP,rand.randf_range(-0.09,0.09)),p))
	for side_local in [-1.0,1.0]:
		for j in range(4 if side_local>0.0 else 5):
			st.append_from(brick,0,Transform3D(Basis(Vector3.UP,rand.randf_range(-0.08,0.08)),Vector3(side_local*2.1,0.2+float(j)*0.43,-0.55)))
	for i in range(6):
		st.append_from(brick,0,Transform3D(Basis.from_euler(Vector3(0,rand.randf_range(-PI,PI),rand.randf_range(-0.45,0.45))).scaled(Vector3.ONE*0.57),Vector3(rand.randf_range(-2.8,2.8),0.14,rand.randf_range(0.4,2.2))))
	var m:=MeshInstance3D.new();m.mesh=st.commit();m.material_override=stone_material;root.add_child(m)
	for sx in [-2.1,0.0,2.1]:
		var p:Vector3=root.position+Vector3(sx,0,0)
		if realm.legal_position(p):realm.obstacles.append(Vector3(p.x,p.z,0.8))
	groups.append({"node":root,"center":root.position,"count":1,"tier":0})

func decorate()->void:
	rand.seed=923705
	bark_material=_mat("res://assets/world/house_Oak.png",Color(0.43,0.35,0.28));bark_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	leaf_material=_mat("res://assets/world/foliage_Moss.png",Color(0.39,0.65,0.46));leaf_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	stone_material=_mat("res://assets/world/gatehouse_AshMasonry.png",Color(0.59,0.66,0.61))
	earth_path=_mat("res://assets/sky/earth.jpg",Color(0.63,0.48,0.31));earth_path.vertex_color_use_as_albedo=true;earth_path.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	stone_path=_mat("res://assets/world/cobble_Cobble.png",Color(0.76,0.69,0.58));stone_path.vertex_color_use_as_albedo=true
	low_cap=_mat("res://assets/world/mushroom_MushroomCap.png",Color(0.62,0.76,1.0));low_cap.emission_enabled=true;low_cap.emission=Color(0.15,0.12,0.28);low_cap.emission_energy_multiplier=0.22
	low_stem=_mat("res://assets/world/mushroom_MushroomStem.png",Color(0.67,0.72,0.53))
	for c in BRANCHES:_make_branch(c)
	_stream(7.0,-39.0,1.0)
	_stream(-79.0,-105.0,-1.0)
	for i in range(3):tree_templates.append(_tree_model(812+i*71))
	for side in [-1.0,1.0]:
		# Immediate forest beyond the old village buildings and both wide forest shoulders.
		for z0 in [12.0,-11.0,-34.0]:
			_forest_patch(z0,maxf(-45.0,z0-23.0),side,22.0,43.0,22,0)
		for z0 in [-79.0,-94.0]:
			_forest_patch(z0,maxf(-111.0,z0-16.0),side,13.8,27.2,28,0)
			_forest_patch(z0,maxf(-111.0,z0-16.0),side,28.3,46.0,23,0)
		_mushroom_patch(-80.0,-110.0,side)
		_undergrowth(-80.0,-110.0,side)
		_undergrowth(-4.0,-39.0,side)
		# Valley floor and distant tree silhouettes beneath Storm Ascent, never the cliff road.
		for z0 in [-50.0,-80.0,-110.0,-140.0,-170.0]:
			_forest_patch(z0,maxf(-201.0,z0-30.0),side,30.0,51.0,20,1)
		for z0 in [22.0,-23.0,-68.0,-113.0,-158.0]:
			_forest_patch(z0,maxf(-203.0,z0-45.0),side,52.0,91.0,28,2)
	_ruin(-95.5,-1.0)
	_ruin(-88.2,1.0)
	_ruin(-28.5,-1.0)
	set_quality(quality)

func set_quality(level:String)->void:
	quality=level.to_lower()
	if terrain_material:terrain_material.set_shader_parameter("detail_gain",0.4 if quality=="low" else 1.0)
	for g in groups:
		var n:Node3D=g.node
		if n is MultiMeshInstance3D:
			var ratio:float=0.55 if quality=="low" else (0.82 if quality=="medium" else 1.0)
			if int(g.tier)==2:ratio*=0.64 if quality=="low" else 0.85 if quality=="medium" else 1.0
			n.multimesh.visible_instance_count=maxi(1,int(float(g.count)*ratio))
	if is_instance_valid(realm) and is_instance_valid(realm.atmosphere):
		realm.atmosphere.fog_density=0.012 if quality=="low" else (0.009 if quality=="medium" else 0.0076)

func update_visibility(camera:Vector3)->void:
	for g in groups:
		var n:Node3D=g.node
		# Distant LOD silhouettes stay in view farther than fine forest detail.
		var distance:float=61.0 if quality=="low" else (90.0 if quality=="medium" else 122.0)
		if int(g.tier)>0:distance+=40.0
		n.visible=absf(camera.z-g.center.z)<distance and absf(camera.x-g.center.x)<distance+26.0
	for n in branch_meshes:n.visible=absf(camera.z-clampf(camera.z,-109.0,9.0))<80.0
	for n in stream_meshes:n.visible=absf(camera.z-clampf(camera.z,-105.0,8.0))<88.0
