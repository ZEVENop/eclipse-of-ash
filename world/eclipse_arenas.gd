extends Node3D
## Actual compact-world boss lairs. Uses original authored Blender GLBs,
## authentic open arch geometry and collidable perimeter architecture.
## No mobs, teleports, encounter or progression logic here.
const WORLD: String="res://assets/world/"
const COSMIC: String="res://assets/cosmic/"
const KINDS:Array[String]=["marrow","kaelen","vespera"]
const NAMES:Array[String]=["Plague Weaver's Ruin","Mirror Mask's Court","Witch Citadel"]
const FALLBACK:Array[Vector2]=[Vector2(-210,-128),Vector2(218,-118),Vector2(95,-285)]
var realm:Node3D
var centers:Array[Vector3]=[]
var arenas:Array[Dictionary]=[]
var caster_points:Array[Vector3]=[]
var packed:Dictionary={}
var mats:Dictionary={}
var batches:Dictionary={}
var shadows:Array[Dictionary]=[]
var built:bool=false
var clock:float=0.0

func build(owner:Node3D)->void:
	if built:return
	built=true
	realm=owner
	_init_materials()
	var discovered:Array=realm.exploration_spawn_points("lords")
	for i in range(3):
		var base:Vector2=FALLBACK[i]
		for p in discovered:
			if Vector2(p.x,p.z).distance_to(base)<2.5:
				base=Vector2(p.x,p.z)
				break
		centers.append(_ground_pos(base))
	for i in range(3):
		_build_arena(i)
	# These are the actual visible lair access tracks. Register their exact
	# centerlines only after all original arena placements have completed,
	# so the map can guide players through the real open approaches.
	for arena in arenas:
		var line:=PackedVector2Array()
		for point in arena.approach:line.append(Vector2(point.x,point.z))
		if line.size()>1:realm.district_paths.append(line)
	set_process(true)

func boss_points()->Array[Vector3]:
	return centers.duplicate()

func boss_point(kind:String)->Vector3:
	var i:int=KINDS.find(kind.to_lower())
	if i<0 or i>=centers.size():return Vector3.ZERO
	return centers[i]

func caster_spawn_points()->Array[Vector3]:
	# Ground anchors. Existing battle.spawn_at applies flying +2.45m offset.
	return caster_points.duplicate()

func aerial_cast_points()->Array[Vector3]:
	var points:Array[Vector3]=[]
	for p in caster_points:points.append(p+Vector3.UP*2.45)
	return points

func map_pins()->Array:
	var pins:Array=[]
	for i in range(centers.size()):
		var p:=centers[i]
		pins.append({"name":NAMES[i],"x":p.x,"z":p.z,"poi":"boss"})
	return pins

func approach_points(kind:String)->Array[Vector3]:
	for a in arenas:
		if a.kind==kind:return a.approach.duplicate()
	return []

func _ground_pos(p:Vector2)->Vector3:
	return Vector3(p.x,realm.height_at(p.x,p.y),p.y)

func _material(name:String,path:String,color:Color,rough:float=0.83,metal:float=0.0)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.resource_name="EclipseArena_"+name
	m.albedo_color=color
	m.roughness=rough
	m.metallic=metal
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if ResourceLoader.exists(path):m.albedo_texture=load(path)
	mats[name]=m
	return m

func _init_materials()->void:
	_material("floor",WORLD+"cobble_Cobble.png",Color(0.69,0.71,0.73),0.82)
	_material("trail","res://assets/sky/earth.jpg",Color(0.70,0.63,0.53),0.93)
	_material("ash",WORLD+"gatehouse_AshMasonry.png",Color(0.65,0.64,0.71),0.92)
	_material("trim",WORLD+"gatehouse_CutLimestone.png",Color(0.91,0.82,0.66),0.76)
	_material("rock",WORLD+"cliff_CliffRock.png",Color(0.60,0.66,0.67),0.92)
	_material("iron",WORLD+"house_Iron.png",Color(0.46,0.48,0.58),0.58,0.48)
	_material("gold",WORLD+"potion_shop_Copper.png",Color(0.82,0.61,0.23),0.55,0.37)
	for i in range(3):
		var c:Color=[Color(0.30,0.64,0.33),Color(0.27,0.62,0.86),Color(0.66,0.28,0.86)][i]
		var m:=_material("glow_%d"%i,"",c,0.67)
		m.emission_enabled=true
		m.emission=c
		m.emission_energy_multiplier=1.5

