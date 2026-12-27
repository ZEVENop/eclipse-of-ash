extends Node3D
## Nonblocking horse-drawn merchant traffic. Routes follow the actual mapped
## road polylines, with physical wagon/horse hulls and party-aware yielding.
const HORSE=preload("res://assets/actors/horse_rigged.glb")
const RIG=preload("res://combat/rig_driver.gd")
const CartArt=preload("res://world/merchant_cart_art.gd")
const DRIVER=preload("res://assets/actors/villager.glb")
var realm:Node3D
var player:Node3D
var carts:Array[Dictionary]=[]
var mats:Dictionary={}
var material_quality:="";var box_cache:Dictionary={}
var built:=false

func build(owner:Node3D)->void:
	if built:return
	built=true
	realm=owner
	_make_materials()
	var paths:Array=realm.map_paths()
	if paths.is_empty():return
	# Three central merchant routes plus actual long radial roads in the expanded kingdom.
	for idx in [0,2,8]:
		if idx<paths.size():_add_route(paths[idx],0.16+float(carts.size())*0.11)
	var long_count:=0
	for path in paths:
		if path.size()<4:continue
		var len:=0.0
		for i in range(1,path.size()):len+=path[i-1].distance_to(path[i])
		if len<2200.0 or path[0].distance_to(path[-1])<1300.0:continue
		if long_count>=4:break
		_add_route(path,.11)
		_add_route(path,.39)
		long_count+=1
	set_physics_process(true)

func _add_route(path:PackedVector2Array,fraction:float)->void:
	if path.size()<4:return
	var points:=_make_loop(path)
	if points.size()<5:return
	var lens:=PackedFloat32Array([0.0])
	for i in range(1,points.size()):
		lens.append(lens[-1]+points[i-1].distance_to(points[i]))
	if lens[-1]<15.0:return
	var cart:=_new_cart(carts.size())
	cart["points"]=points;cart["lens"]=lens;cart["length"]=lens[-1]
	cart["distance"]=lens[-1]*fraction
	cart["speed"]=1.35+float(carts.size()%3)*.13
	cart["actual_speed"]=cart.speed
	cart["far_dt"]=0.0
	cart["far_phase"]=(1.0+float(carts.size()%15))/60.0
	cart["far_wait"]=cart.far_phase
	cart["was_near"]=false
	carts.append(cart)
	_place(cart,0.0)

func set_player(hero:Node3D)->void:
	player=hero

# Nearby people and the two physical parts of other caravans are obstacles.
# A player riding at full speed cannot pass through wagon hulls.
func _yield_factor(c:Dictionary)->float:
	var avoidance:Array[Vector3]=[]
	if is_instance_valid(player):
		avoidance.append(player.global_position)
		var game:=player.get_parent()
		if is_instance_valid(game) and "companions" in game and is_instance_valid(game.companions):
			for member in game.companions.members:
				if is_instance_valid(member.body):avoidance.append(member.body.global_position)
	for other in carts:
		if other.root==c.root:continue
		avoidance.append(other.horse.global_position)
		avoidance.append(other.wagon.global_position)
	var factor:=1.0
	for offset in [0.0,-2.65]:
		var d:float=float(c.distance)+offset
		var p:=_bridge_lane_point(c,d)
		var f:Vector2=(_bridge_lane_point(c,d+0.4)-_bridge_lane_point(c,d-0.4)).normalized()
		var ground:=_at(c,d).y
		for obstacle in avoidance:
			if absf(obstacle.y-ground)>2.0:continue
			var rel:=Vector2(obstacle.x,obstacle.z)-p
			var forward:float=rel.dot(f)
			var lateral:float=absf(rel.cross(f))
			if forward< -0.4 or forward>4.8 or lateral>1.40:continue
			factor=minf(factor,smoothstep(2.25,4.8,rel.length()))
	return factor

