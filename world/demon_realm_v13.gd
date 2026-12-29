extends Node3D
## Portal-linked physically bounded volcanic district. The pocket is far from
## the surface kingdom, with genuine layer-7 floor/bridges and a local atlas.
const CENTER:=Vector2(4350,-4350)
const FLOOR_Y:=140.0
const HALF:=70.0
const GAPS:=[22.0,-15.0]
const BRIDGES:=[-35.0,0.0,35.0]
var active:=false
var guided_camp_enabled:=false
var region_name:="Demon Realm"
var realm:Node3D
var gate_surface:Node3D
var city_root:Node3D
var quality:="medium"
var pocket:Node3D
var entry_world:=Vector3.ZERO
var surface_return:=Vector3.ZERO
var surface_approach:=Vector3.ZERO
var environment:Environment
var material_rock:StandardMaterial3D
var material_iron:StandardMaterial3D
var material_trim:StandardMaterial3D
var material_lava:ShaderMaterial
var material_portal:ShaderMaterial
var material_rune:StandardMaterial3D
var material_floor:StandardMaterial3D
var material_spire:StandardMaterial3D
var material_path:StandardMaterial3D
var ashen_ground_debris:MultiMeshInstance3D
var ashen_fracture_batch:MeshInstance3D
var legacy_fractures:Array[MeshInstance3D]=[]
var ashen_lava_material:ShaderMaterial
var lava_channels:Array[MeshInstance3D]=[]
var realm_key_light:DirectionalLight3D
var basalt_noise:NoiseTexture2D
var basalt_normal:NoiseTexture2D
var rng:=RandomNumberGenerator.new()
const Traversal=preload("res://world/traversal_surfaces_v19.gd")
const SPAWN_SITES:=[Vector2(-14,39),Vector2(15,37),Vector2(-45,30),Vector2(46,34),Vector2(-19,7),Vector2(15,8),Vector2(-42,1),Vector2(43,0),Vector2(-31,-29),Vector2(31,-30),Vector2(-15,-38),Vector2(16,-38),Vector2(-45,-48),Vector2(44,-50),Vector2(-22,-57),Vector2(20,-54)]
var spire_avoid_grid:Dictionary={}
var spire_transforms:Array[Transform3D]=[]
var spire_physics:StaticBody3D
var spire_faces:=0
var saved_surface_lights:Dictionary={}

func world_extent()->float:return HALF
func map_center_world()->Vector2:return CENTER
func _p(x:float,z:float,y:float=0.0)->Vector3:return Vector3(CENTER.x+x,FLOOR_Y+y,CENTER.y+z)
func _local(p:Vector3)->Vector2:return Vector2(p.x,p.z)-CENTER
func path_x(_z:float)->float:return CENTER.x
func height_at(_x:float,_z:float)->float:return FLOOR_Y
func contains(p:Vector3)->bool:
 var q:=_local(p)
 return absf(q.x)<HALF and absf(q.y)<HALF
func _bridge(x:float)->bool:
 for b in BRIDGES:
  if absf(x-float(b))<4.7:return true
 return false
func legal_position(p:Vector3)->bool:
 var q:=_local(p)
 if absf(q.x)>HALF-2 or absf(q.y)>HALF-2:return false
 # Citadel wall boundaries respect real gates and keep manually driven AI
 # from walking through masonry (the player also uses rigid-body collision).
 if absf(q.y+31.0)<1.6 and absf(q.x)>2.8 and absf(q.x)<25.5:return false
 if absf(absf(q.x)-24.0)<1.75 and q.y<-30 and q.y>-64:return false
 if absf(q.y+64.0)<1.5 and absf(q.x)<25.5:return false
 for z in GAPS:
  if absf(q.y-float(z))<2.8 and not _bridge(q.x):return false
 return true
func safe_zone(p:Vector3)->bool:
 if not contains(p):return false
 if Vector2(p.x-entry_point().x,p.z-entry_point().z).length()<11.8:return true
 return guided_camp_enabled and Vector2(p.x-camp_point().x,p.z-camp_point().z).length()<4.8
func camp_point()->Vector3:return _p(-5,15)
func entry_point()->Vector3:return _p(0,59)
func return_point()->Vector3:return _p(0,63)
func boss_point()->Vector3:return _p(0,-48)
func near_surface(p:Vector3)->bool:
 if p.distance_to(entry_world)<4.2:return true
 return is_instance_valid(gate_surface) and p.distance_to(gate_surface.global_position)<4.6
func near_return(p:Vector3)->bool:return p.distance_to(return_point())<5.0
func spawn_points()->Array[Vector3]:
 var result:Array[Vector3]=[]
 for q in SPAWN_SITES:
  var p:=_p(q.x,q.y)
  if enemy_walkable(p) and not safe_zone(p):result.append(p)
 return result
func get_map_pins()->Array:
 var pins:Array=[{"name":"Return Portal","x":return_point().x,"z":return_point().z,"poi":"portal"},{"name":"Demon King Arena","x":boss_point().x,"z":boss_point().z,"poi":"boss"},{"name":"Ashen Fields","x":CENTER.x-35,"z":CENTER.y+8,"poi":"monster"},{"name":"Obsidian Spires","x":CENTER.x+35,"z":CENTER.y-28,"poi":"monster"},{"name":"Demon Royal City","x":CENTER.x,"z":CENTER.y-35,"poi":"castle"},{"name":"Demon Army Plaza","x":CENTER.x+11,"z":CENTER.y-39,"poi":"city"}]
 if guided_camp_enabled:pins.append({"name":"Ashen Refuge · Bonfire","x":camp_point().x,"z":camp_point().z,"poi":"shrine"})
 return pins
