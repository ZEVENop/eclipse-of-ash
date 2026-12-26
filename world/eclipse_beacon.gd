extends Node3D
## Physical carved octagonal stone altar with ember bed, sculpted flames and restrained beam.
var lamp:OmniLight3D
var flame_nodes:Array[MeshInstance3D]=[]
var lit:=false
var clock:=0.0
var static_batches:Array[Dictionary]=[]

func build(at:Vector3)->void:
	position=at
	var stone:=StandardMaterial3D.new()
	stone.albedo_color=Color(.30,.29,.33)
	stone.roughness=.92
	if ResourceLoader.exists("res://assets/sky/rock.jpg"):
		stone.albedo_texture=load("res://assets/sky/rock.jpg")
	var bevel:=stone.duplicate() as StandardMaterial3D
	bevel.albedo_color=Color(.48,.44,.36)
	var iron:=StandardMaterial3D.new()
	iron.albedo_color=Color(.15,.12,.105)
	iron.metallic=.65
	iron.roughness=.73
	var ember:=StandardMaterial3D.new()
	ember.albedo_color=Color(.78,.22,.06)
	ember.emission_enabled=true
	ember.emission=Color(1.0,.22,.035)
	ember.emission_energy_multiplier=1.5
	# Broad worn pedestal, carved octagonal shaft and recessed brazier bowl.
	_cylinder(.70,.78,.20,.10,stone,8)
	_cylinder(.63,.70,.16,.28,bevel,8)
	_cylinder(.48,.56,.70,.71,stone,8)
	_cylinder(.58,.48,.13,1.12,bevel,8)
	_cylinder(.74,.53,.38,1.32,stone,8)
	_cylinder(.76,.72,.10,1.54,bevel,8)
	_cylinder(.55,.50,.055,1.59,iron,12)
	# Individual bands and carved inset runes, not a floating ring.
	for i in range(8):
		var a:=TAU*i/8.0
		var p:=Vector3(sin(a)*.48,.73,cos(a)*.48)
		var n:=_box(Vector3(.22,.38,.06),p,iron)
		n.rotation.y=a
		for j in range(2):
			var rune:=_box(Vector3(.035,.22,.027),p+Vector3(sin(a),0,cos(a))*.04,bevel)
			rune.rotation=Vector3(0,a,.55 if j==0 else -.55)
	for i in range(11):
		var a:=TAU*i/11.0
		var s:=.06+float(i%3)*.045
		var n:=_box(Vector3(s,s,s),Vector3(sin(a)*.31,1.64+float(i%2)*.035,cos(a)*.31),ember)
		n.rotation.y=a+.3
	# A few volumetric flame tongues taper to irregular peaks and flicker.
	for i in range(5):
		var a:=i*2.39996
		var offset:=Vector3(sin(a)*.22,1.76,cos(a)*.22)
		var fm:=StandardMaterial3D.new()
		fm.albedo_color=Color(1.0,.47 if i%2==0 else .21,.055,.82)
		fm.emission_enabled=true
		fm.emission=Color(1.0,.29 if i%2==0 else .10,.025)
		fm.emission_energy_multiplier=1.8
		fm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		var mesh:=CylinderMesh.new()
		mesh.top_radius=0.015
		mesh.bottom_radius=.13 + .045*float(i%2)
		mesh.height=.56+.21*float(i%3)
		mesh.radial_segments=5
		var f:=MeshInstance3D.new()
		f.mesh=mesh
		f.material_override=fm
		add_child(f)
		f.position=offset+Vector3.UP*mesh.height*.3
		f.rotation.z=sin(a)*.15
		f.rotation.x=cos(a)*.15
		flame_nodes.append(f)
	# Soft hint beam, narrow and translucent. No torus geometry.
	var beam:=MeshInstance3D.new()
	var bm:=CylinderMesh.new()
	bm.top_radius=.045
	bm.bottom_radius=.14
	bm.height=2.4
	bm.radial_segments=10
	beam.mesh=bm
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color(1.0,.63,.22,.13)
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.material_override=mat
	add_child(beam)
	beam.position.y=2.85
	lamp=OmniLight3D.new()
	lamp.light_color=Color(1,.45,.16)
	lamp.light_energy=1.5
	lamp.omni_range=5.0
	lamp.shadow_enabled=false
	add_child(lamp)
	lamp.position.y=1.85
	var particles:=GPUParticles3D.new()
	particles.amount=20
	particles.lifetime=1.5
	particles.local_coords=true
	var pm:=ParticleProcessMaterial.new()
	pm.direction=Vector3.UP
	pm.spread=25
	pm.initial_velocity_min=.3
	pm.initial_velocity_max=1.0
	pm.gravity=Vector3(.13,.25,0)
	pm.scale_min=.5
	pm.scale_max=1.2
	particles.process_material=pm
	var spark:=SphereMesh.new()
	spark.radius=.018
	spark.height=.036
	spark.radial_segments=5
	spark.rings=2
	spark.material=ember
	particles.draw_pass_1=spark
	add_child(particles)
	particles.position.y=1.62
	var body:=StaticBody3D.new()
	body.name="SolidCarvedBeacon"
	body.collision_layer=3
	body.collision_mask=0
	var shape:=CollisionShape3D.new()
	var box:=CylinderShape3D.new()
	box.radius=.70
	box.height=1.58
	shape.shape=box
	body.add_child(shape)
	add_child(body)
	shape.position.y=.79
	var label:=Label3D.new()
	label.text="ECLIPSE BEACON"
	label.pixel_size=.003
	label.font_size=42
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)
	label.position.y=2.48
	static_batches=preload("res://world/static_landmark_batches_v72.gd").build(self,"CarvedBeaconStonework")

func _cylinder(top:float,bottom:float,height:float,y:float,mat:Material,sides:int)->MeshInstance3D:
	var cyl:=CylinderMesh.new()
	cyl.top_radius=top
	cyl.bottom_radius=bottom
	cyl.height=height
	cyl.radial_segments=sides
	var n:=MeshInstance3D.new()
	n.mesh=cyl
	n.material_override=mat
	add_child(n)
	n.position.y=y
	return n

func _box(dim:Vector3,at:Vector3,mat:Material)->MeshInstance3D:
	var box:=BoxMesh.new()
	box.size=dim
	var n:=MeshInstance3D.new()
	n.mesh=box
	n.material_override=mat
	add_child(n)
	n.position=at
	return n

func _process(dt:float)->void:
	clock+=dt
	for i in range(flame_nodes.size()):
		var f:=flame_nodes[i]
		f.scale.y=(.78+.22*sin(clock*7.3+i*1.9))*(1.13 if lit else 1.0)
		f.rotation.z=sin(clock*4.3+i)*.18
	if is_instance_valid(lamp):lamp.light_energy=(1.8 if lit else 1.35)+.22*sin(clock*9.1)
