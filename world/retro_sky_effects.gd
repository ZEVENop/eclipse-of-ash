extends Node3D
## World-space animated celestial objects: camera-relative at stellar distance.
## All visible geometry is real in-engine, with bounded, inexpensive meshes.
const SPIRAL_PATH="res://assets/sky/retro_spiral_v10.png"
const HOLE_PATH="res://assets/sky/retro_blackhole_v10.png"
const CLOCK_PATH="res://assets/sky/retro_clock_v10.png"
const ART_SHADER="""shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,fog_disabled;
uniform sampler2D illustration:source_color,filter_linear_mipmap;
uniform float brightness=1.0;
uniform float fade=1.0;
void fragment(){
 vec4 c=texture(illustration,UV);
 ALBEDO=c.rgb*brightness;
 ALPHA=c.a*fade;
}
"""
const STAR_SHADER="""shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,blend_add,fog_disabled;
varying float pulse;
void vertex(){
 pulse=.46+.54*pow(.5+.5*sin(TIME*(.6+INSTANCE_CUSTOM.g*1.4)+INSTANCE_CUSTOM.r*6.283),4.);
}
void fragment(){
 vec2 d=abs(UV-vec2(.5))*2.0;
 float r=length(d);
 float cross=exp(-d.x*25.)*exp(-d.y*4.)+exp(-d.y*25.)*exp(-d.x*4.);
 float core=exp(-r*r*20.);
 float halo=exp(-r*5.)*.24;
 ALBEDO=vec3(.52,.73,1.)*pulse*1.25;
 ALPHA=clamp((cross*.57+core+halo)*pulse,0.,1.);
}
"""
var phenomena:Array[Dictionary]=[]
var glitter:MultiMeshInstance3D
var elapsed:float=0.0
var _art_shader:Shader
func configure()->void:
	_art_shader=Shader.new()
	_art_shader.code=ART_SHADER
	_add_art("GrandSpiralGalaxy",SPIRAL_PATH,-.12,1.02,380.,405.,.058,1.16)
	_add_art("EasternSpiralGalaxy",SPIRAL_PATH,2.50,.72,385.,264.,-.079,.91)
	_add_art("InfernalBlackHole",HOLE_PATH,-1.69,.58,345.,222.,.15,1.30)
	_add_art("DistantBlackHole",HOLE_PATH,1.08,.98,412.,94.,-.105,1.08)
	_add_clock("LivingChronos",1.03,.45,308.,82.,-.056,true)
	_add_clock("BrokenWatchOfGloam",-2.30,.74,355.,57.,.087,false)
	_add_clock("WanderingHour",2.88,.44,347.,52.,-.071,false)
	_build_glitter()
	hide()

func _mount(label:String,az:float,alt:float,distance:float,spin:float)->Dictionary:
	var rig:=Node3D.new()
	rig.name=label
	add_child(rig)
	var part:=Node3D.new()
	part.name="RotatingCelestial"
	rig.add_child(part)
	var direction:=Vector3(sin(az)*cos(alt),sin(alt),-cos(az)*cos(alt))
	var entry:Dictionary={"root":rig,"pivot":part,"offset":direction*distance,"spin":spin,"phase":az*1.31}
	phenomena.append(entry)
	return entry

func _quad(parent:Node3D,tex_path:String,size:float,brightness:float)->MeshInstance3D:
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE*size
	var mesh:=MeshInstance3D.new()
	mesh.mesh=quad
	mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=ShaderMaterial.new()
	mat.shader=_art_shader
	mat.set_shader_parameter("illustration",load(tex_path))
	mat.set_shader_parameter("brightness",brightness)
	mesh.material_override=mat
	parent.add_child(mesh)
	return mesh

func _add_art(label:String,tex:String,az:float,alt:float,distance:float,size:float,spin:float,brightness:float)->void:
	var entry:=_mount(label,az,alt,distance,spin)
	var part:Node3D=entry.pivot
	_quad(part,tex,size,brightness)

