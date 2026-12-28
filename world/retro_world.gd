extends Node3D
## Authored 3D fantasy landmarks. Floating castles now have physical
## masonry courtyards and shell collision, even when reached from Creator flight.
var realm:Node3D
var moon_lake:Node3D
var floaters:Array[Dictionary]=[]
var lod_groups:Array[Dictionary]=[]
var clock:float=0.0
var tick_clock:float=0.0
var rng:=RandomNumberGenerator.new()
var stone:StandardMaterial3D
var slate:StandardMaterial3D
var castle_stone:StandardMaterial3D
var castle_slate:StandardMaterial3D
var castle_rock:ShaderMaterial
var castle_fill_materials:Array[StandardMaterial3D]=[]
var last_castle_night:float=-1.0
var glass:ShaderMaterial
var flower_mat:ShaderMaterial
var crystal:ShaderMaterial
var stone_lit:ShaderMaterial
var gold_trim:StandardMaterial3D
var spire_jewelry:StandardMaterial3D
const SpireArt=preload("res://world/spire_art_v39.gd")
var grass_mat:ShaderMaterial
var rock_mesh:ArrayMesh
var gem_script=preload("res://world/gem_lamp.gd")
const TRAVERSAL=preload("res://world/traversal_surfaces_v19.gd")
const VISUAL_BATCH=preload("res://world/visual_batch_v22.gd")
const CITADEL_STUDY=preload("res://world/citadel_study_v22.gd")
var masonry_batches:Array[Dictionary]=[]

func build(owner:Node3D)->void:
	realm=owner;name="LivingRetroFantasyLandmarks";rng.seed=9301995
	stone=_textured("res://assets/pbr/castle_brick_01_diff.jpg",Color(.56,.55,.57))
	_stone_detail(stone,true)
	slate=_textured("res://assets/world/cathedral_BlackSlate.png",Color(.39,.40,.45))
	rock_mesh=_rock_sculpt()
	_make_luminous_materials()
	_lake()
	_meadow(Vector2(-68,132),Vector2(49,38),true,1750,"MoonLakeFlowers")
	_meadow(Vector2(29,83),Vector2(15,14),false,380,"StarlitGlade")
	_meadow(Vector2(-27,127),Vector2(8.0,10.0),false,620,"NearShoreStarBlossoms")
	_meadow(Vector2(-43,98),Vector2(10.0,7.0),false,560,"SouthShoreStarBlossoms")
	_meadow(Vector2(-40,155),Vector2(10.0,8.0),false,560,"NorthShoreStarBlossoms")
	_lake_forest()
	_cursed_road()
	_mountain_eye()
	_float_castle(Vector3(-64,59,-59),1.00,0.11)
	_float_castle(Vector3(102,83,-126),1.25,2.1)
	_float_castle(Vector3(53,73,95),.82,3.7)
	_keep_spires()
	var sky_crew:=preload("res://world/sky_crew_v19.gd").new()
	add_child(sky_crew);sky_crew.build(self)
	set_process(true)

func map_pins()->Array:
	return [{"name":"Moon Lake · Emerald Waters","x":-18.0,"z":137.0,"poi":"lake"},{"name":"Moon Lake · Elder Tree Rest","x":-18.0,"z":137.0,"poi":"shrine"},{"name":"The Watching Mountain","x":-49.0,"z":-118.0,"poi":"mountain"}]

func _textured(path:String,color:Color)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=color;m.albedo_texture=load(path);m.roughness=.85;m.metallic_specular=.27
	m.uv1_triplanar=true;m.uv1_world_triplanar=true;m.uv1_scale=Vector3.ONE*.48
	return m

# Reuse already licensed local PBR maps. Desktop/High retain normals and
# roughness variation; Mobile Medium follows the existing quality switch.
func _stone_detail(m:StandardMaterial3D,world_projection:bool=false)->void:
	m.normal_texture=load("res://assets/pbr/castle_brick_01_nor_gl.jpg")
	m.normal_scale=.50
	m.roughness=.86
	m.metallic_specular=.27
	var rough:Texture2D=load("res://assets/pbr/castle_brick_01_rough.jpg")
	m.set_meta("v22_detail_roughness",rough)
	m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
	var high:bool=not is_instance_valid(realm) or realm.quality=="high"
	m.normal_enabled=high
	m.roughness_texture=rough if high else null
	if world_projection:
		m.uv1_triplanar=true;m.uv1_world_triplanar=true;m.uv1_scale=Vector3.ONE*.48
	if is_instance_valid(realm) and "surface_amendments" in realm:
		realm.surface_amendments["citadel_detail_"+str(m.get_instance_id())]=m

