extends Node3D
## One genuine, depth-profiled connected water surface matching the terrain.
## Mobile-compatible animated normal/fresnel sky reflection, no expensive
## secondary reflection camera, no fake water-over-road geometry.
var realm:Node3D
var water:MeshInstance3D
var material:ShaderMaterial
var rest_tree:Node3D
var wildlife:Node3D
var wet_area:=0.0
var clock:=0.0
var update_clock:=0.0
const STEP:=1.25
func build(owner:Node3D)->void:
 realm=owner
 name="EmeraldMoonLakeV13"
 _water_mesh()
 _rest_tree()
 wildlife=preload("res://world/ambient_wildlife_v13.gd").new()
 add_child(wildlife)
 wildlife.build(realm)
 set_process(true)

func rest_point()->Vector3:
 var q:Vector2=realm.MOON_LAKE_REST
 return Vector3(q.x,realm.height_at(q.x,q.y),q.y)
func _vertex(st:SurfaceTool,x:float,z:float)->void:
 var dep:float=clampf((realm.MOON_LAKE_LEVEL-realm.height_at(x,z))/4.8,0.,1.)
 st.set_uv(Vector2(x,z)*.05)
 st.set_color(Color(dep,1.,1.,1.))
 st.add_vertex(Vector3(x,realm.MOON_LAKE_LEVEL,z))

func _water_mesh()->void:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var cells:=0
 for iz in range(79):
  var z:float=89.+iz*STEP
  for ix in range(91):
   var x:float=-128.+ix*STEP
   var p:=Vector2(x+STEP*.5,z+STEP*.5)
   if realm.lake_outline_distance(p.x,p.y)>1.18:continue
   # Only wet cells or their tiny feathered shoreline touch the water
   # plane; existing graded dry roads are excluded, not overlaid.
   var low:float=minf(realm.height_at(x,z),minf(realm.height_at(x+STEP,z),minf(realm.height_at(x,z+STEP),realm.height_at(x+STEP,z+STEP))))
   if low>realm.MOON_LAKE_LEVEL+1.1:continue
   for q in [Vector2(x,z),Vector2(x+STEP,z+STEP),Vector2(x+STEP,z),Vector2(x,z),Vector2(x,z+STEP),Vector2(x+STEP,z+STEP)]:
    _vertex(st,q.x,q.y)
   if realm.lake_water_contains(p.x,p.y):cells+=1
 st.index();st.generate_normals()
 wet_area=cells*STEP*STEP
 material=_water_material()
 water=MeshInstance3D.new();water.name="MoonLake_ConnectedEmeraldWater";water.mesh=st.commit();water.material_override=material;water.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 water.set_meta("water_surface_area_m2",wet_area)
 add_child(water)