func _physical_hull(parent:Node3D,center:Vector3,size:Vector3)->void:
	var body:=AnimatableBody3D.new()
	body.name="TrafficCollision"
	body.collision_layer=1
	body.collision_mask=0
	body.sync_to_physics=false
	var shape:=BoxShape3D.new();shape.size=size
	var collider:=CollisionShape3D.new();collider.position=center;collider.shape=shape
	body.add_child(collider);parent.add_child(body)

func _make_materials()->void:
	for k in ["wood","dark","iron","cloth","rope"]:
		var m:=StandardMaterial3D.new()
		m.roughness=0.92
		m.albedo_color={
			"wood":Color(0.43,0.23,0.095),"dark":Color(0.18,0.085,0.038),
			"iron":Color(0.17,0.18,0.20),"cloth":Color(0.29,0.26,0.18),
			"rope":Color(0.32,0.19,0.095)
		}[k]
		if k in ["wood","dark"] and ResourceLoader.exists("res://assets/world/house_Oak.png"):
			m.albedo_texture=load("res://assets/pbr/wood_planks_dirt_diff.jpg")
			m.normal_texture=load("res://assets/pbr/wood_planks_dirt_nor_gl.jpg");m.normal_scale=.36
			m.roughness_texture=load("res://assets/pbr/wood_planks_dirt_rough.jpg");m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
			m.albedo_color=Color(.56,.55,.50) if k=="wood" else Color(.38,.36,.32)
		if k=="iron":m.metallic=0.7;m.roughness=0.66
		if k=="cloth":
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			m.albedo_color=Color(.83,.76,.65);m.albedo_texture=load("res://assets/world/merchant_linen_ct.png")
			m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mats[k]=m

func _make_loop(raw:PackedVector2Array)->PackedVector2Array:
	# True perimeter loop stays on centerline. Open branch routes become paired
	# parallel 0.95m lanes with continuous semicircle turns at junctions.
	if raw[0].distance_to(raw[-1])<3.0:
		var out:=raw.duplicate()
		if out[0].distance_to(out[-1])>0.001:out.append(out[0])
		return out
	var left:=PackedVector2Array()
	var right:=PackedVector2Array()
	var radius:=0.95
	for i in range(raw.size()):
		var d:Vector2=(raw[mini(i+1,raw.size()-1)]-raw[maxi(i-1,0)]).normalized()
		var n:=Vector2(-d.y,d.x)*radius
		left.append(raw[i]+n);right.append(raw[i]-n)
	var out:=left.duplicate()
	var end:=raw[-1];var t:Vector2=(raw[-1]-raw[-2]).normalized();var n:=Vector2(-t.y,t.x)
	for i in range(1,10):
		var a:=PI*float(i)/10.0
		out.append(end+(n*cos(a)+t*sin(a))*radius)
	for i in range(right.size()-1,-1,-1):out.append(right[i])
	var start:=raw[0];t=(raw[1]-raw[0]).normalized();n=Vector2(-t.y,t.x)
	for i in range(1,10):
		var a:=PI*float(i)/10.0
		out.append(start+(-n*cos(a)-t*sin(a))*radius)
	out.append(out[0])
	return out

func _timber_box(size:Vector3)->ArrayMesh:
	var key:=str(size)
	if box_cache.has(key):return box_cache[key]
	var bx:=BoxMesh.new();bx.size=size
	var arrays:=bx.surface_get_arrays(0)
	var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var uv:=PackedVector2Array();uv.resize(verts.size())
	for i in verts.size():
		var v:Vector3=verts[i];var n:Vector3=normals[i]
		if absf(n.x)>.5:uv[i]=(Vector2(v.y,v.z) if size.z>size.y else Vector2(v.z,v.y))*1.10
		elif absf(n.y)>.5:uv[i]=(Vector2(v.x,v.z) if size.z>size.x else Vector2(v.z,v.x))*1.10
		else:uv[i]=(Vector2(v.x,v.y) if size.y>size.x else Vector2(v.y,v.x))*1.10
	arrays[Mesh.ARRAY_TEX_UV]=uv
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	box_cache[key]=mesh;return mesh