func _make_luminous_materials()->void:
	var s:=Shader.new();s.code="""shader_type spatial;
render_mode cull_disabled;
varying vec4 hue;
varying vec3 wp;
void vertex(){hue=COLOR; wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 float ripple=0.56+0.44*sin(TIME*2.8+wp.x*.21+wp.y*1.05);
 float filigree=pow(max(0.,sin(UV.x*25.1)*sin(UV.y*25.1)),3.);
 // The amber window contains a narrow leaded lattice and darker pane edges.
 float a=abs(sin((UV.x+UV.y)*9.42));
 float b=abs(sin((UV.x-UV.y)*9.42));
 float lead=min(a,b);
 float aa=max(.04,fwidth(lead));
 float pane=smoothstep(.07,.14+aa,lead);
 float variation=.76+.24*sin(UV.x*8.5+UV.y*10.2)*sin(UV.y*7.3);
 ALBEDO=mix(vec3(.035,.026,.019),hue.rgb*.48*variation,pane);
 EMISSION=hue.rgb*(.60+1.05*filigree+ripple*.35)*pane;
 ROUGHNESS=mix(.78,.34,pane); METALLIC=mix(.38,.15,pane);
}
"""
	glass=ShaderMaterial.new();glass.shader=s
	var f:=Shader.new();f.code="""shader_type spatial;
render_mode cull_disabled;
uniform float blossom_daylight=.35;
varying vec4 hue;
varying float wave;
void vertex(){hue=COLOR;wave=INSTANCE_CUSTOM.r*6.283; float weight=max(0.,VERTEX.y);VERTEX.x+=sin(TIME*1.7+wave)*.045*weight;VERTEX.z+=cos(TIME*1.25+wave)*.03*weight;}
void fragment(){
 if(UV.y<.06){ALBEDO=mix(vec3(.018,.12,.028),vec3(.052,.19,.035),blossom_daylight);EMISSION=vec3(.012,.027,.010)*(1.-blossom_daylight);ROUGHNESS=.95;}
 else{
 vec2 uv=abs(UV-vec2(.5));float dist=length(uv);
 float glitter=pow(max(0.,sin(TIME*3.0+wave*2.4)),14.0);
 float star=(exp(-uv.x*33.)*exp(-uv.y*6.)+exp(-uv.y*33.)*exp(-uv.x*6.))*glitter;
 float center=exp(-dist*12.);
 float petal=.45+.55*max(0.,1.-dist*1.9);
 vec3 natural=mix(hue.rgb*.77,vec3(.67,.61,.56),.53);
 vec3 edge=natural*petal;
 ALBEDO=mix(hue.rgb*.62*petal,mix(edge,vec3(.79,.59,.25),center*.68),blossom_daylight);
 float lunar=1.-blossom_daylight;
 EMISSION=(hue.rgb*(.12+center*.41+glitter*.09)+vec3(.57,.72,1.)*star*.20)*lunar;
 ROUGHNESS=.71;
 }

}
"""
	flower_mat=ShaderMaterial.new();flower_mat.shader=f
	var c:=Shader.new();c.code="""shader_type spatial;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 float v=sin(wp.x*4.4+wp.y*7.5+wp.z*2.9+sin(wp.z*1.9)*2.0-TIME*2.4);
 float crack=1.0-smoothstep(.025,.15,abs(v));
 float flow=.55+.45*sin(TIME*2.1-wp.z*.4);
 ALBEDO=vec3(.018,.025,.10)+vec3(.10,.15,.64)*crack;ROUGHNESS=.28;METALLIC=.5;
 EMISSION=vec3(.11,.32,1.)*crack*flow*1.3+vec3(.17,.05,.43)*flow*.1;
}
"""
	crystal=ShaderMaterial.new();crystal.shader=c
	var rs:=Shader.new();rs.code="""shader_type spatial;
render_mode cull_disabled;
uniform sampler2D stone_tex:source_color,repeat_enable,filter_linear_mipmap;
varying vec3 wp;
varying vec3 wn;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;wn=normalize(mat3(MODEL_MATRIX)*NORMAL);}
void fragment(){
 vec3 w=pow(abs(normalize(wn)),vec3(3.));w/=max(w.x+w.y+w.z,.001);
 vec3 t=texture(stone_tex,wp.yz*.28).rgb*w.x+texture(stone_tex,wp.xz*.28).rgb*w.y+texture(stone_tex,wp.xy*.28).rgb*w.z;
 vec3 granite=t*vec3(.46,.45,.49)+vec3(.020,.019,.023);
 float seam=1.-smoothstep(.016,.075,abs(sin(wp.x*.7+wp.z*.42+wp.y*.29+t.r*4.2)));
 ALBEDO=granite;EMISSION=granite*.23+vec3(.045,.047,.075)*seam*.13;ROUGHNESS=.84;SPECULAR=.29;
}
"""
	stone_lit=ShaderMaterial.new();stone_lit.shader=rs;stone_lit.set_shader_parameter("stone_tex",load("res://assets/sky/rock.jpg"))
	# Baked-style textured moonlight on the actual castle materials, zero
	# additional light nodes or draw calls. Daytime returns to regular PBR.
	castle_stone=stone.duplicate() as StandardMaterial3D
	castle_stone.resource_name="MoonlitHistoricMasonry52"
	castle_stone.albedo_color=Color(.73,.72,.75);_stone_detail(castle_stone,true)
	castle_slate=slate.duplicate() as StandardMaterial3D
	castle_slate.resource_name="MoonlitCobaltSlate52";castle_slate.albedo_color=Color(.49,.51,.63)
	_register_castle_fill(castle_stone,Color(.47,.56,.83),.48)
	_register_castle_fill(castle_slate,Color(.30,.43,.86),.38)
	castle_rock=ShaderMaterial.new();castle_rock.shader=preload("res://world/shaders/citadel_bedrock_v52.gdshader")
	castle_rock.set_shader_parameter("stone_tex",load("res://assets/sky/rock.jpg"))
	gold_trim=StandardMaterial3D.new();gold_trim.albedo_color=Color(.63,.37,.10);gold_trim.metallic=.64;gold_trim.roughness=.36;gold_trim.emission_enabled=true;gold_trim.emission=Color(.34,.10,.025);gold_trim.emission_energy_multiplier=.28
	spire_jewelry=StandardMaterial3D.new();spire_jewelry.resource_name="BurnishedSpireCornice39";spire_jewelry.albedo_color=Color(.82,.52,.16);spire_jewelry.metallic=.54;spire_jewelry.roughness=.43;spire_jewelry.emission_enabled=true;spire_jewelry.emission=Color(.72,.34,.075);spire_jewelry.emission_energy_multiplier=.48
	var grass:=Shader.new();grass.code="""shader_type spatial;
render_mode cull_disabled;
varying vec4 hue;
varying float wave;
void vertex(){hue=COLOR;wave=INSTANCE_CUSTOM.r*6.283;VERTEX.x+=sin(TIME*1.4+wave)*VERTEX.y*.19;}
void fragment(){ALBEDO=hue.rgb;EMISSION=hue.rgb*.28;ROUGHNESS=.92;}
"""
	grass_mat=ShaderMaterial.new();grass_mat.shader=grass