func map_paths()->Array:
 var paths:Array=[]
 for x in BRIDGES:
  var lane:=PackedVector2Array([CENTER+Vector2(x,63),CENTER+Vector2(x,40),CENTER+Vector2(x,8)])
  if x>=0.0:lane.append(CENTER+Vector2(x,-23))
  lane.append(CENTER+Vector2(x,-29));lane.append(CENTER+Vector2(x,-48))
  paths.append(lane)
 for z in [63,40,8]:
  paths.append(PackedVector2Array([CENTER+Vector2(-35,z),CENTER+Vector2(0,z),CENTER+Vector2(35,z)]))
 # The original eastern -29 crossroad intersects four physical basalt spires.
 # Keep the original rocks and use the actually walkable dry strip at -23.
 paths.append(PackedVector2Array([CENTER+Vector2(-35,-29),CENTER+Vector2(0,-29)]))
 paths.append(PackedVector2Array([CENTER+Vector2(0,-23),CENTER+Vector2(35,-23)]))
 if guided_camp_enabled:paths.append(PackedVector2Array([CENTER+Vector2(0,15),CENTER+Vector2(-5,15)]))
 return paths
func surface_pin()->Dictionary:
 return {"name":"Demon Portal · Demon Realm","x":entry_world.x,"z":entry_world.z,"poi":"portal"}

func build(owner:Node3D)->void:
 realm=owner
 rng.seed=19733
 var noise:=FastNoiseLite.new();noise.seed=8177;noise.frequency=.05;noise.fractal_octaves=4
 basalt_noise=NoiseTexture2D.new();basalt_noise.width=128;basalt_noise.height=128;basalt_noise.noise=noise;basalt_noise.seamless=true
 var ramp:=Gradient.new();ramp.colors=PackedColorArray([Color(.42,.34,.38),Color(.96,.82,.83)]);basalt_noise.color_ramp=ramp
 basalt_normal=NoiseTexture2D.new();basalt_normal.width=128;basalt_normal.height=128;basalt_normal.noise=noise;basalt_normal.seamless=true;basalt_normal.as_normal_map=true;basalt_normal.bump_strength=3.2
 material_rock=_surface(Color(.25,.175,.185),.91)
 material_iron=_surface(Color(.24,.16,.18),.68)
 material_trim=_surface(Color(.35,.18,.19),.55)
 for m in [material_rock,material_iron,material_trim]:
  m.albedo_texture=load("res://assets/world/cliff_CliffRock.png") as Texture2D;m.normal_enabled=true;m.normal_texture=basalt_normal;m.normal_scale=.62;m.uv1_triplanar=true;m.uv1_world_triplanar=true;m.uv1_scale=Vector3(.65,.65,.65)
 # Genuine scanned rock and volcanic flagstones, 3 shared materials.
 # World-space triplanar avoids stretching on gigantic basalt slabs.
 material_floor=_scanned_surface("rocks_ground_01",Color(.42,.38,.39),.78)
 material_spire=_scanned_surface("rock_surface",Color(.28,.25,.28),.50)
 material_path=_scanned_surface("volcanic_herringbone_01",Color(.60,.55,.57),.88)
 material_rune=_surface(Color(.43,.025,.012),.7)
 material_rune.emission_enabled=true;material_rune.emission=Color(1,.075,.008);material_rune.emission_energy_multiplier=1.8
 material_lava=ShaderMaterial.new()
 var lava_shader:=Shader.new()
 lava_shader.code="""shader_type spatial; render_mode unshaded,cull_disabled;
float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1)),f.x),f.y);}
void fragment(){vec2 p=UV*vec2(36.,5.);p.y+=TIME*.20;float v=n(p)*.63+n(p*2.7)*.25+n(p*8.)*.12;float crust=smoothstep(.28,.47,v);vec3 hot=mix(vec3(1.,.11,.005),vec3(1.,.63,.035),smoothstep(.06,.32,v));ALBEDO=mix(hot,vec3(.10,.013,.009),crust);EMISSION=hot*(1.-crust)*1.3;}
"""
 material_lava.shader=lava_shader
 material_portal=ShaderMaterial.new()
 var portal_shader:=Shader.new()
 portal_shader.code="""shader_type spatial; render_mode unshaded,cull_disabled,blend_mix;
void fragment(){vec2 p=UV*2.-1.;float r=length(p);float a=atan(p.y,p.x);float flow=sin(15.*r-6.*a+TIME*1.9)+sin(18.*r+5.*a-TIME*.9);float ring=smoothstep(.55,1.,r);ALBEDO=mix(vec3(.055,.001,.017),vec3(.91,.025,.075),clamp(.5+flow*.22+ring*.24,0.,1.));EMISSION=ALBEDO*1.25;ALPHA=(1.-smoothstep(.94,1.,r))*(.88+.12*ring);}
"""
 material_portal.shader=portal_shader
 # Find a stable section of the genuine southern approach road beyond the
 # isolated keep. The private castle's sealed rear wall is not reopened.
 var selected:=_surface_road_site()
 entry_world=selected.entry
 surface_approach=selected.approach
 surface_return=entry_world
 gate_surface=Node3D.new();gate_surface.name="DemonPortalSurface";add_child(gate_surface)
 gate_surface.global_position=selected.gate
 var toward:=entry_world-gate_surface.global_position
 gate_surface.rotation.y=atan2(toward.x,toward.z)
 _portal(gate_surface,"DEMON PORTAL")
 realm.district_paths.append(selected.path)
 realm.map_pins.append(surface_pin())
 environment=Environment.new()
 environment.background_mode=Environment.BG_SKY
 var red_sky:=Sky.new();var sm:=ShaderMaterial.new();var sky_shader:=Shader.new()
 sky_shader.code="""shader_type sky;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);}
void sky(){float y=max(EYEDIR.y,0.);float a=atan(EYEDIR.z,EYEDIR.x);vec2 p=vec2(a*4.,y*7.);float clouds=noise2(p)*.65+noise2(p*2.6)*.24+noise2(p*7.)*.11;vec3 horizon=vec3(.30,.042,.027);vec3 zenith=vec3(.036,.009,.021);vec3 col=mix(horizon,zenith,smoothstep(0.,.8,y));col=mix(col,vec3(.39,.073,.04),smoothstep(.3,.76,clouds)*(1.-y*.72));COLOR=col;}
"""
 sm.shader=sky_shader;red_sky.sky_material=sm;environment.sky=red_sky
 environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;environment.ambient_light_color=Color(.58,.43,.48);environment.ambient_light_energy=.75
 environment.tonemap_mode=Environment.TONE_MAPPER_FILMIC;environment.tonemap_exposure=1.08
 environment.fog_enabled=true;environment.fog_light_color=Color(.19,.042,.048);environment.fog_density=.0075;environment.fog_sky_affect=.35
 pocket=Node3D.new();pocket.name="VolcanicDemonRealm";add_child(pocket);pocket.global_position=_p(0,0)
 _build_pocket()
 _build_city()
 set_active(false)