func _water_material()->ShaderMaterial:
 var m:=ShaderMaterial.new()
 var s:=Shader.new()
 s.code="""shader_type spatial;
render_mode cull_disabled,unshaded;
uniform sampler2D sky_panorama:source_color,filter_linear_mipmap,repeat_enable;
uniform float daylight=.35;
uniform float ripple_strength=.65;
uniform vec3 sun_dir=vec3(.4,.65,-.6);
varying vec3 wp;
varying float depth;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);}
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;depth=COLOR.r;}
void fragment(){
 vec2 p=wp.xz;
 float t=TIME*.73;
 float warp=noise2(p*.29+t*.05)*3.1;
 float w1=sin(dot(p,vec2(1.26,.51))+t+warp);
 float w2=sin(dot(p,vec2(-.71,1.89))-t*.83+warp*.7);
 float w3=sin(dot(p,vec2(3.21,1.24))+t*1.22+warp*.4);
 float w4=sin(dot(p,vec2(-3.81,2.34))-t*1.64+warp*.8);
 // Gentle wind waves of several independent wavelengths: perturbed
 // normals, not giant moving texture bands. Collision is unaffected.
 vec3 n=normalize(vec3((w1*.025-w2*.019+w3*.014)*ripple_strength,1.,(w2*.029+w1*.017+w4*.016)*ripple_strength));
 vec3 view_world=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
 vec3 reflect_dir=normalize(reflect(-view_world,n));
 float fresnel=.10+.83*pow(1.-clamp(dot(n,view_world),0.,1.),4.);
 vec2 pano=vec2(atan(reflect_dir.z,reflect_dir.x)/6.283185+.5,acos(clamp(reflect_dir.y,-1.,1.))/3.141593);
 vec3 night=texture(sky_panorama,pano).rgb*.67+vec3(.018,.025,.041);
 vec3 day=mix(vec3(.055,.19,.135),vec3(.27,.41,.38),smoothstep(0.,.85,max(reflect_dir.y,0.)));
 vec3 refl=mix(night,day,daylight);
 // Distant forest skyline modulation at grazing angles approximates bank
 // reflections without the costly second viewport on older phones.
 float angle=atan(reflect_dir.z,reflect_dir.x)*18.;
 float trees=.05+.15*noise2(vec2(angle,3.1))+.10*noise2(vec2(angle*2.9,1.2));
 float silhouette=(1.-smoothstep(trees*.45,trees,max(reflect_dir.y,0.)))*.62;
 refl*=1.-silhouette;
 float shallow=1.-smoothstep(.02,.47,depth);
 vec3 deep=mix(vec3(.013,.071,.052),vec3(.026,.185,.117),daylight);
 vec3 bank=mix(vec3(.021,.14,.084),vec3(.085,.31,.14),daylight);
 float pebbles=noise2(p*1.7)*.35+noise2(p*.67)*.65;
 vec3 bottom=mix(deep,bank,shallow)*(.85+.26*pebbles*shallow);
 vec3 water=mix(bottom,refl,fresnel*.58);
 float caustic=pow(max(0.,w3*w4),8.)*shallow*.11;
 float glint=pow(max(0.,w1*w2),15.)*(.07+daylight*.10)*fresnel;
 float ripple=pow(max(0.,w1*w3),4.)*.047+pow(max(0.,w2*w4),6.)*.038;
 float sunbeam=pow(max(0.,dot(reflect_dir,normalize(sun_dir))),26.)*daylight*.43;
 float sparkle=pow(max(0.,dot(reflect_dir,normalize(sun_dir))),90.)*daylight*.27;
 float fringe=pow(max(0.,sin(depth*85.+w1*.65+t)),9.)*exp(-depth*18.)*.042;
 ALBEDO=water+vec3(.24,.55,.42)*(ripple*(.43+daylight*.57))+vec3(.10,.27,.16)*caustic+vec3(.50,.45,.28)*sunbeam+vec3(.81,.77,.52)*sparkle+vec3(.35,.60,.41)*fringe;
 // Restrained sky reflection and shore caustic, emerald not neon blue.
 EMISSION=vec3(0.);
 ROUGHNESS=.26+.13*abs(w2)+shallow*.10;SPECULAR=.53;METALLIC=.06;
 NORMAL=normalize((VIEW_MATRIX*vec4(n,0.)).xyz);
}
"""
 m.shader=s
 m.set_shader_parameter("sky_panorama",load("res://assets/sky/cosmos.jpg"))
 return m

func _rest_tree()->void:
 var q:=Vector2(-13.8,141.5)
 var pos:=Vector3(q.x,realm.height_at(q.x,q.y),q.y)
 rest_tree=Node3D.new();rest_tree.name="MoonLakeElderTreeRest";add_child(rest_tree);rest_tree.position=pos
 var source:Array=realm.terrain_fill.tree_templates[1]
 for i in range(2):
  var n:=MeshInstance3D.new()
  n.mesh=source[i];n.material_override=realm.terrain_fill.bark_material if i==0 else realm.terrain_fill.tree_leaf_material
  n.scale=Vector3(2.65,2.6,2.65);n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if realm.quality=="high" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  rest_tree.add_child(n)
 # Roots weathered into the bank and a real collision trunk. Camp seats
 # stand on the ground several metres away beneath its sprawling canopy.
 var body:=StaticBody3D.new();body.collision_layer=3;body.collision_mask=0;rest_tree.add_child(body)
 var shape:=CylinderShape3D.new();shape.radius=1.22;shape.height=7.0
 var col:=CollisionShape3D.new();col.shape=shape;col.position.y=3.5;body.add_child(col)
 realm.register_obstacle(Vector3(q.x,q.y,1.45))
 var title:=Label3D.new();title.text="THE ELDER TREE";title.position=Vector3(-1.0,4.4,-1.8);title.font_size=37;title.pixel_size=.0045;title.outline_size=10;title.billboard=BaseMaterial3D.BILLBOARD_ENABLED;title.modulate=Color(.72,.88,.56);rest_tree.add_child(title)

func _process(dt:float)->void:
 clock+=dt;update_clock+=dt
 if update_clock<.14:return
 update_clock=0.
 var camera:=get_viewport().get_camera_3d()
 if not camera:return
 var p:Vector3=camera.global_position
 var d:=Vector2(p.x+68.,p.z-132.).length()
 water.visible=d<225.
 rest_tree.visible=Vector2(p.x+13.8,p.z-141.5).length()<160.
 if water.visible and is_instance_valid(realm.day_night):
  var daylight:float=smoothstep(-.16,.30,realm.day_night.solar_elevation)
  material.set_shader_parameter("daylight",daylight)
  material.set_shader_parameter("sun_dir",realm.day_night.solar_direction)
  material.set_shader_parameter("ripple_strength",.55 if realm.quality=="low" else .84)