func _register_castle_fill(mat:StandardMaterial3D,tint:Color,energy:float)->void:
	mat.emission_enabled=true
	mat.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY
	mat.emission_texture=mat.albedo_texture
	mat.emission=tint;mat.emission_energy_multiplier=energy
	mat.set_meta("castle_night_energy52",energy)
	castle_fill_materials.append(mat)

func update_castle_lighting(night:float)->void:
	night=clampf(night,0.,1.)
	if absf(last_castle_night-night)<.025:return
	last_castle_night=night
	for mat in castle_fill_materials:
		mat.emission_energy_multiplier=float(mat.get_meta("castle_night_energy52"))*night
	if is_instance_valid(castle_rock):castle_rock.set_shader_parameter("night_fill",night)

func _rock_sculpt()->ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_smooth_group(0)
	var rings:Array=[]
	for j in range(11):
		var ring:Array[Vector3]=[]
		var y:float=lerpf(-1.10,1.10,float(j)/10.)
		var rad:float=maxf(.018,pow(maxf(0.,sin(PI*float(j)/10.0)),.82)*(1.10-.32*float(j)/10.0))
		for i in range(24):
			var a:float=float(i)*TAU/24.
			var rough:float=1.+.13*sin(float(i)*2.15+float(j)*1.54)+.10*cos(float(i)*3.44-float(j))
			ring.append(Vector3(rad*rough*cos(a)+.10*sin(j*.7),y,rad*rough*sin(a)))
		rings.append(ring)
	for j in range(10):
		for i in range(24):
			var k:int=(i+1)%24
			var verts:Array[Vector3]=[rings[j][i],rings[j+1][i],rings[j+1][k],rings[j][i],rings[j+1][k],rings[j][k]]
			for p in verts:
				st.set_uv(Vector2(p.x,p.z));st.add_vertex(p)
	st.index();st.generate_normals();return st.commit()

func _mesh_node(parent:Node3D,m:Mesh,mat:Material,p:Vector3,sc:Vector3=Vector3.ONE)->MeshInstance3D:
	var n:=MeshInstance3D.new();n.mesh=m;n.material_override=mat;n.position=p;n.scale=sc;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(n);return n

func _batch(parent:Node3D,m:Mesh,mat:Material,trans:Array[Transform3D],tag:String,colors:Array[Color]=[])->MultiMeshInstance3D:
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=not colors.is_empty();mm.use_custom_data=not colors.is_empty();mm.mesh=m;mm.instance_count=trans.size()
	for i in range(trans.size()):
		mm.set_instance_transform(i,trans[i])
		if not colors.is_empty():
			mm.set_instance_color(i,colors[i]);mm.set_instance_custom_data(i,Color(fposmod(i*.127,1),0,0,1))
	var n:=MultiMeshInstance3D.new();n.name=tag;n.multimesh=mm;n.material_override=mat;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(n);return n

func _lake()->void:
	moon_lake=preload("res://world/moon_lake_v13.gd").new()
	add_child(moon_lake)
	moon_lake.build(realm)

func _flower_mesh()->ArrayMesh:
	var t:=SurfaceTool.new();t.begin(Mesh.PRIMITIVE_TRIANGLES);t.set_smooth_group(0)
	# Organic five-petal cupped blossom with rounded edge loops and a center.
	for i in range(5):
		var a:float=TAU*float(i)/5.0
		var radial:=Vector3(cos(a),0,sin(a))
		var tangent:=Vector3(-sin(a),0,cos(a))
		var petal_center:=Vector3(0,.29,0)+radial*.115
		for j in range(10):
			var aa:float=TAU*j/10.;var bb:float=TAU*(j+1)/10.
			var edge_a:=petal_center+radial*cos(aa)*.12+tangent*sin(aa)*.071+Vector3.UP*(.012+.025*cos(aa))
			var edge_b:=petal_center+radial*cos(bb)*.12+tangent*sin(bb)*.071+Vector3.UP*(.012+.025*cos(bb))
			for pt in [petal_center+Vector3.UP*.035,edge_a,edge_b]:
				t.set_uv(Vector2(.5+pt.x*1.7,.5+pt.z*1.7));t.add_vertex(pt)
	# Dark green foliage below—not glowing sticks.
	for i in range(2):
		var q:=Vector3.RIGHT.rotated(Vector3.UP,PI*.5*i)*.012
		for pt in [-q,q,Vector3.UP*.31+q,-q,Vector3.UP*.31+q,Vector3.UP*.31-q]:
			t.set_uv(Vector2(.15,.02));t.add_vertex(pt)
	for side in [-1.,1.]:
		var b:=Vector3(side*.14,.12,-.025)
		for pt in [Vector3(0,.11,0),b+Vector3(0,.02,.06),b*1.2+Vector3.UP*.07,Vector3(0,.11,0),b*1.2+Vector3.UP*.07,b-Vector3(0,0,.06)]:
			t.set_uv(Vector2(.15,.02));t.add_vertex(pt)
	t.index();t.generate_normals();return t.commit()

func _grass_mesh()->ArrayMesh:
	var t:=SurfaceTool.new();t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in [0.,1.05,2.1,3.15]:
		var d:=Vector3(cos(a),0,sin(a));var n:=Vector3(-d.z,0,d.x)
		for p in [d*.025+n*.023,d*.025-n*.023,d*.11+Vector3.UP*.32,d*.05+n*.02,d*.11+Vector3.UP*.32,d*.05+Vector3.UP*.18+n*.023]:
			t.set_uv(Vector2(.5,p.y));t.add_vertex(p)
	t.generate_normals();return t.commit()

