extends Node3D
## World-space campfire. Separate stones, charred logs and iron sword create an
## unmistakable checkpoint without debug circles or teleport interaction.
var flame_nodes:Array[MeshInstance3D]=[]
var firelight:OmniLight3D
var clock:=0.0
var static_batches:Array[Dictionary]=[]
var sparks:GPUParticles3D
var seats:Array[Vector3]=[]
var seat_claims:Dictionary={}
const SEAT_RADIUS:=2.12
const FLAME_SHADER="""shader_type spatial;
render_mode unshaded,cull_disabled,blend_mix,depth_draw_never;
uniform float seed=0.0;
float hash(vec2 a){return fract(sin(dot(a,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);}
void fragment(){
 float h=1.0-UV.y;
 float flicker=noise2(vec2(UV.x*8.0+seed,h*4.0-TIME*2.7))+0.45*noise2(vec2(UV.x*18.0-seed,h*8.0-TIME*5.0));
 float heat=smoothstep(0.25,0.95,flicker);
 vec3 red=vec3(0.76,0.06,0.008);
 vec3 amber=vec3(1.0,0.39,0.016);
 vec3 gold=vec3(1.0,0.89,0.34);
 vec3 clr=mix(red,amber,heat);
 clr=mix(clr,gold,max(0.0,heat-h*.62)*0.8);
 ALBEDO=clr;EMISSION=clr*0.72;
 ALPHA=clamp((flicker-0.19)*1.4,0.12,0.94)*(1.0-smoothstep(0.62,1.0,h));
}
"""
# Crossed, feathered flame ribbons: the original seven existing draw
# submissions, no screen-space textures, and two procedural noise reads.
# Unlike a uniformly glowing cone, the silhouette dissolves into air.
const LIVING_FLAME_SHADER="""shader_type spatial;
render_mode unshaded,cull_disabled,blend_mix,depth_draw_never;
uniform float seed=0.0;
float hash(vec2 a){return fract(sin(dot(a,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);}
void fragment(){
 float h=1.0-UV.y;
 float n=noise2(vec2(UV.x*6.0+seed,h*4.8-TIME*3.0));
 float m=noise2(vec2(UV.x*13.0-seed,h*9.2-TIME*5.2));
 float sway=(n-.5)*.19*h+sin(TIME*2.0+seed+h*6.0)*.065*h;
 float width=(.43-.37*pow(h,.78))*(.72+.35*n);
 float edge=abs(UV.x-.5-sway);
 float silhouette=1.0-smoothstep(width*.60,width,edge);
 float broken_tip=1.0-smoothstep(.64,.99,h+(n-.5)*.24);
 float body=silhouette*broken_tip*smoothstep(0.,.10,h);
 float energy=smoothstep(.22,.78,n*.68+m*.32);
 float heat=(1.0-smoothstep(.0,.46,h))*0.62+(1.0-smoothstep(width*.18,width*.72,edge))*.38;
 vec3 ember=vec3(.97,.075,.007);
 vec3 orange=vec3(1.0,.36,.025);
 vec3 gold=vec3(1.0,.81,.26);
 vec3 pale=vec3(1.0,.96,.66);
 vec3 clr=mix(ember,orange,energy);
 clr=mix(clr,gold,clamp(heat,0.,1.));
 clr=mix(clr,pale,smoothstep(.66,1.0,heat)*energy*.62);
 ALBEDO=clr;EMISSION=clr*.42;
 ALPHA=body*(.50+.43*energy);
}
"""
var flame_profiles:Array[Dictionary]=[]
var living_flame_enabled:=true

func _ribbon_mesh(width:float,height:float)->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for angle:float in [0.,PI*.5]:
		var axis:=Vector3(cos(angle),0.,sin(angle))*width*.5
		var floor:=Vector3.DOWN*height*.5
		var roof:=Vector3.UP*height*.5
		var points:Array[Vector3]=[floor-axis,floor+axis,roof+axis,roof-axis]
		var tex:Array[Vector2]=[Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)]
		for i:int in [0,1,2,0,2,3]:
			st.set_uv(tex[i]);st.add_vertex(points[i])
	st.generate_normals()
	return st.commit()

func set_living_flame(enabled:bool)->void:
	living_flame_enabled=enabled
	for rec:Dictionary in flame_profiles:
		var node:MeshInstance3D=rec.node
		node.mesh=rec.ribbon if enabled else rec.cone
		node.material_override=rec.living if enabled else rec.original

