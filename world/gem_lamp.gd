extends RefCounted
## Four faces of individually cut gemstones, all instanced in one draw call.
static var shared_material:ShaderMaterial
static var shared_mesh:ArrayMesh
const WARM_PALETTE:Array[Color]=[Color(.82,.47,.15),Color(.98,.68,.30),Color(.65,.34,.11),Color(.93,.59,.20),Color(.71,.42,.16)]
const PALETTE:Array[Color]=[Color(1.0,.08,.15),Color(1,.48,.025),Color(.90,.96,.10),Color(.05,1,.38),Color(.02,.63,1),Color(.45,.15,1),Color(1,.12,.78)]

static func _mesh()->ArrayMesh:
	if shared_mesh:return shared_mesh
	var t:=SurfaceTool.new();t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring:Array[Vector3]=[Vector3(0,.5,0),Vector3(.5,0,0),Vector3(0,-.5,0),Vector3(-.5,0,0)]
	for i in range(4):
		var a:Vector3=ring[i];var b:Vector3=ring[(i+1)%4]
		for p in [a,b,Vector3(0,0,.26),b,a,Vector3(0,0,-.15)]:
			t.set_uv(Vector2(p.x+.5,p.y+.5));t.add_vertex(p)
	t.generate_normals();shared_mesh=t.commit();return shared_mesh

static func _material()->ShaderMaterial:
	if shared_material:return shared_material
	var sh:=Shader.new()
	sh.code="""shader_type spatial;
render_mode cull_disabled;
varying vec4 col;
varying float phase;
varying float astral;
void vertex(){col=COLOR; phase=INSTANCE_CUSTOM.r*6.283;astral=INSTANCE_CUSTOM.g;}
void fragment(){
 float wave=.52+.48*sin(TIME*3.3+phase);
 float facet=.45+.55*abs(dot(normalize(NORMAL),normalize(vec3(.42,.71,.38))));
 float glimmer=pow(max(0.,sin(TIME*2.25+phase*2.17)),12.0);
 vec2 uv=abs(UV-vec2(.5));
 float sparkle=(exp(-uv.x*44.)*exp(-uv.y*6.)+exp(-uv.y*44.)*exp(-uv.x*6.))*glimmer;
 vec3 gem=col.rgb*(.60+facet*.40);
 ALBEDO=gem*.8; METALLIC=.35; ROUGHNESS=mix(.38,.16,astral); SPECULAR=.50;
 EMISSION=gem*mix(.49+wave*.22,.62+wave*1.1,astral)+vec3(1.,.95,.83)*sparkle*mix(.14,.8,astral);
}
"""
	shared_material=ShaderMaterial.new();shared_material.shader=sh;return shared_material

static func decorate(parent:Node3D,center:Vector3,size:float=1.0,seed:int=0,magical:bool=false)->MultiMeshInstance3D:
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;mm.use_custom_data=true;mm.mesh=_mesh();mm.instance_count=60
	var i:=0
	for face in range(4):
		var basis:=Basis(Vector3.UP,float(face)*PI*.5)
		for row in range(5):
			for col in range(3):
				var local:=Vector3((float(col)-1.)*.17,(float(row)-2.)*.17,.225)*size
				mm.set_instance_transform(i,Transform3D(basis.scaled(Vector3.ONE*.165*size),basis*local))
				var palette:Array[Color]=PALETTE if magical else WARM_PALETTE
				mm.set_instance_color(i,palette[(i+row+face*2+seed)%palette.size()])
				mm.set_instance_custom_data(i,Color(fposmod(float(i)*.137+seed*.093,1.),1.0 if magical else 0.0,0,1));i+=1
	var gem:=MultiMeshInstance3D.new();gem.name="SixtyAnimatedGemstones";gem.set_meta("astral_palette",magical);gem.multimesh=mm;gem.material_override=_material();gem.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;gem.position=center;parent.add_child(gem)
	return gem

static func light_color(t:float,phase:float,magical:bool=false)->Color:
	# Animated vivid lights complement, rather than obscure, the individual gems.
	return Color.from_hsv(fposmod(t*.12+phase*.071,1),.76,1.0) if magical else Color(1.0,.61+.04*sin(t*1.4+phase),.26)
