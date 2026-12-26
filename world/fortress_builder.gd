extends Node3D
## Shared physical Gothic masonry construction, local +Z faces approach.
const GemLamp=preload("res://world/gem_lamp.gd")
const W:="res://assets/world/"
var realm:Node3D
var complex_root:Node3D
var anchor:=Vector3.ZERO
var facing:=0.0
var wall:StaticBody3D
var mats:Dictionary={}
var batches:Dictionary={}
var lamps:Array[OmniLight3D]=[]
var clock:=0.0
var lamp_clock:float=0.0
var visible_gems:Array[OmniLight3D]=[]

func initialize(owner:Node3D,base:Vector2,approach:Vector2,royal:bool)->void:
	realm=owner
	anchor=Vector3(base.x,realm.height_at(base.x,base.y),base.y)
	facing=atan2(approach.x-base.x,approach.y-base.y)
	complex_root=Node3D.new()
	add_child(complex_root)
	complex_root.position=anchor;complex_root.rotation.y=facing
	wall=StaticBody3D.new();wall.collision_layer=3;wall.collision_mask=0;complex_root.add_child(wall)
	_material("wall",W+"gatehouse_AshMasonry.png",Color(.86,.86,.80) if royal else Color(.37,.33,.39))
	_material("trim",W+"gatehouse_CutLimestone.png",Color(.95,.90,.73) if royal else Color(.47,.36,.38))
	_material("roof",W+"cathedral_BlackSlate.png",Color(.55,.63,.78) if royal else Color(.22,.20,.27))
	_material("floor",W+"cobble_Cobble.png",Color(.86,.87,.81) if royal else Color(.43,.39,.44))
	_material("gold",W+"potion_shop_Copper.png",Color(.94,.73,.27) if royal else Color(.48,.24,.19))
	_material("cloth","",Color(.05,.15,.40) if royal else Color(.27,.025,.06))
	_material("glow","",Color(.92,.62,.26) if royal else Color(1,.08,.035))
	mats.glow.emission_enabled=true;mats.glow.emission=mats.glow.albedo_color;mats.glow.emission_energy_multiplier=2.5
	_material("glass","",Color(.18,.49,.87) if royal else Color(.64,.03,.12))
	mats.glass.emission_enabled=true;mats.glass.emission=mats.glass.albedo_color;mats.glass.emission_energy_multiplier=2.35

func _material(k:String,path:String,tint:Color)->void:
	var m:=StandardMaterial3D.new();m.albedo_color=tint;m.roughness=.86
	if ResourceLoader.exists(path):
		m.albedo_texture=load(path)
		m.uv1_triplanar=true;m.uv1_world_triplanar=true;m.uv1_scale=Vector3.ONE*.65
	mats[k]=m

func local_to_world(p:Vector3)->Vector3:
	return anchor+p.rotated(Vector3.UP,facing)

func grounded(x:float,z:float)->Vector3:
	var q:=local_to_world(Vector3(x,0,z));q.y=realm.height_at(q.x,q.z);return q

func _append(m:Mesh,key:String,t:Transform3D)->void:
	if not batches.has(key):
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(mats[key]);batches[key]=st
	batches[key].append_from(m,0,t)

func box(p:Vector3,dim:Vector3,key:String,physical:bool=false,rot:Vector3=Vector3.ZERO)->void:
	var m:=BoxMesh.new();m.size=dim
	_append(m,key,Transform3D(Basis.from_euler(rot),p))
	if physical:collider(p,dim,rot)

func collider(p:Vector3,dim:Vector3,rot:Vector3=Vector3.ZERO)->void:
	var s:=BoxShape3D.new();s.size=dim
	var c:=CollisionShape3D.new();c.shape=s;c.position=p;c.rotation=rot;wall.add_child(c)

func cylinder(p:Vector3,r0:float,r1:float,h:float,key:String,seg:int=10)->void:
	var m:=CylinderMesh.new();m.top_radius=r0;m.bottom_radius=r1;m.height=h;m.radial_segments=seg;m.rings=1
	_append(m,key,Transform3D(Basis.IDENTITY,p))

func beam(a:Vector3,b:Vector3,thick:float,depth:float,key:String)->void:
	var d:=b-a;var m:=BoxMesh.new();m.size=Vector3(thick,depth,d.length())
	_append(m,key,Transform3D(Basis.looking_at(d.normalized(),Vector3.UP if absf(d.normalized().y)<.99 else Vector3.FORWARD),(a+b)*.5))

func model(n:String,p:Vector3,s:Vector3=Vector3.ONE,yaw:float=0)->Node3D:
	var scene:PackedScene=load(W+n+".glb")
	var obj:Node3D=scene.instantiate();complex_root.add_child(obj)
	obj.position=p;obj.scale=s;obj.rotation.y=yaw
	return obj