func _box(parts:Array,key:String,p:Vector3,size:Vector3,rot:Vector3=Vector3.ZERO)->void:
	var mesh:Mesh=_timber_box(size) if key in ["wood","dark"] else BoxMesh.new()
	if mesh is BoxMesh:(mesh as BoxMesh).size=size
	parts.append([key,mesh,Transform3D(Basis.from_euler(rot),p)])
func _cyl(parts:Array,key:String,p:Vector3,r:float,h:float,rot:Vector3=Vector3.ZERO)->void:
	var m:=CylinderMesh.new();m.top_radius=r;m.bottom_radius=r;m.height=h;m.radial_segments=10;m.rings=1
	parts.append([key,m,Transform3D(Basis.from_euler(rot),p)])
func _cargo_barrel(parts:Array,center:Vector3)->void:
	# Stave-like profile and fitted forged hoops. Existing cargo position and
	# physical hull are unchanged; this is a single merged timber surface.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ys:Array[float]=[-.30,-.25,-.12,0.,.12,.25,.30]
	var radii:Array[float]=[.207,.222,.243,.25,.243,.222,.207]
	for r in range(ys.size()-1):
		for i in range(14):
			var a:=TAU*float(i)/14.;var b:=TAU*float(i+1)/14.
			var va:=Vector3(cos(a)*radii[r],ys[r],sin(a)*radii[r])
			var vb:=Vector3(cos(b)*radii[r],ys[r],sin(b)*radii[r])
			var vc:=Vector3(cos(b)*radii[r+1],ys[r+1],sin(b)*radii[r+1])
			var vd:=Vector3(cos(a)*radii[r+1],ys[r+1],sin(a)*radii[r+1])
			for v in [[va,Vector2(float(i)/7.,ys[r])],[vb,Vector2(float(i+1)/7.,ys[r])],[vc,Vector2(float(i+1)/7.,ys[r+1])],[va,Vector2(float(i)/7.,ys[r])],[vc,Vector2(float(i+1)/7.,ys[r+1])],[vd,Vector2(float(i)/7.,ys[r+1])]]:
				st.set_uv(v[1]);st.add_vertex(v[0])
	st.generate_normals();parts.append(["dark",st.commit(),Transform3D(Basis.IDENTITY,center)])
	_cyl(parts,"wood",center+Vector3.UP*.287,.207,.036)
	_cyl(parts,"dark",center-Vector3.UP*.287,.207,.036)
	for y in [-.20,.20]:_cyl(parts,"iron",center+Vector3.UP*y,.237,.055)
	_cyl(parts,"iron",center,.255,.032)

func _beam(parts:Array,key:String,a:Vector3,b:Vector3,thickness:float)->void:
	var delta:=b-a
	var mesh:=_timber_box(Vector3(thickness,thickness,delta.length()))
	var basis:=Basis.looking_at(delta.normalized(),Vector3.UP if absf(delta.normalized().dot(Vector3.UP))<0.95 else Vector3.FORWARD)
	parts.append([key,mesh,Transform3D(basis,(a+b)*0.5)])
func _merge(parent:Node3D,parts:Array,nm:String)->void:
	var mesh:=ArrayMesh.new()
	for key in mats:
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);var present:=false
		for item in parts:
			if item[0]!=key:continue
			st.append_from(item[1],0,item[2]);present=true
		if present:
			st.set_material(mats[key]);st.generate_tangents();st.commit(mesh)
	if mesh.get_surface_count()==0:return
	var mi:=MeshInstance3D.new();mi.name=nm;mi.mesh=mesh;mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