func _model(parent:Node3D,name:String,p:Vector2,s:float=1.0,yaw:float=0.0,cosmic:bool=false)->Node3D:
	var path:=(COSMIC if cosmic else WORLD)+name+".glb"
	if not packed.has(path):
		if not ResourceLoader.exists(path):return null
		var r:=load(path)
		if not r is PackedScene:return null
		packed[path]=r
	var obj:Node3D=packed[path].instantiate()
	parent.add_child(obj)
	obj.position=_ground_pos(p)
	obj.scale=Vector3.ONE*s
	obj.rotation.y=yaw
	return obj

func _normal(t:Vector2)->Vector2:
	return Vector2(-t.y,t.x)

func _near_path(target:Vector2)->Dictionary:
	var best:=INF
	var path:=PackedVector2Array()
	var best_i:int=-1
	for raw in realm.map_paths():
		if raw.size()<2:continue
		for i in range(raw.size()):
			var p:Vector2=raw[i]
			var d:float=p.distance_squared_to(target)
			if d<best:
				best=d
				best_i=i
				path=raw
	if best_i<0:return {"p":target+Vector2(0,30),"t":Vector2(0,1),"path":PackedVector2Array(),"i":-1}
	var t:Vector2=(path[mini(best_i+1,path.size()-1)]-path[maxi(best_i-1,0)]).normalized()
	return {"p":path[best_i],"t":t,"path":path,"i":best_i}

func _along_path(data:Dictionary,distance:float)->Dictionary:
	var path:PackedVector2Array=data.path
	var j:int=data.i
	var step:int=1 if distance>=0 else -1
	var remaining:float=absf(distance)
	if j<0:return {"p":data.p+data.t*distance,"t":data.t}
	var p:Vector2=path[j]
	while remaining>0.0 and j+step>=0 and j+step<path.size():
		var q:Vector2=path[j+step]
		var l:float=p.distance_to(q)
		if l>=remaining:
			p=p.lerp(q,remaining/maxf(l,0.001))
			remaining=0.0
			break
		remaining-=l
		j+=step
		p=q
	var t:Vector2=(path[mini(j+1,path.size()-1)]-path[maxi(j-1,0)]).normalized()
	return {"p":p+t*step*remaining,"t":t}

func _ground_ribbon(parent:Node3D,from:Vector2,to:Vector2,half:float,mat:String="trail")->Array[Vector3]:
	var direction:Vector2=(to-from).normalized()
	if direction.length()<0.01:return []
	var n:=_normal(direction)
	var rows:=maxi(2,ceili(from.distance_to(to)/0.75))
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var points:Array[Vector3]=[]
	for i in range(rows+1):
		points.append(_ground_pos(from.lerp(to,float(i)/rows)))
	for i in range(rows):
		var a:=from.lerp(to,float(i)/rows)
		var b:=from.lerp(to,float(i+1)/rows)
		var p:=a-n*half
		var q:=a+n*half
		var r:=b+n*half
		var s:=b-n*half
		for v in [p,r,q,p,s,r]:
			st.set_uv(v*0.30)
			st.add_vertex(_ground_pos(v)+Vector3.UP*0.025)
	st.generate_normals()
	var visual:=MeshInstance3D.new()
	visual.name="BossLairAccessTrack"
	visual.mesh=st.commit()
	visual.material_override=mats[mat]
	visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)
	return points

func _arena_disk(parent:Node3D,center:Vector2,radius:float)->void:
	# Real terrain remains authoritative (layer1/4); paving is draped over
	# actual ground triangle heights. No new step or collider blocks combat.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:=ceili(radius/1.25)
	var segments:=48
	for i in range(rings):
		var r0:=radius*float(i)/rings
		var r1:=radius*float(i+1)/rings
		for j in range(segments):
			var a:=TAU*float(j)/segments
			var b:=TAU*float(j+1)/segments
			var p:=center+Vector2(cos(a),sin(a))*r0
			var q:=center+Vector2(cos(a),sin(a))*r1
			var r:=center+Vector2(cos(b),sin(b))*r1
			var s:=center+Vector2(cos(b),sin(b))*r0
			for v in ([p,q,r] if i==0 else [p,q,r,p,r,s]):
				st.set_uv(v*0.25)
				st.add_vertex(_ground_pos(v)+Vector3.UP*0.038)
	st.generate_normals()
	var m:=MeshInstance3D.new()
	m.name="LairPaving_ConformsToPhysicalGround"
	m.mesh=st.commit()
	m.material_override=mats.floor
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)