func _surface_road_site()->Dictionary:
 var best_score:=INF
 var result:Dictionary={}
 if realm.has_method("map_paths"):
  for raw in realm.map_paths():
   var line:=PackedVector2Array(raw)
   for i in range(3,line.size()-3):
    var p:=line[i]
    if p.y>-266.0 or p.y<-390.0 or absf(p.x)<55.0 or absf(p.x)>190.0:continue
    var h:float=realm.height_at(p.x,p.y)
    var point:=Vector3(p.x,h,p.y)
    if not realm.legal_position(point):continue
    var valid:=true
    var slope:=0.0
    for j in range(i-3,i+3):
     var a:=line[j];var b:=line[j+1]
     var ay:float=realm.height_at(a.x,a.y);var by:float=realm.height_at(b.x,b.y)
     var grade:=absf(by-ay)/maxf(.1,a.distance_to(b))
     slope=maxf(slope,grade)
     if grade>.42 or not realm.legal_position(Vector3(a.x,ay,a.y)):valid=false
    for off in [Vector2(1,0),Vector2(-1,0),Vector2(0,1),Vector2(0,-1)]:
     var probe:Vector2=p+off
     if absf(realm.height_at(probe.x,probe.y)-h)>.5:valid=false
    if not valid:continue
    var tangent:Vector2=(line[i+1]-line[i-1]).normalized()
    var normal:=Vector2(-tangent.y,tangent.x)
    var gate:=Vector3.ZERO
    var gate_found:=false
    for side in [-1.0,1.0]:
     var q:Vector2=p+normal*float(side)*5.5
     var gh:float=realm.height_at(q.x,q.y)
     if absf(gh-h)<2.0 and realm.legal_position(Vector3(q.x,gh,q.y)):
      gate=Vector3(q.x,gh,q.y);gate_found=true;break
    if not gate_found:continue
    var score:=p.distance_to(Vector2(102,-302))+slope*100.0
    if score<best_score:
     best_score=score
     var approach:=line[i-3] if line[i-3].y>p.y else line[i+3]
     var approach3:=Vector3(approach.x,realm.height_at(approach.x,approach.y),approach.y)
     result={"entry":point,"approach":approach3,"gate":gate,"path":line.slice(i-3,i+4)}
 if not result.is_empty():return result
 # Test/stub and legacy realms lack the live routed network; retain a
 # grounded fallback without implying a physical route exists.
 var p:=Vector3(40,realm.height_at(40,-265),-265)
 return {"entry":p,"approach":p+Vector3(0,0,6),"gate":Vector3(40,realm.height_at(40,-270),-270),"path":PackedVector2Array([Vector2(40,-259),Vector2(40,-265)])}