func _lake_forest()->void:
	# Thick star-lit grass, pines/gnarled woods behind the flowers.
	var grass:Array[Transform3D]=[];var gc:Array[Color]=[]
	for i in range(4600):
		var a:float=rng.randf_range(0,TAU);var rr:float=sqrt(rng.randf_range(.76,1.24))
		var x:float=-68.+cos(a)*49.*rr;var z:float=132.+sin(a)*38.*rr
		var y:float=realm.height_at(x,z)
		if y<-.1 or realm.lake_water_contains(x,z) or realm.terrain_fill._on_trail(x,z) or Vector2(x,z).distance_to(realm.MOON_LAKE_REST)<3.7:continue
		var f:float=rng.randf_range(.7,1.55)
		grass.append(Transform3D(Basis(Vector3.UP,a).scaled(Vector3.ONE*f),Vector3(x,y+.01,z)))
		gc.append([Color(.07,.29,.045),Color(.09,.34,.085),Color(.15,.31,.070)][i%3])
	var grassfield:=_batch(self,_grass_mesh(),grass_mat,grass,"MoonLakeLushGrass",gc)
	lod_groups.append({"node":grassfield,"where":Vector3(-68,0,132),"dist":150.})
	var trees:Array[Transform3D]=[]
	for i in range(31):
		var a:float=TAU*float(i)/31.0
		var p:=Vector2(-68,132)+Vector2(cos(a)*rng.randf_range(50,59),sin(a)*rng.randf_range(39,47))
		if realm.terrain_fill._on_trail(p.x,p.y) or absf(p.x-realm.path_x(p.y))<12.0 or realm.lake_water_contains(p.x,p.y) or p.distance_to(realm.MOON_LAKE_REST)<11.0:continue
		var f:float=rng.randf_range(.8,1.45);var y:float=realm.height_at(p.x,p.y)
		trees.append(Transform3D(Basis(Vector3.UP,a).scaled(Vector3(f,f*1.57,f)),Vector3(p.x,y,p.y)))
		realm.register_obstacle(Vector3(p.x,p.y,.65*f))
	if not trees.is_empty():
		var source:Array=realm.terrain_fill.tree_templates[0]
		var trunks:=_batch(self,source[0],realm.terrain_fill.bark_material,trees,"MoonLakeTallTrunks")
		var crowns:=_batch(self,source[1],realm.terrain_fill.tree_leaf_material,trees,"MoonLakeDarkCrowns")
		for n in [trunks,crowns]:lod_groups.append({"node":n,"where":Vector3(-68,0,132),"dist":205.})

func _meadow(center:Vector2,extent:Vector2,ring:bool,count:int,tag:String)->void:
	var trans:Array[Transform3D]=[];var colors:Array[Color]=[]
	for i in range(count):
		var a:float=rng.randf_range(0,TAU);var r:float=rng.randf_range(.74,1.0) if ring else sqrt(rng.randf())
		var p:=center+Vector2(cos(a)*extent.x,sin(a)*extent.y)*r
		var y:float=realm.height_at(p.x,p.y)
		if y<-.4 or realm.lake_water_contains(p.x,p.y):continue
		if realm.terrain_fill._on_trail(p.x,p.y) or p.distance_to(realm.MOON_LAKE_REST)<3.5:continue
		if absf(p.x-realm.path_x(p.y))<8.0:continue
		var scale:float=rng.randf_range(1.0,1.85)
		trans.append(Transform3D(Basis(Vector3.UP,a).scaled(Vector3.ONE*scale),Vector3(p.x,y+.02,p.y)))
		var palette:Array[Color]=[Color(.09,.30,1.),Color(.13,.55,1.),Color(.34,.16,1.),Color(.74,.11,1.),Color(1.,.12,.35),Color(.64,.86,1.)]
		colors.append(palette[i%palette.size()])
	var field:=_batch(self,_flower_mesh(),flower_mat,trans,tag,colors)
	lod_groups.append({"node":field,"where":Vector3(center.x,0,center.y),"dist":130.0})

func _eye_material()->ShaderMaterial:
	var s:=Shader.new()
	s.code="""shader_type spatial;
render_mode cull_disabled;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);}
void fragment(){
 vec2 p=(UV-.5)*2.;
 float phase=wp.x*.023;
 float opening=1.0-.96*pow(max(0.,sin(TIME*.67+phase)),34.);
 float outline=pow(abs(p.x),1.55)+pow(abs(p.y)/max(opening,.08),1.48);
 if(outline>1.)discard;
 vec2 q=(p-vec2(sin(TIME*.36+phase)*.13,cos(TIME*.49)*.035))*vec2(1.92,1.0);
 float r=length(q);
 float a=atan(q.y,q.x);
 float n=noise(p*18.)*.6+noise(p*47.)*.4;
 float grain=noise(vec2(a*34.,r*17.))*0.72+noise(vec2(a*75.,r*42.))*.28;
 float radial=pow(.5+.5*sin(a*74.+noise(vec2(a*9.,r*12.))*8.+r*4.),3.)*.52+grain*.48;
 float iris=(1.-smoothstep(.65,.69,r));
 float pupil=1.-smoothstep(.255,.29,r);
 float vein_a=sin((a+.12*noise(p*7.))*13.+noise(p*12.)*3.0);
 float veins=(1.-smoothstep(.015,.095,abs(vein_a)))*smoothstep(.55,.95,r)*.65;
 vec3 red=mix(vec3(.25,.012,.032),vec3(.69,.09,.16),n);
 red*=.82+veins*.58;
 vec3 violet=mix(vec3(.045,.085,.31),vec3(.26,.31,.96),radial);
 violet=mix(violet,vec3(.58,.28,1.),radial*radial*.62);
 violet*=smoothstep(.67,.56,r)*smoothstep(.27,.31,r);
 vec3 color=mix(red,violet,iris);
 color=mix(color,vec3(.001,.001,.003),pupil);
 float shine=exp(-pow(length(q-vec2(.24,-.22))*9.0,2.));
 float shine2=exp(-pow(length(q-vec2(-.18,-.38))*22.0,2.));
 float edge=smoothstep(.98,.66,outline);
 ALBEDO=color*edge;EMISSION=color*edge*(.38+iris*.68)+vec3(.75,.80,1.)*(shine*.95+shine2*.5);ROUGHNESS=.21;SPECULAR=.7;
}

"""
	var m:=ShaderMaterial.new();m.shader=s;return m