func build(at:Vector3,title:String,realm:Node3D=null)->void:
	position=at
	var rocks:=StandardMaterial3D.new()
	rocks.albedo_color=Color(.38,.35,.31)
	rocks.roughness=.95
	if ResourceLoader.exists("res://assets/sky/rock.jpg"):rocks.albedo_texture=load("res://assets/sky/rock.jpg")
	var wood:=StandardMaterial3D.new()
	wood.albedo_color=Color(.48,.34,.23)
	wood.albedo_texture=preload("res://assets/world/forest_bark_v31.jpg")
	wood.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	wood.roughness=.94
	# Reuse the exact licensed forest bark rather than smooth brown
	# toy cylinders. The stacked fuel is charred, the seats remain timber.
	var charred:StandardMaterial3D=wood.duplicate()
	charred.albedo_color=Color(.16,.12,.095)
	charred.roughness=.97
	var iron:=StandardMaterial3D.new()
	iron.albedo_color=Color(.28,.31,.35)
	iron.metallic=.83
	iron.roughness=.63
	# A ring of naturally weathered, low logs and stone seats. Seat tops are
	# close to the earth to suit the existing animated ground-rest clip.
	# Match each seat to actual terrain rather than assume a perfectly flat ring.
	var bark_end:=StandardMaterial3D.new();bark_end.albedo_color=Color(.43,.30,.19);bark_end.roughness=.94
	for i in range(8):
		var angle:=TAU*float(i)/8.0
		var radial:=Vector3(cos(angle),0,sin(angle))
		var local:=radial*SEAT_RADIUS
		var world:=at+local
		if is_instance_valid(realm):
			if not realm.legal_position(world):continue
			world.y=realm.height_at(world.x,world.z)
			if absf(world.y-at.y)>.65:continue
			local.y=world.y-at.y
		seats.append(world)
		if i%3==1:
			var seat_rock:=SphereMesh.new();seat_rock.radius=.5;seat_rock.height=.33;seat_rock.radial_segments=8;seat_rock.rings=4
			var stone:=_mesh(seat_rock,rocks,local+radial*.11+Vector3.UP*.015)
			stone.scale=Vector3(1.08,.68,.75);stone.rotation.y=-angle
		else:
			var seat_log:=CylinderMesh.new();seat_log.height=1.08;seat_log.top_radius=.15;seat_log.bottom_radius=.19;seat_log.radial_segments=8;seat_log.rings=1
			var fallen:=_mesh(seat_log,wood,local+radial*.13+Vector3.DOWN*.065)
			fallen.rotation=Vector3(0,-angle,0);fallen.rotate_object_local(Vector3.RIGHT,PI*.5)
			for end in [-1.0,1.0]:
				var cap:=CylinderMesh.new();cap.height=.012;cap.top_radius=.137;cap.bottom_radius=.137;cap.radial_segments=8
				var cut:=_mesh(cap,bark_end,Vector3.ZERO)
				cut.transform=fallen.transform*Transform3D(Basis.IDENTITY,Vector3(0,end*.547,0))
	for i in range(10):
		var a:=TAU*i/10
		var rock:=SphereMesh.new()
		rock.radius=.18+float(i%3)*.025
		rock.height=.28
		rock.radial_segments=7
		rock.rings=4
		var r:=_mesh(rock,rocks,Vector3(cos(a)*.65,.12,sin(a)*.65))
		r.scale=Vector3(1.05,.85,1.16)
		r.rotation.y=a+.4
	for i in range(5):
		var a:=TAU*i/5.0
		var log:=CylinderMesh.new()
		log.top_radius=.105
		log.bottom_radius=.13
		log.height=.91
		log.radial_segments=8
		var r:=_mesh(log,charred,Vector3(0,.16+float(i%2)*.12,0))
		r.rotation=Vector3(PI/2,a,.07)
	var fire_shader:=Shader.new()
	fire_shader.code=FLAME_SHADER
	var living_shader:=Shader.new()
	living_shader.code=LIVING_FLAME_SHADER
	for i in range(7):
		var a:=float(i)*2.4
		var g:=CylinderMesh.new()
		g.top_radius=.004
		g.bottom_radius=.13
		g.height=.48+.15*float(i%3)
		g.radial_segments=6
		var m:=ShaderMaterial.new()
		m.shader=fire_shader
		m.set_shader_parameter("seed",float(i)*2.72)
		var f:=_mesh(g,m,Vector3(cos(a)*.2,.44+g.height*.24,sin(a)*.2))
		flame_nodes.append(f)
		var living:=ShaderMaterial.new();living.shader=living_shader
		living.set_shader_parameter("seed",float(i)*2.72)
		var ribbon:=_ribbon_mesh(.36+.035*float(i%3),g.height*1.12)
		flame_profiles.append({"node":f,"cone":g,"original":m,"ribbon":ribbon,"living":living})
	set_living_flame(true)
	var blade:=BoxMesh.new()
	blade.size=Vector3(.10,1.03,.04)
	var sword:=_mesh(blade,iron,Vector3(.10,.83,.04))
	sword.rotation.z=-.15
	var cross:=BoxMesh.new()
	cross.size=Vector3(.34,.05,.07)
	_mesh(cross,iron,Vector3(.16,1.34,.04)).rotation.z=-.15
	var grip:=BoxMesh.new()
	grip.size=Vector3(.07,.23,.06)
	_mesh(grip,wood,Vector3(.20,1.46,.04)).rotation.z=-.15
	firelight=OmniLight3D.new()
	firelight.light_color=Color(1.0,.49,.19)
	firelight.light_energy=2.1
	firelight.omni_range=7.5
	firelight.shadow_enabled=false
	firelight.position=Vector3(0,.65,0)
	add_child(firelight)
	var spark:=GPUParticles3D.new()
	spark.amount=32
	spark.lifetime=1.6
	var pm:=ParticleProcessMaterial.new()
	pm.direction=Vector3.UP
	pm.spread=30
	pm.initial_velocity_min=.25
	pm.initial_velocity_max=1.3
	pm.gravity=Vector3(.17,.2,0)
	spark.process_material=pm
	var g:=SphereMesh.new()
	g.radius=.019
	g.height=.038
	g.radial_segments=5
	g.rings=2
	var em:=StandardMaterial3D.new()
	em.albedo_color=Color(1,.45,.03)
	em.emission_enabled=true
	em.emission=Color(1,.3,.04)
	em.emission_energy_multiplier=2.0
	g.material=em
	spark.draw_pass_1=g
	add_child(spark)
	spark.position.y=.35
	sparks=spark
	var body:=StaticBody3D.new()
	body.collision_layer=3
	body.collision_mask=0
	var collision:=CollisionShape3D.new()
	var cyl:=CylinderShape3D.new()
	cyl.height=.65
	cyl.radius=.73
	collision.shape=cyl
	collision.position.y=.325
	body.add_child(collision)
	add_child(body)
	var tag:=Label3D.new()
	tag.text=title
	tag.font_size=34
	tag.pixel_size=.003
	tag.position.y=1.8
	tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	add_child(tag)
	static_batches=preload("res://world/static_landmark_batches_v72.gd").build(self,"BonfireSeatAndStonework")