func _sigil(parent:Node3D,center:Vector2,radius:float,theme:int)->void:
	# Original eclipse seal: two etched rings + cardinal tapered rays.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in [radius,radius*0.82]:
		for j in range(48):
			var a:=TAU*float(j)/48.0
			var b:=TAU*float(j+1)/48.0
			var p:Vector2=center+Vector2(cos(a),sin(a))*(r-0.055)
			var q:Vector2=center+Vector2(cos(a),sin(a))*(r+0.055)
			var r0:Vector2=center+Vector2(cos(b),sin(b))*(r+0.055)
			var s:Vector2=center+Vector2(cos(b),sin(b))*(r-0.055)
			for v in [p,q,r0,p,r0,s]:
				st.set_uv(v*0.4)
				st.add_vertex(_ground_pos(v)+Vector3.UP*0.060)
	for i in range(8):
		var a:=TAU*float(i)/8.0
		var axis:=Vector2(cos(a),sin(a))
		var perpendicular:=_normal(axis)
		var tip:=center+axis*(radius+0.78)
		var p:=center+axis*(radius+0.08)-perpendicular*0.15
		var q:=center+axis*(radius+0.08)+perpendicular*0.15
		for v in [p,tip,q]:
			st.set_uv(v*0.4)
			st.add_vertex(_ground_pos(v)+Vector3.UP*0.065)
	st.generate_normals()
	var m:=MeshInstance3D.new()
	m.name="EclipseSeal"
	m.mesh=st.commit()
	m.material_override=mats["glow_%d"%theme]
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)

func _solid(parent:Node3D,p:Vector3,dim:Vector3,yaw:float=0.0)->void:
	var body:=StaticBody3D.new()
	body.name="ArenaPerimeterWall"
	body.collision_layer=3
	body.collision_mask=0
	body.position=p
	body.rotation.y=yaw
	parent.add_child(body)
	var c:=CollisionShape3D.new()
	var sh:=BoxShape3D.new()
	sh.size=dim
	c.shape=sh
	body.add_child(c)

func _box(parent:Node3D,p:Vector3,dim:Vector3,material:String,yaw:float=0.0,solid:bool=false)->void:
	var m:=BoxMesh.new()
	m.size=dim
	var obj:=MeshInstance3D.new()
	obj.mesh=m
	obj.material_override=mats[material]
	obj.position=p
	obj.rotation.y=yaw
	parent.add_child(obj)
	if solid:_solid(parent,p,dim,yaw)

func _cylinder(parent:Node3D,p:Vector3,top:float,base:float,h:float,material:String,segments:int=10)->void:
	var m:=CylinderMesh.new()
	m.top_radius=top
	m.bottom_radius=base
	m.height=h
	m.radial_segments=segments
	m.rings=1
	var obj:=MeshInstance3D.new()
	obj.mesh=m
	obj.material_override=mats[material]
	obj.position=p
	parent.add_child(obj)

func _pillar(parent:Node3D,p:Vector2,h:float=3.6,theme:int=0,solid:bool=true)->void:
	var pos:=_ground_pos(p)
	_box(parent,pos+Vector3.UP*0.17,Vector3(1.64,0.34,1.64),"ash")
	_box(parent,pos+Vector3.UP*0.4,Vector3(1.33,0.20,1.33),"trim")
	_cylinder(parent,pos+Vector3.UP*(h*0.5+0.15),0.43,0.52,h-0.50,"ash",8)
	for z in [0.68,h-0.45,h-0.18]:
		_cylinder(parent,pos+Vector3.UP*float(z),0.60,0.60,0.12,"trim",8)
	_box(parent,pos+Vector3.UP*h,Vector3(1.18,0.28,1.18),"ash")
	_cylinder(parent,pos+Vector3.UP*(h+0.25),0.05,0.6,0.48,"trim",8)
	if solid:_solid(parent,pos+Vector3.UP*h*0.5,Vector3(1.08,h,1.08))

func _braziers(parent:Node3D,point:Vector2,theme:int)->void:
	var p:=_ground_pos(point)
	_cylinder(parent,p+Vector3.UP*0.13,0.43,0.55,0.26,"ash",8)
	_cylinder(parent,p+Vector3.UP*0.67,0.26,0.36,0.84,"iron",8)
	_cylinder(parent,p+Vector3.UP*1.20,0.48,0.23,0.28,"gold",10)
	_cylinder(parent,p+Vector3.UP*1.46,0.018,0.31,0.48,"glow_%d"%theme,9)
	var l:=OmniLight3D.new()
	l.light_color=mats["glow_%d"%theme].emission
	l.light_energy=1.65
	l.omni_range=8.0
	l.shadow_enabled=false
	l.distance_fade_enabled=true
	l.distance_fade_begin=12.0
	l.distance_fade_length=12.0
	l.position=p+Vector3.UP*1.7
	parent.add_child(l)
	shadows.append({"light":l,"position":l.position,"phase":point.x*0.1})