func _lens_mesh()->ArrayMesh:
	# Curved lens mesh with almond silhouette defined by shader, not a flat decal.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(16):
		for j in range(12):
			var a:=Vector2(float(i)/16.,float(j)/12.)
			var b:=Vector2(float(i+1)/16.,float(j+1)/12.)
			for uv in [a,Vector2(b.x,a.y),b,a,b,Vector2(a.x,b.y)]:
				var p:Vector2=(uv-Vector2(.5,.5))*2.
				st.set_uv(uv);st.add_vertex(Vector3(p.x,p.y,(1.0-minf(1.,p.length_squared()))*.49))
	st.generate_normals();return st.commit()

func _cursed_road()->void:
	var common_eye:=_eye_material()
	var pines:Array[Transform3D]=[]
	var eyes:Array[Transform3D]=[]
	var fangs:Array[Transform3D]=[]
	# Teeth and eyes hug the cliffs OUTSIDE the existing safe riding corridor.
	for side in [-1.,1.]:
		for i in range(9):
			var z:float=-156.0-float(i)*4.2
			var x:float=realm.path_x(z)+side*(realm.ascent_shelf_half(z)+2.1)
			var y:float=realm.height_at(x,z)+1.40
			var facing:float=-side*PI*.5
			var tangent_basis:=Basis(Vector3.UP,facing)
			pines.append(Transform3D(tangent_basis.scaled(Vector3(1.9,1.35,.6)),Vector3(x,y,z)))
			if i%2==0:
				eyes.append(Transform3D(tangent_basis.scaled(Vector3(1.4,.65,.60)),Vector3(x,y+.25,z)+tangent_basis*Vector3(0,0,.85)))
			fangs.append(Transform3D(Basis(Vector3.UP,facing).scaled(Vector3(.27,1.0,.24)),Vector3(x+side*.50,y+.85,z-.85)))
	var ridge:=_batch(self,rock_mesh,stone,pines,"CursedRoadEyeSocketCliffs")
	var stone_body:=StaticBody3D.new();stone_body.name="RoadRidgeSolids";add_child(stone_body)
	var faces:=PackedVector3Array();var base_faces:PackedVector3Array=rock_mesh.get_faces()
	for t in pines:
		for v in base_faces:faces.append(t*v)
	TRAVERSAL.set_faces_shape(stone_body,faces,"route_rock")
	var lens:=_batch(self,_lens_mesh(),common_eye,eyes,"CursedRoadLivingEyes")
	var thorn:=_batch(self,rock_mesh,crystal,fangs,"CursedRoadBlueThorns")
	for n in [ridge,lens,thorn]:lod_groups.append({"node":n,"where":Vector3(0,12,-175),"dist":125.0})

func _mountain_eye()->void:
	var root:=Node3D.new();root.name="GiantWatchingMountain";add_child(root)
	root.position=Vector3(-74,realm.height_at(-74,-153),-153)
	realm.register_obstacle(Vector3(-74,-153,16.0))
	var solid:=StaticBody3D.new();solid.name="WatchMountainRockSolid";root.add_child(solid)
	_mesh_node(root,rock_mesh,stone_lit,Vector3(0,12,-2),Vector3(24,31,19))
	# Tall hooked rocky pinnacles above the eye, broad mountain base.
	for i in range(5):
		var a:float=-1.08+float(i)*.54
		var p:=Vector3(sin(a)*17,22.0+cos(a)*18,-4)
		var peak:=_mesh_node(root,rock_mesh,stone_lit,p,Vector3(5.0,21.0+cos(a)*8.0,6.5))
		peak.rotation.z=-a*.43
	var mountain_faces:=PackedVector3Array()
	for child in root.get_children():
		if child is MeshInstance3D:TRAVERSAL.append_mesh_faces(mountain_faces,solid,child)
	TRAVERSAL.set_faces_shape(solid,mountain_faces,"mountain_stone")
	# Sculpted 3D eyeball, organic textured sclera, distinct blue iris and black pupil.
	var lens:=_mesh_node(root,_lens_mesh(),_eye_material(),Vector3(0,23,17.8),Vector3(17,8.8,3.2));lens.name="MountainEye_AnimatedBlink"
	var ridges:Array[Transform3D]=[]
	for i in range(22):
		var a:float=float(i)*TAU/22.
		var at:=Vector3(17*cos(a),23+7.65*sin(a),18.20)
		ridges.append(Transform3D(Basis(Vector3.FORWARD,a+PI*.5).scaled(Vector3(3.0,2.4,3.2)),at))
	_batch(root,rock_mesh,stone_lit,ridges,"MountainSculptedEyeRidge")
	var teeth:=CylinderMesh.new();teeth.top_radius=.025;teeth.bottom_radius=.68;teeth.height=3.35;teeth.radial_segments=7
	var jaw:Array[Transform3D]=[]
	for i in range(13):
		var x:float=lerpf(-14.,14.,float(i)/12.)
		var ext:float=6.7*sqrt(maxf(0.,1.-pow(x/17.,2.)))
		jaw.append(Transform3D(Basis(Vector3.FORWARD,PI+sin(x)*.15),Vector3(x,23+ext-.80,21.0)))
		jaw.append(Transform3D(Basis(Vector3.FORWARD,sin(x)*.16).scaled(Vector3(.8,.74,.8)),Vector3(x,23-ext+.53,21.0)))
	var tooth_mat:=_textured("res://assets/sky/rock.jpg",Color(.72,.62,.65));tooth_mat.emission_enabled=true;tooth_mat.emission=Color(.10,.065,.17);tooth_mat.emission_energy_multiplier=.4
	_batch(root,teeth,tooth_mat,jaw,"OrganicRockFangs")
	lod_groups.append({"node":root,"where":root.position,"dist":280.0})

func _lancet_mesh()->ArrayMesh:
	var t:=SurfaceTool.new();t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts:Array[Vector3]=[Vector3(-.5,-.5,0),Vector3(.5,-.5,0),Vector3(.5,.15,0),Vector3(0,.5,0),Vector3(-.5,.15,0)]
	for j in [0,1,2,0,2,4,2,3,4]:
		var p:Vector3=pts[j];t.set_uv(Vector2(p.x+.5,p.y+.5));t.add_vertex(p)
	t.generate_normals();return t.commit()