func _wheel(parent:Node3D,x:float,z:float)->Node3D:
	var w:=Node3D.new();w.position=Vector3(x,0.43,z);parent.add_child(w)
	var p:Array=[]
	# Proper spoked medieval wheel, dark iron tyre and axle boss.
	for k in ["wood","iron"]:
		var ring:=TorusMesh.new();ring.inner_radius=0.325 if k=="wood" else 0.405
		ring.outer_radius=0.425 if k=="wood" else 0.445;ring.rings=20;ring.ring_segments=6
		p.append([k,ring,Transform3D(Basis(Vector3.FORWARD,PI/2.0),Vector3.ZERO)])
	for i in range(8):
		var a:=float(i)*TAU/8.0
		_beam(p,"dark",Vector3.ZERO,Vector3(0,cos(a),sin(a))*0.37,0.042)
	_cyl(p,"iron",Vector3.ZERO,0.115,0.20,Vector3(0,0,PI/2.0))
	_merge(w,p,"SpokesAndForgedTyre")
	return w

func _new_cart(i:int)->Dictionary:
	var root:=Node3D.new();root.name="TravelingMerchant%d"%i;add_child(root)
	var horse:=HORSE.instantiate() as Node3D;horse.name="CaravanHorse";root.add_child(horse)
	var rig=RIG.new().bind(horse,"horse")
	rig.locomotion(1.45)
	var cart:=Node3D.new();cart.name="MerchantWagon";root.add_child(cart)
	var p:Array=[]
	# Floor planks, rails, reinforced corner struts and axle.
	for j in range(7):
		_box(p,"wood",Vector3(-0.59+float(j)*0.197,0.70,0),Vector3(0.19,0.10,1.90))
	for side in [-1.0,1.0]:
		_box(p,"dark",Vector3(side*0.68,0.87,0),Vector3(0.12,0.16,1.98))
		_box(p,"wood",Vector3(side*0.66,1.10,0),Vector3(0.075,0.28,1.93))
		for z in [-0.86,-0.28,0.34,0.86]:
			_box(p,"dark",Vector3(side*0.69,1.05,z),Vector3(0.12,0.56,0.12))
			_box(p,"iron",Vector3(side*0.75,1.18,z),Vector3(0.025,0.14,0.13))
		_beam(p,"dark",Vector3(side*0.56,0.55,-0.89),Vector3(side*0.42,0.92,-2.24),0.095)
	for z in [-0.92,0.92]:
		_box(p,"wood",Vector3(0,0.94,z),Vector3(1.36,0.40,0.10))
		_box(p,"dark",Vector3(0,0.59,z),Vector3(1.40,0.12,0.15))
	_cyl(p,"iron",Vector3(0,0.43,0.12),0.065,1.78,Vector3(0,0,PI/2.0))
	# Cargo crates with cross braces and a real barrel, all textured.
	for off in [Vector3(-0.30,0.93,-0.22),Vector3(0.28,0.94,0.38)]:
		_box(p,"wood",off,Vector3(0.54,0.41,0.57))
		for z in [-0.29,0.29]:
			_beam(p,"dark",off+Vector3(-0.24,-0.17,z),off+Vector3(0.24,0.17,z),0.045)
			_beam(p,"dark",off+Vector3(0.24,-0.17,z),off+Vector3(-0.24,0.17,z),0.045)
	_cargo_barrel(p,Vector3(.34,1.03,-.50))
	if i%2==1:
		for z in [-0.82,0.0,0.82]:
			for j in range(8):
				var a:=PI*float(j)/8.0;var b:=PI*float(j+1)/8.0
				_beam(p,"dark",Vector3(cos(a)*0.67,1.20+sin(a)*0.62,z),Vector3(cos(b)*0.67,1.20+sin(b)*0.62,z),0.041)
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in range(12):
			var a:=PI*float(j)/12.0;var b:=PI*float(j+1)/12.0
			var va:=Vector3(cos(a)*0.68,1.20+sin(a)*0.63,-0.88)
			var vb:=Vector3(cos(b)*0.68,1.20+sin(b)*0.63,-0.88)
			var vc:=vb+Vector3(0,0,1.76);var vd:=va+Vector3(0,0,1.76)
			for row in [[va,Vector2(float(j)/3.,0.)],[vb,Vector2(float(j+1)/3.,0.)],[vc,Vector2(float(j+1)/3.,3.)],[va,Vector2(float(j)/3.,0.)],[vc,Vector2(float(j+1)/3.,3.)],[vd,Vector2(float(j)/3.,3.)]]:
				st.set_uv(row[1]);st.add_vertex(row[0])
		st.generate_normals();p.append(["cloth",st.commit(),Transform3D.IDENTITY])
	# A real front driver's bench, mounted seated merchant, reins and footboard
	# ahead of the cargo canopy. The imported villager retains skeletal motion.
	_box(p,"wood",Vector3(0.0,.91,-1.15),Vector3(1.12,.14,.54))
	_box(p,"dark",Vector3(0.0,.46,-1.48),Vector3(.95,.10,.46))
	_merge(cart,p,"WagonTimberCargo")
	var driver:=DRIVER.instantiate() as Node3D
	driver.name="SeatedMerchantDriver"
	cart.add_child(driver)
	driver.position=Vector3(0.0,.18,-1.16)
	var driver_rig=RIG.new().bind(driver,"humanoid")
	if driver_rig.has("mount"):driver_rig.mounted_pose(0.0)
	elif driver_rig.has("rest"):driver_rig.play_state("rest",0.0,.15,true)
	var wheels:Array=[]
	for side in [-1.0,1.0]:wheels.append(_wheel(cart,side*0.81,0.12))
	_physical_hull(horse,Vector3(0.0,.78,0.03),Vector3(.68,1.42,1.75))
	_physical_hull(cart,Vector3(0.0,.93,0.0),Vector3(1.55,1.65,2.0))
	var data:Dictionary={"root":root,"horse":horse,"wagon":cart,"rig":rig,"driver":driver,"driver_rig":driver_rig,"wheels":wheels,"spin":0.0}
	CartArt.prepare(data,i)
	return data

