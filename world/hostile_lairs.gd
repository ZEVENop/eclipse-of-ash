extends Node3D
## Physically continuous, carved rock lairs outside sanctuaries. The actual
## terrain remains the floor; solid shell collision and open arch mouths.
var realm:Node3D
var entrances:Array[Vector3]=[]
var goblins:Array[Vector3]=[]
var dragon_point:=Vector3.ZERO
var dragon_points:Array[Vector3]=[]
var goblin_king_point:=Vector3.ZERO
var visible_roots:Array[Node3D]=[]
var lair_mass_centers:Array[Vector3]=[]
var lair_mass_radii:Array[float]=[]
const DRAGON_CENTER:=Vector2(-247,122)
const GOBLIN_CENTER:=Vector2(-142,-116)
const FROST_CENTER:=Vector2(125,174)
const ONYX_CENTER:=Vector2(260,185)
const EMERALD_CENTER:=Vector2(245,-300)
var material:StandardMaterial3D
var shell_material:ShaderMaterial

func build(owner:Node3D)->void:
 realm=owner
 material=StandardMaterial3D.new()
 material.albedo_color=Color(.40,.39,.43)
 material.roughness=.95
 material.cull_mode=BaseMaterial3D.CULL_DISABLED
 material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 if ResourceLoader.exists("res://assets/sky/rock.jpg"):material.albedo_texture=load("res://assets/sky/rock.jpg")
 shell_material=_make_shell_material()
 _cave(_expanded_center(DRAGON_CENTER,-PI/2.0),23.5,32.0,21.5,true,-PI/2.0,"EMBER DRAGON HOLLOW")
 _cave(GOBLIN_CENTER,5.2,10.5,5.6,false,0.0,"GIANT GOBLIN CHIEF’S DEN")
 _cave(_expanded_center(FROST_CENTER,2.39),23.5,32.0,21.5,true,2.39,"FROST WYVERN HOLLOW")
 _cave(_expanded_center(ONYX_CENTER,PI),23.5,32.0,21.5,true,PI,"BLACK ONYX DRAGON HOLLOW")
 _cave(_expanded_center(EMERALD_CENTER,0.0),23.5,32.0,21.5,true,0.0,"ABANDONED HOLLOW")

func _expanded_center(center:Vector2,yaw:float)->Vector2:
 # Width/height expanded for colossal wings, depth enlarged by 8 m inward.
 # World-space existing mouth remains at the original mapped route endpoint.
 var offset:=Vector3(0,0,-17.0).rotated(Vector3.UP,yaw)
 return center+Vector2(offset.x,offset.z)

func _point(x:float,z:float)->Vector3:
 return Vector3(x,realm.height_at(x,z),z)

func _rotate_point(center:Vector2,x:float,z:float,yaw:float)->Vector3:
 var d:=Vector3(x-center.x,0,z-center.y).rotated(Vector3.UP,yaw)
 return _point(center.x+d.x,center.y+d.z)

func _make_shell_material()->ShaderMaterial:
 # Use the same world-projected stone and ground texture palette as the
 # surrounding terrain. No stitched XY UVs stretching across a rock face.
 var shader:=Shader.new()
 shader.code="""shader_type spatial;
 render_mode cull_disabled;
 uniform sampler2D rock_tex: source_color, repeat_enable, filter_linear_mipmap;
 uniform sampler2D ground_tex: source_color, repeat_enable, filter_linear_mipmap;
 varying vec3 world_pos;
 varying vec3 world_normal;
 varying vec4 rock_weights;
 void vertex(){
  world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
  world_normal=normalize(mat3(MODEL_MATRIX)*NORMAL);
  rock_weights=COLOR;
 }
 void fragment(){
  vec3 n=normalize(world_normal);
  vec3 w=pow(abs(n),vec3(3.)); w/=max(w.x+w.y+w.z,.0001);
  vec3 p=world_pos*.38;
  vec3 rock=texture(rock_tex,p.zy).rgb*w.x+texture(rock_tex,p.xz).rgb*w.y+texture(rock_tex,p.xy).rgb*w.z;
  vec3 earth=texture(ground_tex,world_pos.xz*.32).rgb;
  float strata=.83+.17*sin(world_pos.y*.91+rock.r*6.0+world_pos.x*.11);
  vec3 stone=(rock*vec3(.41,.46,.56)+vec3(.026,.029,.042))*strata;
  vec3 moss=mix(vec3(.105,.16,.092),vec3(.155,.235,.12),smoothstep(.22,.60,earth.r))*(.50+earth.r*1.28);
  float bank=min(.92,rock_weights.r*(.55+.45*abs(n.y)));
  ALBEDO=mix(stone,moss,bank)*rock_weights.g;
  EMISSION=ALBEDO*.045;
  ROUGHNESS=.94; SPECULAR=.19;
 }
 """
 var m:=ShaderMaterial.new();m.shader=shader
 m.set_shader_parameter("rock_tex",load("res://assets/sky/rock.jpg"))
 m.set_shader_parameter("ground_tex",load("res://assets/sky/earth.jpg"))
 return m