func gate(z:float,s:float=1.0)->void:
	model("gatehouse",Vector3(0,0,z),Vector3(s,s*1.45,s))
	for side in [-1.0,1.0]:
		var q:=Vector3(side*4.35*s,17.0*s,z)
		cylinder(q,.95*s,1.28*s,4.3*s,"wall",10)
		cylinder(q+Vector3.UP*4.7*s,.018*s,1.22*s,5.4*s,"roof",10)
		box(q+Vector3(0,-.2,1.10*s),Vector3(.43*s,1.65*s,.09),"glass")
	arch(2.9*s,10.2*s,15.3*s,z+2.06*s,"trim")
	for side in [-1.0,1.0]:
		collider(Vector3(side*4.35*s,s*5.5,z),Vector3(2.9,11.0,2.8)*s)
	collider(Vector3(0,12.10*s,z),Vector3(5.4,2.9,2.5)*s)

func curtain(a:Vector2,b:Vector2,h:float=5.8)->void:
	var l:=a.distance_to(b);var t:Vector2=(b-a).normalized();var yaw:=atan2(t.x,t.y)
	var p:=a.lerp(b,.5)
	box(Vector3(p.x,h*.5,p.y),Vector3(1.05,h,l),"wall",true,Vector3(0,yaw,0))
	box(Vector3(p.x,h+.12,p.y),Vector3(1.37,.25,l+.06),"trim",false,Vector3(0,yaw,0))
	for i in range(ceili(l/1.7)):
		var q:=a.lerp(b,(float(i)+.5)/ceilf(l/1.7))
		box(Vector3(q.x,h+.54,q.y),Vector3(1.13,.64,.83),"wall",false,Vector3(0,yaw,0))
		box(Vector3(q.x,h+.89,q.y),Vector3(1.27,.14,.96),"trim",false,Vector3(0,yaw,0))

func tower(x:float,z:float,s:float)->void:
	# A genuine colossal Gothic silhouette built in shared stone/trim/roof batches.
	var h:float=19.8*s
	var r:float=2.28*s
	var center:=Vector3(x,0,z)
	cylinder(center+Vector3.UP*.48*s,r*1.14,r*1.20,.96*s,"trim",12)
	cylinder(center+Vector3.UP*(h*.5),r*.86,r,h,"wall",12)
	for band in [2.0,6.1,11.2,16.3,19.8]:
		cylinder(center+Vector3.UP*float(band)*s,r*1.03,r*1.01,.35*s,"trim",12)
	for i in range(6):
		var angle:float=TAU*float(i)/6.0
		var out:=Vector3(sin(angle),0,cos(angle));var p:=center+out*(r*.94)
		for level in [5.1,10.2,15.3]:
			var yy:float=float(level)*s
			box(p+Vector3.UP*yy,Vector3(.78*s,2.16*s,.075*s),"glass",false,Vector3(0,angle,0))
			# Gilded stone mullions and pointed lancet crowns.
			var u:=Vector3(cos(angle),0,-sin(angle))*.46*s
			var rim:=p+out*.075*s
			beam(rim-u+Vector3.UP*(yy+1.03*s),rim+Vector3.UP*(yy+1.88*s),.16*s,.22*s,"trim")
			beam(rim+u+Vector3.UP*(yy+1.03*s),rim+Vector3.UP*(yy+1.88*s),.16*s,.22*s,"trim")
			beam(rim-u+Vector3.UP*(yy-1.08*s),rim-u+Vector3.UP*(yy+1.03*s),.13*s,.2*s,"trim")
			beam(rim+u+Vector3.UP*(yy-1.08*s),rim+u+Vector3.UP*(yy+1.03*s),.13*s,.2*s,"trim")
			beam(rim+Vector3.UP*(yy-1.08*s),rim+Vector3.UP*(yy+1.40*s),.085*s,.1*s,"gold")
		var buttress:=center+out*r
		beam(buttress+out*.28*s+Vector3.UP*.5*s,buttress+Vector3.UP*8.0*s,.44*s,.62*s,"trim")
	cylinder(center+Vector3.UP*(h+.42*s),r*1.22,r*.94,.84*s,"trim",12)
	cylinder(center+Vector3.UP*(h+2.0*s),r*.90,r*1.18,2.8*s,"wall",12)
	for i in range(12):
		var a:float=TAU*i/12
		var out:=Vector3(sin(a),0,cos(a))
		cylinder(center+out*r*.97+Vector3.UP*(h+3.65*s),.035*s,.26*s,1.75*s,"roof",6)
	cylinder(center+Vector3.UP*(h+8.0*s),.12*s,r*1.13,12.0*s,"roof",12)
	cylinder(center+Vector3.UP*(h+14.4*s),.018*s,.15*s,1.3*s,"gold",8)
	collider(center+Vector3.UP*(h*.5),Vector3(r*1.38,h,r*1.38))