func _sign(parent:Node3D,p:Vector2,t:Vector2,title:String)->void:
	var g:=_ground_pos(p)
	var yaw:=atan2(t.x,t.y)
	_box(parent,g+Vector3.UP*1.18,Vector3(0.19,2.36,0.19),"ash")
	_box(parent,g+Vector3.UP*1.97,Vector3(3.8,0.69,0.15),"trim",yaw)
	for side in [-1.0,1.0]:
		var label:=Label3D.new()
		label.text=title.to_upper()
		label.font_size=39
		label.pixel_size=0.008
		label.outline_size=6
		label.modulate=Color(1.0,0.82,0.44)
		label.rotation.y=yaw if side>0 else yaw+PI
		label.position=g+Vector3.UP*1.97+Vector3(t.x,0,t.y)*side*0.088
		parent.add_child(label)

func _gate(parent:Node3D,p:Vector2,tangent:Vector2,scale:float)->void:
	# Original GLB contains a genuinely open lancet passage. Colliders cover
	# each supporting side only; the 5.4 m unscaled aperture remains empty.
	var yaw:=atan2(tangent.x,tangent.y)
	_model(parent,"gatehouse",p,scale,yaw)
	var across:=_normal(tangent)
	for side in [-1.0,1.0]:
		var q:=p+across*float(side)*4.35*scale
		var gp:=_ground_pos(q)
		_solid(parent,gp+Vector3.UP*3.65*scale,Vector3(2.90,7.3,2.80)*scale,yaw)

func _low_wall(parent:Node3D,a:Vector2,b:Vector2)->void:
	# Layered masonry wall sections, cut-limestone caps and alternating
	# merlons. Physical boundary supports, no giant invisible rectangle.
	var length:=a.distance_to(b)
	if length<1.0:return
	var count:=ceili(length/3.0)
	var t:Vector2=(b-a).normalized()
	var yaw:=atan2(t.x,t.y)
	for i in range(count):
		var p:=a.lerp(b,(float(i)+0.5)/count)
		var pos:=_ground_pos(p)
		var l:=length/count
		_box(parent,pos+Vector3.UP*0.95,Vector3(0.69,1.9,l+0.04),"ash",yaw,true)
		_box(parent,pos+Vector3.UP*1.96,Vector3(0.88,0.22,l+0.08),"trim",yaw)
		_box(parent,pos+Vector3.UP*2.30,Vector3(0.74,0.58,l*0.55),"ash",yaw)

func _build_arena(theme:int)->void:
	var center3:=centers[theme]
	var center:=Vector2(center3.x,center3.z)
	var root:=Node3D.new()
	root.name=["MarrowPlagueLair","KaelenMirrorCourt","WitchCitadel"][theme]
	add_child(root)
	var nearest:=_near_path(center)
	var to_road:Vector2=(nearest.p-center).normalized()
	if to_road.length()<0.1:to_road=-Vector2(nearest.t)
	var approach:Array[Vector3]=[]
	_arena_disk(root,center,10.8 if theme<2 else 12.6)
	_sigil(root,center,5.3 if theme<2 else 6.2,theme)
	if theme==2:
		approach=_witch_citadel(root,center,nearest)
	else:
		var gate_center:=center+to_road*12.1
		approach=_ground_ribbon(root,nearest.p,center,2.0,"trail")
		_sign(root,gate_center+_normal(to_road)*4.0,to_road,NAMES[theme])
		_ruin_ring(root,center,to_road,theme)
	arenas.append({"root":root,"center":center3,"kind":KINDS[theme],"approach":approach})
	_batch_props(root)
	root.visible=false