func _ring(center:Vector2,z:float,width:float,height:float,outer:bool,idx:int,yaw:float,total:int,dragon:bool)->Array:
 var r:Array[Vector3]=[]
 var floor:=_rotate_point(center,center.x,z,yaw).y
 var section:=float(idx)/maxf(1.0,float(total))
 var shoulder:=((5.5+width*.23) if dragon else 2.0) if outer else 0.0
 var front_shift:float=(2.0 if dragon else .5)*(1.0-smoothstep(0.,.18,section)) if outer else 0.0
 var ww:=width+shoulder
 var hh:=height+(width*.25+1.8 if outer else 0.)
 # Feet of both shell skins stay below the exact existing ground triangles
 # across their full length, including the original pad-to-meadow grade.
 var lo:=_rotate_point(center,center.x-ww-1.8,z+front_shift,yaw)
 lo.y=minf(lo.y,floor)-3.0;r.append(lo)
 for j in range(25):
  var t:=PI-PI*float(j)/24.0
  var swell:=sin(t)
  var rough:=sin(float(idx)*.81+j*2.17)+.46*cos(j*3.03-float(idx)*1.14)
  var rock:=rough*(1.1 if outer and dragon else (.38 if outer else .26))
  if outer and dragon:
   # Broad diagonal strata and lopsided spurs disrupt the pipe-like profile.
   # Extra exterior thickness keeps every spur outside the original cavity.
   rock+=1.4*sin(float(idx)*.51+t*3.7)+.7*cos(float(idx)*.64-t*7.)
  var x:=center.x+cos(t)*(ww+rock)
  # Unequal ridges follow geology, not regular cylinders. Only the exterior
  # shoulders fan out; the dragon's full interior clearance is untouched.
  var local_z:=z+front_shift*(.8+.3*cos(t*4.0))
  if outer:local_z+=rough*.48
  elif dragon:local_z+=rough*.25
  var q:=_rotate_point(center,x,local_z,yaw)
  var base:=q.y
  q.y=lerpf(base,floor,smoothstep(.0,.35,swell)) + (1.65 if not outer else 1.30)+swell*(hh+rock)
  if outer and dragon:
   q.y+=swell*(2.2*sin(float(idx)*.33+t*2.2)+.9*cos(float(idx)*.78-t*5.))
  if outer and j in [0,24]:q.y=base+.45
  r.append(q)
 var hi:=_rotate_point(center,center.x+ww+1.8,z+front_shift,yaw)
 hi.y=minf(hi.y,floor)-3.0;r.append(hi)
 return r

func _v(st:SurfaceTool,p:Vector3,moss:float,lightness:float)->void:
 st.set_color(Color(moss,lightness,0,1))
 st.set_uv(Vector2(p.x,p.z)*.32)
 st.add_vertex(p)

func _quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,bank0:float=0.,bank1:float=0.,lightness:float=1.0,angular:bool=false)->void:
 var pts:=[a,b,c,d]
 for i in [0,1,2,0,2,3]:
  _v(st,pts[i],bank0 if (i==0 or (i==3 if angular else i==1)) else bank1,lightness)

func _bank(j:int,count:int)->float:
 # Ground contact carries the exact adjacent turf palette; exposed faces
 # remain rugged stone and occasional subtle top moss.
 var edge:=minf(float(j),float(count-1-j))
 return 1.0-smoothstep(0.,4.,edge)