func set_active(value:bool)->void:
 # Directional lights affect the entire World3D regardless of position.
 # Keep the surface sun/moon/storm out of the separate demon pocket, then
 # restore their exact previous visibility on normal portal return.
 if value and not active and is_instance_valid(realm):
  saved_surface_lights.clear()
  if is_instance_valid(realm.day_night):
   for light in [realm.day_night.primary,realm.day_night.fill,realm.storm_light]:
    if is_instance_valid(light):
     saved_surface_lights[light]=light.visible;light.visible=false
 elif not value and active:
  for light in saved_surface_lights:
   if is_instance_valid(light):light.visible=bool(saved_surface_lights[light])
  saved_surface_lights.clear()
 active=value
 if is_instance_valid(pocket):
  pocket.visible=value
  pocket.process_mode=Node.PROCESS_MODE_INHERIT if value else Node.PROCESS_MODE_DISABLED
  var guided:bool=value and guided_camp_enabled
  if is_instance_valid(ashen_ground_debris):ashen_ground_debris.visible=guided
  if is_instance_valid(ashen_fracture_batch):ashen_fracture_batch.visible=guided
  for crack in legacy_fractures:crack.visible=not guided
  for channel in lava_channels:channel.material_override=ashen_lava_material if guided else material_lava
  # Reuse existing licensed scanned textures: neutral charcoal ground
  # reads as cooled rock against warm lava, not a flat red painted plane.
  material_floor.albedo_color=Color(.43,.43,.46) if guided else Color(.42,.38,.39)
  material_spire.albedo_color=Color(.35,.33,.37) if guided else Color(.28,.25,.28)
  material_spire.vertex_color_use_as_albedo=guided
  # Neutral ash light reveals worn basalt while the original blood sky
  # and warm localized lava lights keep their colors. Same light count.
  environment.ambient_light_color=Color(.58,.61,.70) if guided else Color(.58,.43,.48)
  environment.ambient_light_energy=.86 if guided else .75
  if is_instance_valid(realm_key_light):
   realm_key_light.light_color=Color(.98,.78,.66) if guided else Color(.98,.53,.38)
   realm_key_light.light_energy=1.08 if guided else 1.05
 if is_instance_valid(city_root):
  city_root.visible=value
  city_root.process_mode=Node.PROCESS_MODE_INHERIT if value else Node.PROCESS_MODE_DISABLED

func _scanned_surface(name_:String,tint:Color,scale_:float)->StandardMaterial3D:
 var m:=_surface(tint,.9)
 var base:="res://assets/pbr/demon_v33/"+name_
 m.albedo_texture=load(base+"_diff.jpg") as Texture2D
 m.normal_enabled=true;m.normal_texture=load(base+"_nor_gl.jpg") as Texture2D;m.normal_scale=.55;m.metallic_specular=.15
 m.roughness_texture=load(base+"_rough.jpg") as Texture2D;m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
 m.uv1_triplanar=true;m.uv1_world_triplanar=true;m.uv1_scale=Vector3.ONE*scale_
 m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 return m
func _surface(c:Color,rough:float)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=c;m.roughness=rough
 return m
func _box(parent:Node3D,loc:Vector3,size:Vector3,m:Material,solid:bool=false,ground:bool=false)->MeshInstance3D:
 var mesh:=BoxMesh.new();mesh.size=size
 var inst:=MeshInstance3D.new();inst.mesh=mesh;inst.material_override=m
 parent.add_child(inst);inst.position=loc
 if solid:
  var body:=StaticBody3D.new();body.collision_layer=7 if ground else 3;body.collision_mask=0
  var collider:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=size;collider.shape=shape
  body.add_child(collider);parent.add_child(body);body.position=loc
 return inst
func _post(parent:Node3D,loc:Vector3,height:float,radius:float,m:Material,tip:float=.12)->MeshInstance3D:
 var mesh:=CylinderMesh.new();mesh.height=height;mesh.bottom_radius=radius;mesh.top_radius=radius*tip;mesh.radial_segments=7
 var inst:=MeshInstance3D.new();inst.mesh=mesh;inst.material_override=m;parent.add_child(inst);inst.position=loc
 return inst
func _label(parent:Node3D,loc:Vector3,txt:String)->void:
 var lab:=Label3D.new();lab.text=txt;lab.font_size=56;lab.pixel_size=.012;lab.modulate=Color(1,.36,.18);lab.outline_size=12;lab.billboard=BaseMaterial3D.BILLBOARD_ENABLED;parent.add_child(lab);lab.position=loc
func _portal(parent:Node3D,title:String)->void:
 for side in [-1,1]:
  _box(parent,Vector3(side*3.7,4.25,0),Vector3(1.6,8.5,2.1),material_rock,true)
  _box(parent,Vector3(side*3.7,3.7,.0),Vector3(.34,6.4,2.18),material_rune)
  _post(parent,Vector3(side*3.7,10.,0),3.4,1.12,material_iron)
 var torus:=TorusMesh.new();torus.inner_radius=2.7;torus.outer_radius=3.65;torus.rings=24;torus.ring_segments=8
 var ring:=MeshInstance3D.new();ring.mesh=torus;ring.material_override=material_iron;parent.add_child(ring);ring.position=Vector3(0,5.7,0);ring.rotation.x=PI/2
 var portal_mesh:=QuadMesh.new();portal_mesh.size=Vector2(5.4,7.7)
 var plane:=MeshInstance3D.new();plane.mesh=portal_mesh;plane.material_override=material_portal;parent.add_child(plane);plane.position=Vector3(0,4.1,.07)
 _label(parent,Vector3(0,10.3,0),title)
 var lamp:=OmniLight3D.new();lamp.light_color=Color(1,.06,.022);lamp.light_energy=2.0;lamp.omni_range=13;lamp.shadow_enabled=false;parent.add_child(lamp);lamp.position=Vector3(0,3.4,2)