func _point(c:Dictionary,d:float)->Vector2:
	var lens:PackedFloat32Array=c.lens;var path:PackedVector2Array=c.points
	d=fposmod(d,float(c.length))
	var lo:=0;var hi:=lens.size()-1
	while hi-lo>1:
		var mid:=(lo+hi)/2
		if lens[mid]<=d:lo=mid
		else:hi=mid
	return path[lo].lerp(path[hi],(d-lens[lo])/maxf(0.001,lens[hi]-lens[lo]))

func _bridge_lane_point(c:Dictionary,d:float)->Vector2:
	var p:=_point(c,d)
	# The original 0.95m loop lanes are appropriate for ordinary roads,
	# but a full-width physical wagon can occupy the center of Heliac
	# Bridge and deadlock against a mounted player. Reserve a central
	# passage; use both original traffic directions and leave real rails,
	# wagon geometry and colliders intact. Blend only near bridge ends.
	if p.y>=realm.HELIAC_NORTH or p.y<=realm.HELIAC_SOUTH:return p
	var center:float=realm.path_x(p.y)
	var lateral:float=p.x-center
	if absf(lateral)>2.15:return p
	var direction:Vector2=_point(c,d+.4)-_point(c,d-.4)
	if absf(direction.y)<absf(direction.x)*.7:return p
	var side:float=signf(lateral)
	if absf(lateral)<.22:side=-signf(direction.y)
	var weight:float=smoothstep(0.,6.,minf(realm.HELIAC_NORTH-p.y,p.y-realm.HELIAC_SOUTH))
	# 1.72m center offset plus 0.775m wagon half-width leaves 0.555m
	# before rail center at 2.94m; central gap 1.89m fits mounted capsule.
	var target:float=center+side*1.72
	return Vector2(lerpf(p.x,target,weight),p.y)