func _spire(parent:Node3D,p:Vector3,r:float,h:float,seed:int)->void:
	var index:int=int(parent.get_meta("spire_count39",0));parent.set_meta("spire_count39",index+1)
	var body:=CylinderMesh.new();body.top_radius=r*.82;body.bottom_radius=r;body.height=h;body.radial_segments=20
	_mesh_node(parent,body,castle_stone,p+Vector3.UP*h*.5)
	var neck:=CylinderMesh.new();neck.top_radius=r*1.14;neck.bottom_radius=r*.85;neck.height=r*.32;neck.radial_segments=20
	_mesh_node(parent,neck,castle_stone,p+Vector3.UP*h)
	var roof:=_mesh_node(parent,SpireArt.roof(r,h),castle_slate,p+Vector3.UP*h)
	roof.name="RibbedSlateSpire39_"+str(index)
	# Decorative cornices belong to the same physical structure but not the
	# walking deck; one batched material per castle, not a light per trim.
	var finish:=_mesh_node(parent,SpireArt.jewelry(r,h),spire_jewelry,p)
	finish.name="BurnishedSpireBands39_"+str(index)
	var windows:Dictionary=parent.get_meta("spire_window_batches39",{"glass":[],"borders":[],"colors":[]})
	for i in range(8):
		var a:float=TAU*i/8.0
		for row in range(3):
			var y:float=h*(.25+.24*row);var radius:float=r*(1.0-y/h*.18)+.065
			var pos:=p+Vector3(sin(a)*radius,y,cos(a)*radius)
			windows.glass.append(Transform3D(Basis(Vector3.UP,a).scaled(Vector3(r*.27,h*.13,1)),pos+Vector3(sin(a),0,cos(a))*.035))
			windows.borders.append(Transform3D(Basis(Vector3.UP,a).scaled(Vector3(r*.42,h*.155,1)),pos))
			windows.colors.append([Color(1,.20,.035),Color(1,.48,.045),Color(1,.77,.20)][(seed+i+row)%3])
	parent.set_meta("spire_window_batches39",windows)

func _finalize_spire_windows(parent:Node3D)->void:
	var windows:Dictionary=parent.get_meta("spire_window_batches39",{})
	if windows.is_empty():return
	var tr:Array[Transform3D]=[];tr.assign(windows.glass)
	var borders:Array[Transform3D]=[];borders.assign(windows.borders)
	var colors:Array[Color]=[];colors.assign(windows.colors)
	var shape:=SpireArt.lancet()
	_batch(parent,shape,gold_trim,borders,"GildedLancetBorder")
	_batch(parent,shape,glass,tr,"SpireIlluminatedLancets",colors)
	parent.set_meta("spire_window_count39",tr.size())
	parent.remove_meta("spire_window_batches39")

# Rock island with a broad, flat bedrock cap: no boulder protrudes
# through the castle's threshold and no masonry floats over a hollow cap.
func _citadel_bedrock()->ArrayMesh:
	# Closed, layered weathered bedrock occupying the same flat upper cap.
	# Collision is baked from these same vertices, not a stand-in box.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:Array[Vector3]=[]
	var n:=48
	var radii:Array[Vector2]=[Vector2(1.6,2.2),Vector2(3.5,4.1),Vector2(7.2,8.0),Vector2(9.0,9.6),Vector2(12.1,12.6),Vector2(13.0,13.7),Vector2(15.8,15.7),Vector2(16.0,16.0),Vector2(15.0,15.2)]
	var levels:Array[float]=[-17.0,-15.8,-12.8,-11.4,-8.6,-7.0,-4.5,-3.4,-1.25]
	for k in range(radii.size()):
		for j in range(n):
			var a:=TAU*float(j)/n
			var jitter:=.98+.073*sin(a*5.0+k*.36)+.047*cos(a*9.0+k*.56)+.019*sin(a*17.0-k*.63)
			var y:=levels[k]+(.47*sin(a*5.0+k*.33)+.22*cos(a*11.0+k*.42) if k!=radii.size()-1 else 0.0)
			rings.append(Vector3(radii[k].x*cos(a)*jitter,y,radii[k].y*sin(a)*jitter-.4))
	for k in range(radii.size()-1):
		for j in range(n):
			var a:=rings[k*n+j];var b:=rings[k*n+(j+1)%n]
			var c:=rings[(k+1)*n+(j+1)%n];var d:=rings[(k+1)*n+j]
			for v in [a,b,c,a,c,d]:st.set_uv(Vector2(v.x+v.z,v.y)*.23);st.add_vertex(v)
	for j in range(n):
		# Flat original top cap and newly closed small underside aperture.
		for v in [Vector3(0,-1.25,-.4),rings[(radii.size()-1)*n+j],rings[(radii.size()-1)*n+(j+1)%n]]:
			st.set_uv(Vector2(v.x,v.z)*.24);st.add_vertex(v)
		for v in [Vector3(0,-17.2,-.4),rings[(j+1)%n],rings[j]]:
			st.set_uv(Vector2(v.x,v.z)*.24);st.add_vertex(v)
	st.generate_normals();st.index();return st.commit()

func _citadel_block(parent:Node3D,id:String,center:Vector3,size:Vector3,material:Material)->MeshInstance3D:
	var mesh:=BoxMesh.new();mesh.size=size
	var vis:=_mesh_node(parent,mesh,material,center)
	vis.name=id
	var floor_body:=StaticBody3D.new();floor_body.name=id+"Solid"
	parent.add_child(floor_body);floor_body.position=center
	TRAVERSAL.tag(floor_body,"airborne_citadel")
	var box:=BoxShape3D.new();box.size=size
	var shape:=CollisionShape3D.new();shape.shape=box;floor_body.add_child(shape)
	return vis