func _floor_strip(lo:float,hi:float)->void:
 _box(pocket,Vector3(0,-.5,(hi+lo)*.5),Vector3(2*HALF,1,hi-lo),material_floor,true,true)
# A finite irregular closed rock, with bevelled crown rather than a
# hollow dark spike. Clockwise Godot triangles face outward.
func _rock_triangle(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,outward:Vector3)->void:
 if (c-a).cross(b-a).dot(outward)<0.:
  var swap:=b;b=c;c=swap
 for v in [a,b,c]:
  # Original vertices and face collision remain exact. Guided-only
  # mineral tones on the genuine layered fractured rock emphasize its
  # foot, strata and weathered crown; legacy ignores these colors.
  var h:float=clampf(v.y+.5,0.,1.)
  var pale:float=.78+.16*sin(v.y*18.+v.x*5.+v.z*4.)
  var tone:float=clampf(pale*lerpf(.73,1.,smoothstep(0.,.62,h)),.52,.98)
  st.set_color(Color(tone,tone*.985,tone*.96))
  st.set_uv(Vector2(v.x,v.y));st.add_vertex(v)
func _fractured_rock()->ArrayMesh:
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_smooth_group(0)
 var rings:Array[PackedVector3Array]=[]
 const N:=9
 for row in range(5):
  var yy:float=[-.5,-.35,-.07,.29,.5][row]
  var radius:float=[.94,1.0,.79,.65,.34][row]
  var ring:=PackedVector3Array()
  for i in range(N):
   var a:=TAU*i/N+row*.105
   var mod:=.81+.19*sin(i*4.1+row*1.9)+.12*cos(i*2.4-row*.4)
   var y:=yy+(.041*sin(i*2.1+row*.6) if row>0 else 0.)
   ring.append(Vector3(cos(a)*radius*mod+row*.038,y,sin(a)*radius*mod-row*.024))
  rings.append(ring)
 for row in range(4):
  for i in range(N):
   var n:=(i+1)%N
   var a:Vector3=rings[row][i];var b:Vector3=rings[row+1][i]
   var c:Vector3=rings[row][n];var d:Vector3=rings[row+1][n]
   var outward:Vector3=Vector3(a.x+c.x-.076*row,0.,a.z+c.z+.048*row).normalized()
   _rock_triangle(st,a,b,c,outward);_rock_triangle(st,c,b,d,outward)
 var top:=Vector3(.152,.52,-.096)
 for i in range(N):
  var n:=(i+1)%N
  _rock_triangle(st,top,rings[4][i],rings[4][n],Vector3.UP)
  _rock_triangle(st,Vector3(0,-.5,0),rings[0][i],rings[0][n],Vector3.DOWN)
 st.generate_normals()
 return st.commit()

func _clear_spire_site(t:Transform3D,local_faces:PackedVector3Array)->bool:
 # Preserve the full native 16 patrol locations, not just their center
 # point. Several large enemy rigs plus camera need genuine clearance.
 var q:=Vector2(t.origin.x,t.origin.z);var r:=0.0
 for v in local_faces:
  var at:Vector3=t.basis*v
  r=maxf(r,Vector2(at.x,at.z).length())
 for site in SPAWN_SITES:
  if q.distance_to(site)<r+5.2:return false
 return true

func _index_spire(t:Transform3D,local_faces:PackedVector3Array)->void:
 var q:=Vector2(t.origin.x,t.origin.z);var r:=0.0
 for v in local_faces:
  var at:Vector3=t.basis*v
  r=maxf(r,Vector2(at.x,at.z).length())
 r+=.42
 var entry:=Vector3(q.x,r,q.y)
 for x in range(floori((q.x-r)/8.0),floori((q.x+r)/8.0)+1):
  for z in range(floori((q.y-r)/8.0),floori((q.y+r)/8.0)+1):
   var cell:=Vector2i(x,z)
   if not spire_avoid_grid.has(cell):spire_avoid_grid[cell]=[]
   spire_avoid_grid[cell].append(entry)

func enemy_walkable(p:Vector3)->bool:
 if not legal_position(p):return false
 var q:=_local(p);var cell:=Vector2i(floori(q.x/8.0),floori(q.y/8.0))
 for o:Vector3 in spire_avoid_grid.get(cell,[]):
  if q.distance_squared_to(Vector2(o.x,o.z))<o.y*o.y:return false
 return true