func _mesh(g:Mesh,m:Material,p:Vector3)->MeshInstance3D:
	var n:=MeshInstance3D.new()
	n.mesh=g
	n.material_override=m
	add_child(n)
	n.position=p
	return n

func claim_hero_seat(near:Vector3)->Vector3:
	seat_claims.clear()
	return claim_seat("hero",near)

func claim_seat(who:String,near:Vector3)->Vector3:
	if seat_claims.has(who):return seats[int(seat_claims[who])]
	var best:=-1;var dist:=INF
	for i in range(seats.size()):
		if i in seat_claims.values():continue
		var d:=near.distance_squared_to(seats[i])
		if d<dist:best=i;dist=d
	if best<0:return Vector3.INF
	seat_claims[who]=best
	return seats[best]

func release_seat(who:String)->void:seat_claims.erase(who)
func _process(dt:float)->void:
	var cam:=get_viewport().get_camera_3d()
	if cam:
		var near:=global_position.distance_to(cam.global_position)<42.0
		if is_instance_valid(sparks):sparks.emitting=near
		if is_instance_valid(firelight):firelight.visible=near
		visible=near
		if not near:return
	clock+=dt
	for i in range(flame_nodes.size()):
		var f:=flame_nodes[i]
		f.scale.y=.82+.18*sin(clock*9.3+i)
		f.rotation.z=sin(clock*6.7+i)*.17
	if is_instance_valid(firelight):firelight.light_energy=1.85+.34*sin(clock*9.2)+.14*sin(clock*15.1)