func _seal_west_gable(castle:Node3D,standalone_collision:bool)->void:
	# Original source face terminates at y=12.4 and gable begins at 12.7.
	# This exact stone string course closes the unintended horizontal slit.
	# Portal, lancets and rose window underneath remain genuinely open/visible.
	var course:=MeshInstance3D.new();course.name="WestGableMasonryCourse52"
	var mesh:=BoxMesh.new();mesh.size=Vector3(17.80,.305,.63)
	course.mesh=mesh;course.material_override=castle_stone;castle.add_child(course)
	course.position=Vector3(0,12.55,6.66)
	if standalone_collision:
		var solid:=StaticBody3D.new();solid.name="WestGableMasonryCourseSolid52";castle.add_child(solid);solid.position=course.position
		TRAVERSAL.tag(solid,"castle_gable_course")
		var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=mesh.size;shape.shape=box;solid.add_child(shape)

func _float_castle(anchor:Vector3,sz:float,phase:float)->void:
	var root:=Node3D.new();root.name="AirborneCitadel";add_child(root);root.position=anchor;root.scale=Vector3.ONE*sz
	var island:=_mesh_node(root,_citadel_bedrock(),castle_rock,Vector3.ZERO)
	island.name="CitadelContinuousBedrock"
	var rock_body:=StaticBody3D.new();rock_body.name="BedrockCollision";root.add_child(rock_body)
	var rock_faces:=PackedVector3Array()
	TRAVERSAL.append_mesh_faces(rock_faces,rock_body,island)
	TRAVERSAL.set_faces_shape(rock_body,rock_faces,"airborne_bedrock")
	# Both the gate and entire nave stand on a visible, solid foundation.
	# The terrace footprint is wide enough to approach all four spires.
	_citadel_block(root,"CitadelMasonryFoundation",Vector3(0,-.65,-1.9),Vector3(29.4,1.4,29.4),castle_stone)
	_citadel_block(root,"CitadelCourtyardPaving",Vector3(0,.035,-1.9),Vector3(28.8,.13,28.8),castle_slate)
	# A parapet protects the walking edge without filling the real entrance arch.
	for side in [-1.,1.]:
		_citadel_block(root,"TerraceParapetX"+str(side),Vector3(side*14.36,.63,-1.9),Vector3(.58,1.12,28.8),castle_stone)
		_citadel_block(root,"TerraceParapetZ"+str(side),Vector3(0,.63,-1.9+side*14.36),Vector3(28.8,1.12,.58),castle_stone)
		for j in range(8):
			var q:float=-12.8+3.65*float(j)
			# Visible merlons are solid too, not another invisible collision plane.
			_citadel_block(root,"MerlonX",Vector3(side*14.36,1.31,q-1.9),Vector3(.66,.46,.92),castle_stone)
			_citadel_block(root,"MerlonZ",Vector3(q,1.31,-1.9+side*14.36),Vector3(.92,.46,.66),castle_stone)
	var shards:Array[Transform3D]=[]
	for i in range(9):
		var a:float=TAU*i/9.;var p:=Vector3(cos(a)*rng.randf_range(9,22),rng.randf_range(-16,-6),sin(a)*rng.randf_range(9,24))
		var size:float=rng.randf_range(.5,3.2)
		shards.append(Transform3D(Basis.from_euler(Vector3(a*.18,a,a*.14)).scaled(Vector3(size,size*1.28,size)),p))
	_batch(root,rock_mesh,castle_rock,shards,"LevitationRockFragments")
	# Existing detailed authored Gothic cathedral, augmented with symmetrical
	# towering lit spires. Actual 3D solid meshes participate in drone parallax.
	var scene:=load("res://assets/world/cathedral.glb") as PackedScene
	var castle:=scene.instantiate() as Node3D;root.add_child(castle)
	castle.position=Vector3(0,.1,5);castle.scale=Vector3(.95,1.10,.63)
	_seal_west_gable(castle,false)
	var shell:=StaticBody3D.new();shell.name="CitadelAuthenticShell";root.add_child(shell)
	var shell_faces:=PackedVector3Array()
	for child in castle.find_children("*","MeshInstance3D",true,false):
		var mi:=child as MeshInstance3D
		if not mi.mesh:continue
		# Two-sided stone/window material makes the hall visible from inside.
		for index in range(mi.mesh.get_surface_count()):
			var old:Material=mi.get_active_material(index)
			if old is StandardMaterial3D:
				if mi.name=="WestGableMasonryCourse52":continue
				var material:=old.duplicate() as StandardMaterial3D
				material.cull_mode=BaseMaterial3D.CULL_DISABLED
				if str(old.resource_name).to_lower().contains("glass"):
					preload("res://world/cathedral_glass_v40.gd").style(material,str(old.resource_name).to_lower())
				elif str(old.resource_name).to_lower().contains("ashmasonry"):
					material.albedo_texture=load("res://assets/pbr/castle_brick_01_diff.jpg")
					material.albedo_color=Color(.80,.78,.75);_stone_detail(material,true)
					_register_castle_fill(material,Color(.47,.57,.82),.44)
				elif str(old.resource_name).to_lower().contains("cutlimestone"):
					_stone_detail(material,false)
					_register_castle_fill(material,Color(.42,.53,.80),.35)
				elif str(mi.name).to_lower().contains("void"):
					material.albedo_color=Color(.10,.14,.25);material.emission_enabled=true;material.emission=Color(.04,.065,.17);material.emission_energy_multiplier=.35
				mi.set_surface_override_material(index,material)
		# Masonry, roof and real existing stained-glass backing are solid;
		# the actual open ground-level arch remains absent from the mesh.
		TRAVERSAL.append_mesh_faces(shell_faces,shell,mi)
	for side in [-1.,1.]:
		_spire(root,Vector3(side*10.7,.3,8),2.0,12.5,0)
		_spire(root,Vector3(side*10.7,.3,-7),2.1,15.0,1)
	_spire(root,Vector3(0,12,-5.0),2.2,17.0,2)
	_finalize_spire_windows(root)
	# Root-direct physical spire surfaces, not the decorative drifting shards.
	for child in root.get_children():
		if child is MeshInstance3D and child!=island and not str(child.name).begins_with("Citadel") and not str(child.name).begins_with("Terrace") and not str(child.name).begins_with("Merlon") and not str(child.name).begins_with("BurnishedSpireBands39"):
			TRAVERSAL.append_mesh_faces(shell_faces,shell,child)
	TRAVERSAL.set_faces_shape(shell,shell_faces,"airborne_citadel_shell")
	shell.set_meta("triangle_count",shell_faces.size()/3)
	# Nave altar and a paved interior aisle make the gateway lead somewhere,
	# rather than exposing a bare floating rock.
	_citadel_block(root,"NaveRaisedAltar",Vector3(0,.37,-9.5),Vector3(5.0,.54,3.5),castle_stone)
	_batch_masonry(root)
	var study:=CITADEL_STUDY.new()
	root.add_child(study);study.build()
	floaters.append({"node":root,"anchor":anchor,"phase":phase,"study":study})