func _build_pocket()->void:
 # Exact rock sections separated by 5.6m gaps; molten channels are recessed.
 _floor_strip(-HALF,-17.8);_floor_strip(-12.2,19.2);_floor_strip(24.8,HALF)
 for z in GAPS:
  lava_channels.append(_box(pocket,Vector3(0,-1.9,z),Vector3(2*HALF,1.0,5.6),material_lava))
  # Low-cost, shadowless localized firelight and hot crack edges.
  for x in [-16.0,16.0]:
   var glow:=OmniLight3D.new();glow.light_color=Color(1,.095,.015);glow.light_energy=1.9;glow.omni_range=16.0;glow.shadow_enabled=false;pocket.add_child(glow);glow.position=Vector3(x,.7,z)
  for x in BRIDGES:
   _box(pocket,Vector3(x,-.5,z),Vector3(10,1,6.2),material_iron,true,true)
   for side in [-1,1]:
    _box(pocket,Vector3(x+side*4.6,.18,z),Vector3(.32,.36,6.3),material_trim,true)
 # Dark flagstone trail with a clear route center. One batched mesh for trim.
 var tile:=BoxMesh.new();tile.size=Vector3(3.1,.13,4.0)
 var mm:=MultiMesh.new();mm.mesh=tile;mm.transform_format=MultiMesh.TRANSFORM_3D
 var tr:Array[Transform3D]=[]
 for z in range(-56,65,4):
  if absf(z-22)<3.3 or absf(z+15)<3.3:continue
  for x in [-1.65,1.65]:tr.append(Transform3D(Basis.IDENTITY,Vector3(x,.07,z)))
 mm.instance_count=tr.size()
 for i in range(tr.size()):mm.set_instance_transform(i,tr[i])
 var path_mesh:=MultiMeshInstance3D.new();path_mesh.multimesh=mm;path_mesh.material_override=material_path;pocket.add_child(path_mesh)
 # Jagged layered basalt fields and perimeter. Batched shared geometry.
 var rock_mesh:=_fractured_rock()
 var rocks:=MultiMesh.new();rocks.mesh=rock_mesh;rocks.transform_format=MultiMesh.TRANSFORM_3D
 var transforms:Array[Transform3D]=[]
 for i in range(108):
  var x:=rng.randf_range(-65,65);var z:=rng.randf_range(-65,65)
  if absf(x)<9 or absf(absf(x)-35)<6 or absf(z-22)<5 or absf(z+15)<5 or (z<-31 and absf(x)<22):continue
  if z>48 and absf(x)<22:continue
  var h:=rng.randf_range(3.5,13.0);var r:=rng.randf_range(.8,3.1)
  transforms.append(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-.13,.13),rng.randf()*TAU,rng.randf_range(-.13,.13))).scaled(Vector3(r,h,r)),Vector3(x,h*.48,z)))
 for side in [-1,1]:
  for z in [51.0,42.0,30.0,14.0,2.0,-7.0,-28.0]:
   var x:float=side*(10.0+rng.randf_range(0.,5.0));var h:=rng.randf_range(4.8,9.0);var r:=rng.randf_range(1.45,2.5)
   transforms.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(r,h,r)),Vector3(x,h*.48,z)))
  for j in range(-64,65,6):
   var h:=rng.randf_range(14,28);var r:=rng.randf_range(4.1,7.5)
   transforms.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(r,h,r)),Vector3(side*68,h*.48,j)))
   transforms.append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(r,h*.48,r)),Vector3(j,h*.23,side*68)))
 # Do not ship visual-only rock ghosts. Each drawn instance has the exact
 # same transformed triangle faces in a single static structural body.
 var local_faces:=rock_mesh.get_faces()
 spire_transforms.clear();spire_avoid_grid.clear()
 for t in transforms:
  if _clear_spire_site(t,local_faces):
   spire_transforms.append(t);_index_spire(t,local_faces)
 rocks.instance_count=spire_transforms.size()
 var faces:=PackedVector3Array()
 for i in range(spire_transforms.size()):
  var t:Transform3D=spire_transforms[i]
  rocks.set_instance_transform(i,t)
  for v in local_faces:faces.append(t*v)
 spire_physics=StaticBody3D.new();spire_physics.name="PhysicalObsidianSpires";pocket.add_child(spire_physics)
 Traversal.set_faces_shape(spire_physics,faces,"demon_basalt_spire")
 spire_faces=faces.size()/3
 var spires:=MultiMeshInstance3D.new();spires.name="BatchedObsidianSpires";spires.multimesh=rocks;spires.material_override=material_spire;pocket.add_child(spires)
 # Glowing fractures branch away from both main molten channels.
 for z in GAPS:
  for side in [-1,1]:
   for i in range(7):
    var xx:float=side*(12.+i*6.0)
    var zz:=float(z)+(1 if i%2==0 else -1)*rng.randf_range(4.,7.)
    var crack:=_box(pocket,Vector3(xx,.025,zz),Vector3(.19,.045,rng.randf_range(2.,4.8)),material_rune)
    crack.rotation.y=rng.randf_range(-.7,.7)
    legacy_fractures.append(crack)
 # Boss arena ring, throne silhouette and flanking monoliths.
 var arena:=TorusMesh.new();arena.inner_radius=10.8;arena.outer_radius=11.1;arena.rings=40;arena.ring_segments=5
 var seal:=MeshInstance3D.new();seal.mesh=arena;seal.material_override=material_rune;pocket.add_child(seal);seal.position=Vector3(0,.15,-48)
 for side in [-1,1]:
  for z in [-37,-48,-59]:
   _post(pocket,Vector3(side*15,6,z),12,1.4,material_trim)
   _box(pocket,Vector3(side*15,1,z),Vector3(1.6,2,1.6),material_rock,true)
 _box(pocket,Vector3(0,.45,-62),Vector3(7,.9,4),material_iron,true)
 _box(pocket,Vector3(0,3.4,-63.5),Vector3(5,5.2,1.2),material_rock,true)
 for side in [-1,1]:_post(pocket,Vector3(side*2.7,5,-63.3),8,1.1,material_trim)
 _label(pocket,Vector3(0,8,-63.5),"DEMON KING ARENA")
 var gate:=Node3D.new();pocket.add_child(gate);gate.position=Vector3(0,0,65);gate.rotation.y=PI
 _portal(gate,"RETURN TO OBSIDIAN CASTLE")
 _label(pocket,Vector3(-8,4.3,49),"DEMON REALM")
 # Floating ash is capped at 48 particles and shadows disabled.
 var crimson:=DirectionalLight3D.new();crimson.rotation_degrees=Vector3(-38,-30,0);crimson.light_color=Color(.98,.53,.38);crimson.light_energy=1.05;crimson.shadow_enabled=false;pocket.add_child(crimson);realm_key_light=crimson
 var ash:=GPUParticles3D.new();ash.amount=48;ash.lifetime=6;ash.visibility_aabb=AABB(Vector3(-36,0,-43),Vector3(72,16,94))
 var proc:=ParticleProcessMaterial.new();proc.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX;proc.emission_box_extents=Vector3(35,7,45);proc.gravity=Vector3(.12,.13,-.05);proc.initial_velocity_min=.05;proc.initial_velocity_max=.3;ash.process_material=proc
 var quad:=QuadMesh.new();quad.size=Vector2(.075,.075)
 var mat:=StandardMaterial3D.new();mat.albedo_color=Color(.84,.29,.15,.66);mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED;quad.material=mat;ash.draw_pass_1=quad
 pocket.add_child(ash);ash.position=Vector3(0,7,7)
 _build_ashen_detail(rock_mesh)