func lamp(p:Vector3,royal:bool)->void:
	cylinder(p+Vector3.UP*.78,.16,.23,1.56,"gold",8)
	cylinder(p+Vector3.UP*1.51,.30,.19,.15,"trim",10)
	GemLamp.decorate(complex_root,p+Vector3.UP*1.95,.76,absi(int(p.x+p.z)),not royal)
	cylinder(p+Vector3.UP*2.43,.012,.34,.38,"gold",10)
	var l:=OmniLight3D.new();l.position=p+Vector3.UP*1.95;l.light_color=Color(.58,.2,1)
	l.light_energy=2.6;l.omni_range=8.5;l.shadow_enabled=false;l.set_meta("astral_lamp",not royal);complex_root.add_child(l);l.visible=false;lamps.append(l)

func paving(x:float,z:float,width:float,length:float)->void:
	# Measured ground-floor triangulation, no new step/teleport.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(mats.floor)
	var nx:=ceili(width);var nz:=ceili(length)
	for i in range(nx):
		for j in range(nz):
			var x0:=x-width*.5+width*float(i)/nx;var x1:=x-width*.5+width*float(i+1)/nx
			var z0:=z-length*.5+length*float(j)/nz;var z1:=z-length*.5+length*float(j+1)/nz
			for v in [Vector2(x0,z0),Vector2(x0,z1),Vector2(x1,z1),Vector2(x0,z0),Vector2(x1,z1),Vector2(x1,z0)]:
				var world:=grounded(v.x,v.y)
				st.set_uv(v*.26);st.add_vertex(Vector3(v.x,world.y-anchor.y+.045,v.y))
	st.generate_normals()
	var m:=MeshInstance3D.new();m.mesh=st.commit();complex_root.add_child(m)

func title_sign(title:String,p:Vector3)->void:
	var l:=Label3D.new();l.text=title;l.position=p;l.font_size=46;l.pixel_size=.012;l.modulate=Color(1,.8,.45);l.outline_size=7;complex_root.add_child(l)

func seal(z:float,r:float)->void:
	for i in range(48):
		var a:=float(i)*TAU/48;var b:=float(i+1)*TAU/48
		beam(Vector3(r*cos(a),.08,z+r*sin(a)),Vector3(r*cos(b),.08,z+r*sin(b)),.09,.06,"gold")
		beam(Vector3((r-.48)*cos(a),.08,z+(r-.48)*sin(a)),Vector3((r-.48)*cos(b),.08,z+(r-.48)*sin(b)),.042,.04,"glow")

func arch(xr:float,spring:float,peak:float,z:float,key:String)->void:
	for j in range(24):
		var a:=lerpf(-xr,xr,float(j)/24);var b:=lerpf(-xr,xr,float(j+1)/24)
		var y1:=spring+(peak-spring)*sqrt(maxf(0,1-pow(absf(a/xr),1.4)))
		var y2:=spring+(peak-spring)*sqrt(maxf(0,1-pow(absf(b/xr),1.4)))
		beam(Vector3(a,y1,z),Vector3(b,y2,z),.37,.44,key)

func finish()->void:
	for k in batches:
		var m:=MeshInstance3D.new();m.mesh=batches[k].commit();complex_root.add_child(m)
	batches.clear()
	set_process(true)

func _process(dt:float)->void:
	clock+=dt
	var c:=get_viewport().get_camera_3d()
	if not c:return
	complex_root.visible=c.global_position.distance_to(anchor)<380
	lamp_clock+=dt
	if lamp_clock>=.15:
		lamp_clock=0.0
		var candidates:Array[Dictionary]=[]
		for i in range(lamps.size()):
			var ds:float=lamps[i].global_position.distance_squared_to(c.global_position)
			if ds<18.0*18.0:candidates.append({"lamp":lamps[i],"ds":ds})
		candidates.sort_custom(func(a,b):return a.ds<b.ds)
		var cap:int=candidates.size()
		if OS.has_feature("mobile") or OS.has_feature("android"):
			if realm.quality=="low":cap=mini(2,cap)
			elif realm.quality=="medium":cap=mini(4,cap)
		visible_gems.clear()
		for i in range(cap):visible_gems.append(candidates[i].lamp)
		for l in lamps:
			if l.visible!=(l in visible_gems):l.visible=l in visible_gems
	for i in range(visible_gems.size()):
		var l:OmniLight3D=visible_gems[i]
		l.light_energy=2.5+.18*sin(clock*8+float(i))
		l.light_color=GemLamp.light_color(clock,float(i)*.57,bool(l.get_meta("astral_lamp",false)))