func _keep_spires()->void:
	if not is_instance_valid(realm.keep_node):return
	_seal_west_gable(realm.keep_node,true)
	# Apply separate per-keep materials so village/cave masonry is unchanged.
	var keep_mats:Dictionary={}
	for child in realm.keep_node.find_children("*","MeshInstance3D",true,false):
		var mi:=child as MeshInstance3D
		if not mi.mesh:continue
		for k in range(mi.mesh.get_surface_count()):
			var old:=mi.get_active_material(k)
			if not old is StandardMaterial3D:continue
			var id:=old.resource_name.to_lower()
			if not (id.contains("masonry") or id.contains("limestone") or id.contains("blackslate")):continue
			if not keep_mats.has(old.get_instance_id()):
				var m:=old.duplicate() as StandardMaterial3D
				_register_castle_fill(m,Color(.43,.53,.81),.35)
				keep_mats[old.get_instance_id()]=m
			mi.set_surface_override_material(k,keep_mats[old.get_instance_id()])
	var base:Vector3=realm.keep_node.position
	var root:=Node3D.new();root.name="ObsidianGothicCrown";add_child(root);root.position=base
	# Roof extensions only; verified entrance, hall and collision footprints remain untouched.
	_spire(root,Vector3(-6.8,15,-5),2.0,17,0)
	_spire(root,Vector3(6.8,15,-5),2.0,17,2)
	_spire(root,Vector3(-6.3,19,-22),1.9,15,1)
	_spire(root,Vector3(6.3,19,-22),1.9,15,0)
	_spire(root,Vector3(0,14,-13),2.8,26,2)
	_finalize_spire_windows(root)
	_batch_masonry(root)
	lod_groups.append({"node":root,"where":base,"dist":275.0})
	# Parent existing keep visual's distance cull would hide it in the drone view,
	# so preserve its scene rendering range. Collision remains unchanged.
	realm.scenery.erase(realm.keep_node)
	lod_groups.append({"node":realm.keep_node,"where":base,"dist":420.0})

# Batch only fixed root-direct masonry and slate after all physics mesh
# faces have been collected. Existing bedrock, animated glass, actors,
# cathedral interior/exterior shell and collision are untouched.
func _batch_masonry(parent:Node3D)->void:
	var candidates:Array=[]
	for child in parent.get_children():
		if child is MeshInstance3D and (child.material_override==stone or child.material_override==slate or child.material_override==castle_stone or child.material_override==castle_slate or child.material_override==spire_jewelry):
			candidates.append(child)
	var records:Array[Dictionary]=VISUAL_BATCH.merge(parent,candidates,"CitadelMasonryVisual")
	masonry_batches.append_array(records)

func set_masonry_batching(on:bool)->void:
	VISUAL_BATCH.set_enabled(masonry_batches,on)

func _process(dt:float)->void:
	clock+=dt;tick_clock+=dt
	if tick_clock<.10:return
	tick_clock=0.0
	if is_instance_valid(realm) and is_instance_valid(realm.day_night):
		update_castle_lighting(1.0-realm.day_night.daylight)
		if is_instance_valid(flower_mat):flower_mat.set_shader_parameter("blossom_daylight",realm.day_night.daylight)
	var camera:=get_viewport().get_camera_3d()
	if not camera:return
	for g in lod_groups:
		var n:Node3D=g.node
		var p:Vector3=g.where
		var range:float=g.dist
		n.visible=Vector2(camera.global_position.x-p.x,camera.global_position.z-p.z).length_squared()<range*range
		if n.visible and n is MultiMeshInstance3D and (str(n.name).contains("Flowers") or str(n.name).contains("Blossoms") or str(n.name).contains("LushGrass")):
			var ratio:float=.50 if realm.quality=="low" else (.76 if realm.quality=="medium" else 1.0)
			var desired:=maxi(1,roundi(float(n.multimesh.instance_count)*ratio))
			if n.multimesh.visible_instance_count!=desired:n.multimesh.visible_instance_count=desired
	for f in floaters:
		var n:Node3D=f.node;var p:Vector3=f.anchor;var phase:float=f.phase
		n.visible=Vector2(camera.global_position.x-p.x,camera.global_position.z-p.z).length_squared()<350.*350.
		if is_instance_valid(f.get("study")):
			var quality:String=realm.quality if is_instance_valid(realm) else "medium"
			var pressure:bool=is_instance_valid(realm) and realm.mobile_scene and realm.perf_tier>=2
			f.study.update_view(camera.global_position,quality,pressure)
		if n.visible and not bool(n.get_meta("skyward_locked",false)) and camera.global_position.distance_to(n.global_position)>50.0:
			# Decorative bob far away; lock the exact visible/physical transform
			# while a player approaches or walks on the floating terrace.
			n.position=p+Vector3(sin(clock*.16+phase)*1.0,sin(clock*.47+phase)*1.5,cos(clock*.18+phase)*.8)
			n.rotation.y=sin(clock*.09+phase)*.075