func _at(c:Dictionary,d:float)->Vector3:
	var p:=_bridge_lane_point(c,d)
	return Vector3(p.x,realm.height_at(p.x,p.y)+0.028,p.y)

func _orient(node:Node3D,c:Dictionary,d:float,span:float)->void:
	var pos:=_at(c,d);var front:=_at(c,d+span);var rear:=_at(c,d-span)
	var travel:Vector3=front-rear
	if travel.length_squared()>0.0001:
		node.global_transform=Transform3D(Basis.looking_at(travel.normalized(),Vector3.UP),pos)
	else:node.global_position=pos

func _place(c:Dictionary,dt:float)->void:
	var target:float=float(c.speed)*_yield_factor(c)
	# Brake immediately for an occupied lane; smoothly resume after it clears.
	c.actual_speed=minf(target,move_toward(float(c.actual_speed),target,2.2*dt)) if target<float(c.actual_speed) else move_toward(float(c.actual_speed),target,1.0*dt)
	c.distance=fposmod(float(c.distance)+float(c.actual_speed)*dt,float(c.length))
	_orient(c.horse,c,c.distance,0.42)
	_orient(c.wagon,c,float(c.distance)-2.65,0.66)
	c.spin=fposmod(float(c.spin)+float(c.actual_speed)*dt/0.435,TAU)
	for w in c.wheels:w.rotation.x=-float(c.spin)
	var camera:=get_viewport().get_camera_3d()
	var near:bool=not is_instance_valid(camera) or camera.global_position.distance_squared_to(c.horse.global_position)<115.0*115.0
	c.root.visible=near
	if is_instance_valid(c.rig.player):
		c.rig.player.active=near
	if near:
		c.rig.locomotion(float(c.actual_speed))
		c.driver.rotation.x=sin(float(c.spin)*.4)*.045*clampf(float(c.actual_speed),0.0,1.0)
		if c.driver_rig.has("mount"):c.driver_rig.mounted_pose(float(c.actual_speed))
	if is_instance_valid(c.driver_rig.player):c.driver_rig.player.active=near
	CartArt.update(c,camera.global_position if is_instance_valid(camera) else c.horse.global_position,realm.quality,near,dt)

func _physics_process(dt:float)->void:
	if not is_instance_valid(realm):return
	var quality_key:String=realm.quality+str(realm.mobile_scene)
	if material_quality!=quality_key:
		material_quality=quality_key
		for key in ["wood","dark"]:
			mats[key].normal_enabled=realm.quality=="high" or (realm.quality=="medium" and not realm.mobile_scene)
	# Off-screen merchants still travel the same route and yield to other
	# traffic, but sample and pose at 4Hz. Nearby hulls and rigs remain 60Hz.
	# At wagon speed, each deferred far step is <0.5m and outside player range.
	var camera:=get_viewport().get_camera_3d()
	for c in carts:
		var pos:Vector3=c.horse.global_position
		var nearby:bool=not is_instance_valid(camera) or camera.global_position.distance_squared_to(pos)<145.0*145.0
		if is_instance_valid(player):nearby=nearby or player.global_position.distance_squared_to(pos)<145.0*145.0
		# A group of distant carts used to advance simultaneously every 15
		# physics ticks. Spread that same bounded work across the interval.
		# No simulation time is discarded or pre-advanced.
		if nearby:
			c.was_near=true
			c.far_wait=c.far_phase
		elif bool(c.was_near):
			c.was_near=false
			c.far_wait=c.far_phase
		c.far_dt=float(c.far_dt)+dt
		if nearby or float(c.far_dt)+.0000001>=float(c.far_wait):
			var step:float=c.far_dt
			c.far_dt=0.0
			if not nearby:c.far_wait=.25
			_place(c,step)