func _build_ashen_detail(rock_mesh:ArrayMesh)->void:
 # Guided-only surface dressing on the existing plane: one instanced
 # draw for irregular flattened rock fragments, less than 10 cm tall.
 # Respect the three bridge road lanes, refuge, patrol spawn clearances,
 # city, portal and glowing trenches. No new collision or route blocker.
 var scatter:=RandomNumberGenerator.new();scatter.seed=103480
 var transforms:Array[Transform3D]=[]
 var colors:Array[Color]=[]
 for i in range(84):
  var side:float=-1. if i%2==0 else 1.
  var x:float=side*scatter.randf_range(6.1,30.0)
  var z:float=scatter.randf_range(-30.0,54.0)
  if absf(z-22.)<4.2 or absf(z+15.)<4.2 or Vector2(x,z).distance_to(Vector2(-5,15))<5.4:continue
  var center:=Vector2(x,z)
  if not legal_position(_p(x,z)):continue
  for j in range(5):
   var offset:=Vector2(scatter.randf_range(-1.6,1.6),scatter.randf_range(-1.4,1.4))
   var q:=center+offset
   if absf(q.x)<4.5 or absf(absf(q.x)-35.)<5.1 or absf(q.y-22.)<3.5 or absf(q.y+15.)<3.5 or q.distance_to(Vector2(-5,15))<5.1:continue
   var r:float=scatter.randf_range(.12,.48)
   var h:float=scatter.randf_range(.045,.14)
   var shape:=Basis(Vector3.UP,scatter.randf()*TAU).scaled(Vector3(r,h,r*scatter.randf_range(.57,1.25)))
   transforms.append(Transform3D(shape,Vector3(q.x,h*.28,q.y)))
   var tone:float=scatter.randf_range(.63,1.)
   colors.append(Color(tone,tone*.96,tone*.92))
 var mm:=MultiMesh.new();mm.mesh=rock_mesh;mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;mm.instance_count=transforms.size()
 mm.set_meta("authored_transforms",transforms)
 for i in range(transforms.size()):
  mm.set_instance_transform(i,transforms[i]);mm.set_instance_color(i,colors[i])
 ashen_ground_debris=MultiMeshInstance3D.new();ashen_ground_debris.name="AshenGroundFragments";ashen_ground_debris.multimesh=mm
 var grit:StandardMaterial3D=material_spire.duplicate();grit.albedo_color=Color(.52,.49,.48);grit.vertex_color_use_as_albedo=true;grit.normal_enabled=false;grit.roughness_texture=null;grit.normal_texture=null
 ashen_ground_debris.material_override=grit;ashen_ground_debris.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 pocket.add_child(ashen_ground_debris);ashen_ground_debris.hide()
 # Replace the 28 straight thin legacy bars with branching, tapering,
 # world-space fractures. Hot core and dark cooled edge share one surface;
 # all are flush visual details above the legal existing ground.
 var cracks:=SurfaceTool.new();cracks.begin(Mesh.PRIMITIVE_TRIANGLES)
 for z in GAPS:
  for side in [-1.,1.]:
   for i in range(7):
    var x:float=side*(12.+i*6.)
    var start:=Vector2(x,float(z)+(1. if i%2==0 else -1.)*scatter.randf_range(3.4,5.2))
    var direction:=Vector2(scatter.randf_range(-.55,.55),signf(start.y-float(z))).normalized()
    var prev:=start
    var count:int=scatter.randi_range(4,7)
    for seg in range(count):
     var f:float=1.-float(seg)/count
     var next:Vector2=prev+direction*scatter.randf_range(.48,1.05)+Vector2(scatter.randf_range(-.30,.30),scatter.randf_range(-.18,.18))
     _append_ashen_crack(cracks,prev,next,.14*f+.015)
     if seg==2:
      var branch:Vector2=next+Vector2(side*scatter.randf_range(.65,1.15),direction.y*.68)
      _append_ashen_crack(cracks,next,branch,.045)
     prev=next
 var cm:=StandardMaterial3D.new();cm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;cm.vertex_color_use_as_albedo=true;cm.cull_mode=BaseMaterial3D.CULL_DISABLED
 ashen_fracture_batch=MeshInstance3D.new();ashen_fracture_batch.name="AshenFractureBranches";ashen_fracture_batch.mesh=cracks.commit();ashen_fracture_batch.material_override=cm;ashen_fracture_batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 pocket.add_child(ashen_fracture_batch);ashen_fracture_batch.hide()
 # Flowing incandescent channels: stable fractured cooled crust and
 # slower moving heat variation; no extra particles, lights, or geometry.
 ashen_lava_material=ShaderMaterial.new()
 var lava:=Shader.new()
 lava.code="""shader_type spatial; render_mode unshaded,cull_disabled;
 float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
 float noise2(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1)),f.x),f.y);}
 void fragment(){
 vec2 p=UV*vec2(52.,6.);p.y+=TIME*.16;
 float v=noise2(p)*.61+noise2(p*2.1)*.28+noise2(p*5.7)*.11;
 float edge=abs(v-.43); float heat=1.-smoothstep(.018,.13,edge);
 float core=1.-smoothstep(.006,.045,edge);
 float pulse=.77+.23*noise2(p*.6+vec2(TIME*.1,0.));
 vec3 crust=mix(vec3(.032,.018,.022),vec3(.14,.049,.024),smoothstep(.23,.51,v));
 vec3 molten=mix(vec3(.96,.13,.008),vec3(1.,.64,.065),core)*pulse;
 ALBEDO=mix(crust,molten,heat);EMISSION=molten*heat*.65;
 }"""
 ashen_lava_material.shader=lava