func _talus(st:SurfaceTool,center:Vector2,yaw:float,offset:Vector2,radius:Vector2,height:float,seed:int)->void:
 # Buried irregular stone shoulders, same world texture/collider as cavern.
 # Broad merging bases and offset strata are natural slopes, not box props.
 var rng:=RandomNumberGenerator.new();rng.seed=seed
 var rings:Array=[]
 var n:=11
 var az:float=rng.randf_range(-.5,.5)
 var peak:=Vector2(rng.randf_range(-.24,.24),rng.randf_range(-.22,.22))*radius
 var roof:=_rotate_point(center,center.x+offset.x,center.y+offset.y,yaw)
 for k in range(5):
  var ring:Array[Vector3]=[]
  var t:float=[0.,.19,.43,.72,.91][k]
  var r:float=[1.,.92,.70,.48,.21][k]
  for j in range(n):
   var theta:=float(j)*TAU/float(n)+az+.12*sin(float(k)*.8+float(j)*1.9)
   var scatter:=.82+.33*rng.randf()
   var v:=Vector2(cos(theta),sin(theta))*radius*r*scatter+peak*t
   var p:=_rotate_point(center,center.x+offset.x+v.x,center.y+offset.y+v.y,yaw)
   if k==0:p.y-=2.0
   else:p.y=lerpf(p.y,roof.y,.65*t)+height*t*(.83+.30*rng.randf())
   ring.append(p)
  rings.append(ring)
 for k in range(rings.size()-1):
  for j in range(n):
   var next:=(j+1)%n
   _quad(st,rings[k][j],rings[k][next],rings[k+1][next],rings[k+1][j],1.-smoothstep(0.,2.3,float(k)),1.-smoothstep(0.,2.3,float(k+1)),.89+.13*rng.randf())
 var cap:=_rotate_point(center,center.x+offset.x+peak.x,center.y+offset.y+peak.y,yaw);cap.y=roof.y+height
 for j in range(n):
  for p in [rings[-1][j],rings[-1][(j+1)%n],cap]:_v(st,p,0.,.93)