func _add_clock(label:String,az:float,alt:float,distance:float,size:float,spin:float,face:bool)->void:
	var entry:=_mount(label,az,alt,distance,spin)
	var part:Node3D=entry.pivot
	var ring:=_quad(part,CLOCK_PATH,size,.96)
	ring.position.z=size*.02
	if face:
		# Only one close high-detail face; the small clocks reuse lightweight
		# medallions rather than duplicate dozens of sculpted surfaces.
		var model:Node3D=load("res://assets/cosmic/moon.glb").instantiate()
		part.add_child(model)
		model.scale=Vector3.ONE*size*.135
		for m in model.find_children("*","MeshInstance3D",true,false):
			m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if not m.mesh:continue
			for i in range(m.mesh.get_surface_count()):
				var material:Material=m.get_active_material(i)
				if material is StandardMaterial3D:
					var mat:=material.duplicate() as StandardMaterial3D
					mat.disable_fog=true
					m.set_surface_override_material(i,mat)
		entry["face"]=model
		var mouth:Node3D=model.find_child("MouthPivot",true,false)
		if mouth:entry["mouth"]=mouth;entry["mouth_rest"]=mouth.scale
		var eyes:Array[Node3D]=[]
		for tag in ["EyeLeft","EyeRight"]:
			var eye:Node3D=model.find_child(tag,true,false)
			if eye:eyes.append(eye)
		entry["eyes"]=eyes
	else:
		# Smaller luminous clock centers, deliberately separate from lunar faces.
		var center:=MeshInstance3D.new()
		var disk:=SphereMesh.new();disk.radius=size*.185;disk.height=size*.055
		center.mesh=disk;center.rotation.x=PI*.5
		var mat:=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color=Color(.14,.12,.23)
		center.material_override=mat
		center.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.add_child(center)
	var hand:=Node3D.new();hand.name="TurningHands";part.add_child(hand)
	hand.position.z=size*.335
	_make_hand(hand,Vector3(0,size*.11,0),Vector3(size*.014,size*.22,size*.008),Color(.72,.37,.065))
	_make_hand(hand,Vector3(-size*.068,0,.01),Vector3(size*.15,size*.013,size*.008),Color(.94,.69,.19))
	entry["hands"]=hand

func _make_hand(parent:Node3D,at:Vector3,dimensions:Vector3,col:Color)->void:
	var m:=MeshInstance3D.new()
	var box:=BoxMesh.new();box.size=dimensions;m.mesh=box
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=col
	m.material_override=mat;m.position=at
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)

func _build_glitter()->void:
	glitter=MultiMeshInstance3D.new()
	glitter.name="TwinklingStarField"
	glitter.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_custom_data=true
	var q:=QuadMesh.new();q.size=Vector2.ONE
	var shader:=Shader.new();shader.code=STAR_SHADER
	var mat:=ShaderMaterial.new();mat.shader=shader
	q.material=mat;mm.mesh=q
	mm.instance_count=144
	var rng:=RandomNumberGenerator.new();rng.seed=9258
	for i in range(mm.instance_count):
		var az:=rng.randf_range(-PI,PI)
		var al:=rng.randf_range(-.035,1.41)
		var direction:=Vector3(sin(az)*cos(al),sin(al),-cos(az)*cos(al))
		var p:=direction*459.0
		var basis:=Basis.looking_at(-direction,Vector3.UP,true).scaled(Vector3.ONE*rng.randf_range(3.,8.5))
		mm.set_instance_transform(i,Transform3D(basis,p))
		mm.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),0.,1.))
	glitter.multimesh=mm
	add_child(glitter)

func tick(dt:float,camera:Vector3,night:bool)->void:
	elapsed+=dt
	visible=night
	if not night:return
	global_position=camera
	for entry in phenomena:
		var rig:Node3D=entry.root
		rig.global_position=camera+entry.offset
		rig.look_at(camera,Vector3.UP,true)
		var part:Node3D=entry.pivot
		part.rotation.z=elapsed*float(entry.spin)+float(entry.phase)
		if entry.has("hands"):entry.hands.rotation.z=-elapsed*.22
		if entry.has("mouth"):entry.mouth.scale=entry.mouth_rest*Vector3(1.0,.94+.12*sin(elapsed*1.5),1.0)
		if entry.has("eyes"):
			var closure:=pow(maxf(0.,sin(elapsed*.81+1.4)),32.)
			for eye in entry.eyes:eye.scale.y=maxf(.06,1.-.94*closure)