func _ruin_ring(root:Node3D,c:Vector2,approach_dir:Vector2,theme:int)->void:
	var a0:=atan2(approach_dir.y,approach_dir.x)
	# Empty 6-8m fighting circle, broken perimeter ruins and obvious entry.
	for i in range(8):
		var a:=a0+TAU*float(i)/8.0
		if i==0 or i==4:continue
		var rad:float=10.4 if i%2==1 else 12.0
		var p:=c+Vector2(cos(a),sin(a))*rad
		_pillar(root,p,2.0+0.45*float(i%3) if theme==0 else 3.8+0.4*float(i%2),theme,true)
		if i%2==0:
			var rock_p:=c+Vector2(cos(a+0.13),sin(a+0.13))*14.9
			_model(root,"cliff",rock_p,0.85+0.12*float(i%3),a*0.6)
	for side in [-1.0,1.0]:
		var p:Vector2=c+approach_dir*9.1+_normal(approach_dir)*side*3.65
		_braziers(root,p,theme)
	if theme==0:
		# Fungus-plagued crypt framed by a gnarled ancient face tree.
		_model(root,"face_tree",c-approach_dir*16.7,1.12,a0,true)
		for j in range(4):
			var angle:=a0+PI+float(j-2)*0.29
			_model(root,"mushroom",c+Vector2(cos(angle),sin(angle))*12.4,1.55+float(j%2)*0.65,angle)
	else:
		# Weathered watchtower spires behind the symmetrical mirrored court.
		for side in [-1.0,1.0]:
			var p:Vector2=c-approach_dir*13.8+_normal(approach_dir)*side*9.5
			_model(root,"tower",p,0.83,a0)
			_solid(root,_ground_pos(p)+Vector3.UP*2.7,Vector3(3.2,5.4,3.2))

func _witch_citadel(root:Node3D,center:Vector2,nearest:Dictionary)->Array[Vector3]:
	# Citadel straddles the *existing* branch and leaves both route ends
	# open, so riding through remains possible. Vespera hovers over an
	# unobstructed central seal while her four casters circle the edge.
	var t:Vector2=nearest.t
	var n:=_normal(t)
	var g0:=_along_path(nearest,-14.0)
	var g1:=_along_path(nearest,14.0)
	var p0:Vector2=g0.p
	var p1:Vector2=g1.p
	_gate(root,p0,g0.t,0.90)
	_gate(root,p1,g1.t,0.90)
	var approach:Array[Vector3]=_ground_ribbon(root,p0,center,2.7,"floor")
	approach.append_array(_ground_ribbon(root,center,p1,2.7,"floor"))
	_sign(root,p0-n*5.4,t*-1.0,"WITCH CITADEL")
	_sign(root,p1+n*5.4,t,"WITCH CITADEL")
	for side in [-1.0,1.0]:
		# Solid outer curtain well away from both gate openings and the
		# boss circle. Stone spires act as long-range navigation landmarks.
		var outer0:Vector2=p0+n*side*10.4
		var outer1:Vector2=p1+n*side*10.4
		_low_wall(root,outer0,outer1)
		for along in [-11.5,11.5]:
			var p:=center+t*float(along)+n*float(side)*13.2
			_model(root,"tower",p,1.06,atan2(t.x,t.y))
			_solid(root,_ground_pos(p)+Vector3.UP*3.7,Vector3(4.1,7.4,4.1))
		for along in [-6.3,6.3]:
			var p:=center+t*float(along)+n*float(side)*7.9
			_braziers(root,p,2)
			var caster:=center+t*float(along)*0.85+n*float(side)*6.25
			var cp:=_ground_pos(caster)
			if realm.legal_position(cp):caster_points.append(cp)
	# Red/violet spire garden: no additional architecture blocks the arena.
	for j in range(3):
		var p:=center+n*15.1+t*float(j-1)*5.7
		_model(root,"mushroom",p,1.3+0.36*float(j%2),float(j))
	return approach

func _batch_props(root:Node3D)->void:
	# Preserve imported GLBs; merge small original stone/iron props per material.
	var groups:Dictionary={}
	var old:Array[MeshInstance3D]=[]
	for child in root.get_children():
		if not child is MeshInstance3D:continue
		var n:=child as MeshInstance3D
		if not (n.mesh is BoxMesh or n.mesh is CylinderMesh):continue
		var material:=n.get_active_material(0)
		if material==null:continue
		var id:=material.get_instance_id()
		if not groups.has(id):
			var st:=SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_material(material)
			groups[id]=st
		var batch:SurfaceTool=groups[id]
		batch.append_from(n.mesh,0,n.transform)
		old.append(n)
	for n in old:
		root.remove_child(n)
		n.queue_free()
	for id in groups:
		var batch:SurfaceTool=groups[id]
		var mesh:=MeshInstance3D.new()
		mesh.name="ArenaStoneDressing"
		mesh.mesh=batch.commit()
		root.add_child(mesh)

func _process(dt:float)->void:
	clock+=dt
	var camera:=get_viewport().get_camera_3d()
	if not is_instance_valid(camera):return
	for a in arenas:
		var n:Node3D=a.root
		n.visible=camera.global_position.distance_to(a.center)<180.0
	for data in shadows:
		var light:OmniLight3D=data.light
		light.visible=camera.global_position.distance_to(data.position)<18.5
		light.light_energy=1.58+0.10*sin(clock*7.1+float(data.phase))