func _append_ashen_crack(st:SurfaceTool,a:Vector2,b:Vector2,width:float)->void:
 var n:Vector2=(b-a).normalized().orthogonal()
 var p:Array[Vector2]=[a-n*width,a+n*width,b+n*width*.7,b-n*width*.7]
 var dark:=Color(.045,.015,.013)
 for i in [0,1,2,0,2,3]:
  st.set_color(dark);st.set_normal(Vector3.UP);st.add_vertex(Vector3(p[i].x,.021,p[i].y))
 var core:float=width*.38
 p=[a-n*core,a+n*core,b+n*core*.50,b-n*core*.50]
 for i in [0,1,2,0,2,3]:
  st.set_color(Color(1.,.16+.28*float(i%2),.016));st.set_normal(Vector3.UP);st.add_vertex(Vector3(p[i].x,.027,p[i].y))

func _build_city()->void:
 # Reuse the game's detailed PBR Gothic masonry assembly. Its meshes are
 # material-batched; walls and towers have real collision and an open gate.
 city_root=preload("res://world/fortress_builder.gd").new()
 city_root.name="DemonRoyalCity"
 add_child(city_root)
 city_root.initialize(self,CENTER+Vector2(0,-46),CENTER+Vector2(0,-22),false)
 city_root.paving(0,0,46,34)
 city_root.gate(15.,1.0)
 city_root.title_sign("THE OBSIDIAN THRONE",Vector3(0,11.0,17.2))
 for side in [-1.0,1.0]:
  city_root.curtain(Vector2(side*6.0,15),Vector2(side*24,15),7.5)
  city_root.curtain(Vector2(side*24,15),Vector2(side*24,-18),7.5)
  city_root.tower(side*24,15,.82)
  city_root.tower(side*24,-18,.9)
  # Barrack frontage and covered open merchant stalls flank the public lane.
  for z in [7.8,.4]:
   city_root.box(Vector3(side*11.5,.55,z),Vector3(3.2,1.1,2.1),"wall",true)
   for off in [-1.4,1.4]:
    city_root.box(Vector3(side*11.5+off,2,z-1.),Vector3(.25,3.7,.25),"trim")
   city_root.box(Vector3(side*11.5,3.5,z),Vector3(3.8,.22,2.6),"cloth")
   city_root.box(Vector3(side*11.5,3.0,z+1.4),Vector3(3.6,.54,.1),"cloth")
  for z in [-5.,5.]:
   city_root.box(Vector3(side*18.,4.,z),Vector3(5.0,8.0,7.0),"wall",true)
   city_root.box(Vector3(side*18.,8.3,z),Vector3(5.6,.6,7.8),"roof")
   city_root.box(Vector3(side*15.4,4.5,z),Vector3(.07,3.5,1.2),"glass")
  city_root.lamp(Vector3(side*5.,0,12),false)
  city_root.lamp(Vector3(side*5.,0,-5),false)
  city_root.box(Vector3(side*5.2,6.,12),Vector3(1.8,4.8,.1),"cloth")
  city_root.box(Vector3(side*5.2,8.5,12),Vector3(2.05,.19,.25),"gold")
 city_root.curtain(Vector2(-24,-18),Vector2(24,-18),7.5)
 city_root.title_sign("ROYAL ARMY PLAZA",Vector3(11.5,4.1,8.5))
 city_root.finish()
