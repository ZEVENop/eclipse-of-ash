extends Node3D
## One genuine, depth-profiled connected water surface matching the terrain.
## Mobile-compatible animated normal/fresnel sky reflection, no expensive
## secondary reflection camera, no fake water-over-road geometry.
var realm:Node3D
var water:MeshInstance3D
var material:ShaderMaterial
var rest_tree:Node3D
var wildlife:Node3D
var shore_flora:Node3D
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
 shore_flora=preload("res://world/moon_lake_shore_v139.gd").new();shore_flora.name="MoonLakeShoreFoliage";add_child(shore_flora);shore_flora.setup(realm)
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
 float t=TIME*.58;
 // Multi-scale anisotropic waves in metre-space. Small wave slopes are
 // integrated into a physical fresnel reflection, not painted stripes.
 float warp=noise2(p*.16+vec2(t*.032,-t*.028))*2.2;
 float q1=dot(p,vec2(.59,.31))+t*.72+warp;
 float q2=dot(p,vec2(-.49,.87))-t*.94+warp*.63;
 float q3=dot(p,vec2(1.81,.58))+t*1.27+warp*.31;
 float q4=dot(p,vec2(-2.61,1.69))-t*1.55+warp*.43;
 float q5=dot(p,vec2(4.71,-2.84))+t*1.91;
 float w1=sin(q1),w2=sin(q2),w3=sin(q3),w4=sin(q4),w5=sin(q5);
 vec2 slope=vec2(w1*.044+w2*.027+w3*.027-w4*.022+w5*.007,
                  w1*.022-w2*.042+w3*.011+w4*.031-w5*.009)*ripple_strength;
 float shallow=1.-smoothstep(.015,.43,depth);
 slope*=mix(1.,.48,shallow);
 vec3 n=normalize(vec3(slope.x,1.,slope.y));
 vec3 view_world=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.)).xyz);
 vec3 reflect_dir=normalize(reflect(-view_world,n));
 float nv=clamp(dot(n,view_world),0.,1.);
 // Water's dielectric reflectance is about two percent facing straight
 // down, becoming a mirror at grazing angles.
 float fresnel=.025+.965*pow(1.-nv,4.2);
 float theta=atan(reflect_dir.z,reflect_dir.x);
 float elev=max(reflect_dir.y,0.);
 vec2 pano=vec2(theta/6.283185+.5,acos(clamp(reflect_dir.y,-1.,1.))/3.141593);
 vec3 night=texture(sky_panorama,pano).rgb*.77+vec3(.023,.032,.061);
 // A restrained blue-grey horizon reflected from the existing daylight
 // atmosphere, with independently advected cloud bands. No sky changes.
 float clouds=smoothstep(.48,.78,noise2(vec2(theta*2.3,elev*7.2)+vec2(t*.023,0.)));
 vec3 day=mix(vec3(.20,.33,.44),vec3(.19,.38,.62),smoothstep(.01,.65,elev));
 day=mix(day,vec3(.56,.64,.66),clouds*.32);
 vec3 refl=mix(night,day,daylight);
 // Bounded distant shoreline silhouette; softened and broken across
 // the real multi-frequency ripple normals.
 float skyline=.025+.085*noise2(vec2(theta*11.0,2.1))+.036*noise2(vec2(theta*24.3,1.2));
 float bank_reflection=(1.-smoothstep(skyline*.25,skyline+.065,elev))*.56;
 refl=mix(refl,mix(vec3(.025,.057,.075),vec3(.064,.135,.127),daylight),bank_reflection);
 // Depth absorption: clear teal in shallows, cool blue-green at depth.
 vec3 deep=mix(vec3(.009,.038,.069),vec3(.020,.105,.145),daylight);
 vec3 bank=mix(vec3(.018,.103,.095),vec3(.090,.29,.253),daylight);
 float pebble=noise2(p*2.4)*.36+noise2(p*.72)*.64;
 vec3 bottom=mix(deep,bank,shallow)*(.83+.29*pebble*shallow);
 float caustic=pow(max(0.,w3*w4),7.)*shallow*(.025+.075*daylight);
 bottom+=vec3(.16,.34,.27)*caustic;
 vec3 water=mix(bottom,refl,fresnel*.83);
 float sparkle=pow(max(0.,dot(reflect_dir,normalize(sun_dir))),70.)*daylight;
 float sun_streak=pow(max(0.,dot(reflect_dir,normalize(sun_dir))),18.)*daylight;
 float detail=pow(max(0.,w3*w5),6.)*.018+pow(max(0.,w2*w4),5.)*.014;
 float shore_line=pow(max(0.,sin(depth*93.+w1*.6+t)),12.)*exp(-depth*24.)*.030;
 ALBEDO=water+vec3(.14,.37,.40)*detail+vec3(.44,.57,.42)*shore_line+vec3(.63,.57,.36)*sun_streak*.35+vec3(.95,.89,.69)*sparkle*.63;
 EMISSION=vec3(0.);
 ROUGHNESS=.19+.14*abs(w3)+shallow*.09;SPECULAR=.53;METALLIC=0.;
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
 if is_instance_valid(shore_flora):shore_flora.update_view(p,realm.quality)
 rest_tree.visible=Vector2(p.x+13.8,p.z-141.5).length()<160.
 if water.visible and is_instance_valid(realm.day_night):
  var daylight:float=smoothstep(-.16,.30,realm.day_night.solar_elevation)
  material.set_shader_parameter("daylight",daylight)
  material.set_shader_parameter("sun_dir",realm.day_night.solar_direction)
  material.set_shader_parameter("ripple_strength",.55 if realm.quality=="low" else .84)