func _cave(center:Vector2,width:float,depth:float,height:float,dragon:bool,yaw:float,title:String)->void:
 var lair:=Node3D.new()
 lair.name=title
 add_child(lair);visible_roots.append(lair)
 lair_mass_centers.append(_rotate_point(center,center.x,center.y,yaw))
 lair_mass_radii.append(Vector2(width+(24.0 if dragon else 4.0),depth+(18.0 if dragon else 4.0)).length())
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 st.set_smooth_group(-1)
 var inner:Array=[];var outer:Array=[]
 var sections:=16 if dragon else 10
 for i in range(sections+1):
  var z:=center.y+depth-float(i)*2.0*depth/sections
  var w:=width*(.86+.22*sin(PI*float(i)/sections))
  var h:=height*(.92+.20*sin(PI*float(i)/sections))
  inner.append(_ring(center,z,w,h,false,i,yaw,sections,dragon))
  outer.append(_ring(center,z,w,h,true,i,yaw,sections,dragon))
 var count:int=inner[0].size()
 for i in range(sections):
  for j in range(count-1):
   _quad(st,inner[i][j],inner[i+1][j],inner[i+1][j+1],inner[i][j+1],0.,0.,.78)
   _quad(st,outer[i][j],outer[i][j+1],outer[i+1][j+1],outer[i+1][j],_bank(j,count),_bank(j+1,count),1.0,true)
  # Stitch the two buried feet along their entire run. Do not add a floor
  # across the clear corridor: the existing terrain is the real floor.
  _quad(st,inner[i][0],outer[i][0],outer[i+1][0],inner[i+1][0],1.,1.)
  _quad(st,outer[i][count-1],inner[i][count-1],inner[i+1][count-1],outer[i+1][count-1],1.,1.)
 # A multilayer weathered headwall, not a single flat annular polygon.
 # Progressively rounded angular rock facets continue the exterior ridge.
 # Only the annulus is sculpted; interior mouth clearance remains unchanged.
 var facade:Array=inner[0]
 var outward:=Vector3(0,0,1).rotated(Vector3.UP,yaw)
 for k in range(1,5):
  var t:=float(k)/4.0
  var face:Array[Vector3]=[]
  for j in range(count):
   var a:Vector3=inner[0][j]
   var b:Vector3=outer[0][j]
   var q:=a.lerp(b,t)
   var crest:=sin(PI*t)*(3.8+1.85*sin(j*1.39+k*.73)+.75*cos(j*2.13-k*.9)) if dragon else sin(PI*t)*.65
   q+=outward*crest
   if j==0 or j==count-1:q.y=minf(q.y,realm.height_at(q.x,q.z)-2.0)
   face.append(q)
  for j in range(count-1):
   var tint:=.96+.13*sin(j*.91+k*1.38)
   _quad(st,facade[j],facade[j+1],face[j+1],face[j],_bank(j,count)*maxf(0.,t-.25),_bank(j,count)*t,tint)
  facade=face
 # The closed interior rear curves back into the mountain instead of a flat
 # triangular grey cap. The same collider includes the whole rear.
 var previous:Array=inner[-1]
 for k in range(1,4):
  var t:=float(k)/3.
  var ring:=_ring(center,center.y-depth-(5.8 if dragon else 1.5)*t,width*.86*(1.0-.87*t),height*.92*(1.0-.91*t),false,sections+k,yaw,sections+3,dragon)
  for j in range(count-1):
   _quad(st,previous[j],ring[j],ring[j+1],previous[j+1],0.,0.,.78)
  previous=ring
 var rear:=_rotate_point(center,center.x,center.y-depth-(7.0 if dragon else 2.0),yaw);rear.y-=2.4
 for j in range(count-1):
  for v in [previous[j],previous[j+1],rear]:_v(st,v,0.,.78)
 # Outer mountain tapers down over extra distance in the real terrain.
 # Every end point is buried so no flat square seam, exposed underside or
 # independent visual-only shell can be penetrated.
 previous=outer[-1]
 var taper_length:=17.0 if dragon else 4.5
 for k in range(1,6):
  var t:=float(k)/5.
  var ring:Array[Vector3]=_ring(center,center.y-depth-taper_length*t,width*.86*(1.0-.55*t),height*.92*(1.0-t),true,sections+k,yaw,sections+5,dragon)
  for j in range(count):
   var ground:float=realm.height_at(ring[j].x,ring[j].z)
   ring[j].y=lerpf(ring[j].y,ground-2.0,smoothstep(.32,1.,t))
  for j in range(count-1):
   _quad(st,previous[j],previous[j+1],ring[j+1],ring[j],maxf(_bank(j,count),smoothstep(.35,1.,t)),maxf(_bank(j+1,count),smoothstep(.35,1.,t)),1.,true)
  previous=ring
 # The terminal arch is wholly below the terrain. Close it too so the
 # backing stone is continuous if the terrain grade changes later.
 var tail:=_rotate_point(center,center.x,center.y-depth-taper_length,yaw);tail.y-=3.5
 for j in range(count-1):
  for v in [previous[j],previous[j+1],tail]:_v(st,v,1.,1.)
 if dragon:
  # Asymmetrical stone shoulders connect the headwall into the surrounding
  # slopes. Each rock extends down into the real ground; each preserves the
  # clear boss corridor (inner ±20 metres) and is collidable.
  _talus(st,center,yaw,Vector2(-width*1.43,depth-1.0),Vector2(10.2,13.5),12.0,411)
  _talus(st,center,yaw,Vector2(width*1.52,depth-5.5),Vector2(10.4,17.2),15.8,552)
  _talus(st,center,yaw,Vector2(-width*1.52,depth-21.0),Vector2(11.3,16.5),18.8,427)
  _talus(st,center,yaw,Vector2(width*1.51,depth-25.0),Vector2(10.3,15.0),12.9,567)
  _talus(st,center,yaw,Vector2(-width*1.41,-depth+12.0),Vector2(10.2,16.8),16.5,439)
  _talus(st,center,yaw,Vector2(width*1.43,-depth+4.0),Vector2(9.8,18.5),13.2,579)
 st.index();st.generate_normals()
 var mesh:=MeshInstance3D.new();mesh.name="ContinuousRockMass";mesh.mesh=st.commit();mesh.material_override=shell_material;lair.add_child(mesh)
 var body:=StaticBody3D.new();body.name="SolidLairRock";body.collision_layer=3;body.collision_mask=0;lair.add_child(body)
 var shape:=CollisionShape3D.new();var tri:=mesh.mesh.create_trimesh_shape();tri.backface_collision=true;shape.shape=tri;body.add_child(shape)
 var entrance:=_rotate_point(center,center.x,center.y+depth+1.5,yaw);entrances.append(entrance)
 # A physical off-road plaque rather than a screen-filling floating label.
 var sign:=MeshInstance3D.new()
 var sign_mesh:=BoxMesh.new();sign_mesh.size=Vector3(2.5,.52,.12);sign.mesh=sign_mesh
 var sign_mat:=StandardMaterial3D.new();sign_mat.albedo_color=Color(.19,.15,.11);sign_mat.roughness=.92
 sign.material_override=sign_mat;lair.add_child(sign)
 sign.global_position=_rotate_point(center,center.x+width*.87,center.y+depth+2.0,yaw)+Vector3.UP*1.24
 sign.rotation.y=yaw
 var label:=Label3D.new();label.text=title
 label.font_size=31;label.pixel_size=.0021;label.modulate=Color(.93,.68,.37)
 sign.add_child(label);label.position=Vector3(0,0,.075)
 # Embedded torch braziers along sides, not in the doorway or walkable center.
 for idx in range(3):
  var p:=_rotate_point(center,center.x+width*.74*(-1 if idx%2==0 else 1),center.y+depth-4.5-idx*depth*.57,yaw)
  var lamp:=OmniLight3D.new();lamp.light_color=Color(1,.40,.13) if dragon else Color(.25,.85,.32)
  lamp.light_energy=2.5;lamp.omni_range=13.0;lamp.shadow_enabled=false;lair.add_child(lamp);lamp.global_position=p+Vector3.UP*1.6
  var pedestal:=MeshInstance3D.new()
  var base:=CylinderMesh.new();base.top_radius=.26;base.bottom_radius=.37;base.height=1.16;base.radial_segments=8
  pedestal.mesh=base;pedestal.material_override=material;lair.add_child(pedestal);pedestal.global_position=p+Vector3.UP*.58
  var bowl:=MeshInstance3D.new();var bm:=CylinderMesh.new();bm.top_radius=.41;bm.bottom_radius=.22;bm.height=.25;bm.radial_segments=10
  bowl.mesh=bm;bowl.material_override=material;lair.add_child(bowl);bowl.global_position=p+Vector3.UP*1.24
  var glow:=StandardMaterial3D.new();glow.albedo_color=lamp.light_color;glow.emission_enabled=true;glow.emission=lamp.light_color;glow.emission_energy_multiplier=1.8
  for j in range(3):
   var g:=CylinderMesh.new();g.top_radius=.008;g.bottom_radius=.12;g.height=.39+.09*j;g.radial_segments=7
   var flame:=MeshInstance3D.new();flame.mesh=g;flame.material_override=glow;lair.add_child(flame)
   flame.global_position=p+Vector3(.13*cos(j*TAU/3.0),1.47+.06*j,.13*sin(j*TAU/3.0))
 if dragon:
  var chamber:=OmniLight3D.new();chamber.light_color=Color(1.0,.25,.14) if title.begins_with("EMBER") else (Color(.63,.15,.90) if title.begins_with("BLACK ONYX") else Color(.62,.82,1.0))
  chamber.light_energy=5.5;chamber.omni_range=38.0;chamber.shadow_enabled=false
  lair.add_child(chamber);chamber.global_position=_rotate_point(center,center.x-width*.7,center.y-depth*.28,yaw)+Vector3.UP*7.5
  var fill:=OmniLight3D.new();fill.light_color=Color(.55,.18,.38) if title.begins_with("EMBER") else (Color(.32,.15,.85) if title.begins_with("BLACK ONYX") else Color(.75,.86,1.0))
  fill.light_energy=4.5;fill.omni_range=38.0;fill.shadow_enabled=false
  lair.add_child(fill);fill.global_position=_rotate_point(center,center.x+width*.56,center.y+2.0,yaw)+Vector3.UP*6.0
  var dp:=_rotate_point(center,center.x,center.y-depth*.35,yaw)
  dragon_points.append(dp)
  if dragon_points.size()==1:dragon_point=dp
 else:
  goblin_king_point=_rotate_point(center,center.x,center.y-depth*.45,yaw)
  for v in [Vector2(-2.7,4.8),Vector2(2.7,4.4),Vector2(-2.6,-1.5),Vector2(2.6,-1.5)]:
   goblins.append(_rotate_point(center,center.x+v.x,center.y+v.y,yaw))

func map_pins()->Array:
 if entrances.size()<5:return []
 return [
  {"name":"Ember Dragon Hollow · Lv. 6","roster_id":"ember_dragon_fire_dragon","x":entrances[0].x,"z":entrances[0].z,"poi":"dragon"},
  {"name":"Giant Goblin Chief's Den · Lv. 5","roster_id":"giant_goblin_chief","x":entrances[1].x,"z":entrances[1].z,"poi":"boss"},
  {"name":"Frost Wyvern Hollow · Lv. 6","roster_id":"frost_wyvern_ice_dragon","x":entrances[2].x,"z":entrances[2].z,"poi":"dragon"},
  {"name":"Black Onyx Dragon Hollow · Lv. 7","roster_id":"black_onyx_dragon","x":entrances[3].x,"z":entrances[3].z,"poi":"dragon"},
  {"name":"Abandoned Hollow","x":entrances[4].x,"z":entrances[4].z,"poi":"camp"},
  {"name":"War of the Eclipse Hosts","x":-172.0,"z":95.0,"poi":"boss"}
 ]

func update_visibility(camera:Vector3)->void:
 for i in range(visible_roots.size()):
  visible_roots[i].visible=camera.distance_to(lair_mass_centers[i])<lair_mass_radii[i]+105.0
