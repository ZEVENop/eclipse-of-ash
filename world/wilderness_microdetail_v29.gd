extends Node3D
## Deterministic viewer-near micro-scattering on actual 4 m physical terrain.
## One GPU instanced draw per species, no transparent billboard, particles,
## physics body or node per plant. 8 m patch cache and budgeted CPU sampling.
const PATCH:=8.0
const PER_CELL:=16
const CELLS_PER_TICK:=3
const GROUND=preload("res://world/ground_detail_v24.gd")
var stream:Node3D
var center:=Vector2i(999999,999999)
var cache:Dictionary={}
var pending:Array[Vector2i]=[]
var wanted:Dictionary={}
var nodes:Array[MultiMeshInstance3D]=[]
var mats:Array[ShaderMaterial]=[]
var player:=Vector3.ZERO
var radius:int=3
var active:=false
var rebuild_count:=0
var total_instances:=0
var largest_tick_us:=0
var generation_tick_us:=0
var dirty:=false
var quality:String="medium"
var central_grove:=false

func build(owner:Node3D)->void:
 stream=owner;name="NearWildernessMicrodetail"
 var pebble:Mesh=_pebbles()
 var herb:Mesh=_heath()
 for i in range(3):
  var m:=MultiMesh.new();m.transform_format=MultiMesh.TRANSFORM_3D;m.mesh=[GROUND.grass(),herb,pebble][i]
  var n:=MultiMeshInstance3D.new();n.name=["LocalTussockGrass","LocalHeather","LocalStoneLitter"][i];n.multimesh=m
  var mat:=_material(i);n.material_override=mat;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  add_child(n);nodes.append(n);mats.append(mat)
 hide()

func _material(species:int)->ShaderMaterial:
 var sh:=Shader.new()
 sh.code="""shader_type spatial;
render_mode cull_disabled;
uniform vec3 viewer;
uniform float inner_distance=18.0;
uniform float outer_distance=24.0;
uniform bool foliage=true;
varying float brightness;
void vertex(){
 vec3 origin=MODEL_MATRIX[3].xyz;
 float d=length(origin.xz-viewer.xz);
 float fade=1.0-smoothstep(inner_distance,outer_distance,d);
 VERTEX*=fade;
 if(foliage){ VERTEX.x+=sin(TIME*1.35+origin.x*.73+origin.z*.31)*VERTEX.y*.105; VERTEX.z+=cos(TIME*1.02+origin.z*.62)*VERTEX.y*.047; }
 brightness=.84+.16*sin(origin.x*2.13+origin.z*1.37)*sin(origin.z*.63-origin.x*.51);
}
void fragment(){ ALBEDO=COLOR.rgb*brightness; ROUGHNESS=.96; SPECULAR=.16; }
"""
 var mat:=ShaderMaterial.new();mat.shader=sh;mat.set_shader_parameter("foliage",species!=2);return mat

func _heath()->ArrayMesh:
 # Low scrub with five small broad, bent leaves per sprig. A few pale
 # purple flower tips make the moor look inhabited without new light draws.
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for j in range(6):
  var a:float=float(j)*2.39996;var f:=Vector3(cos(a),0,sin(a));var h:float=.25+.055*float(j%4)
  for k in range(4):
   var u:float=float(k)/4.0
   var p:Vector3=f*(.07+.15*u)+Vector3.UP*(h*u)
   var ang:float=a+(-1.0 if k%2==0 else 1.0)*1.05
   var side:=Vector3(cos(ang),0,sin(ang));var tip:=p+side*(.13-.055*u)+Vector3.UP*.055
   var c:=p.lerp(tip,.52)+Vector3.UP*.012
   var width:=Vector3(-side.z,0,side.x)*(.040-.014*u)
   for q in [p,c-width,c,p,c,c+width,c-width,tip,c,c,tip,c+width]:
    st.set_color(Color(.13,.24,.094).lerp(Color(.34,.40,.20),u));st.add_vertex(q)
  var base:=f*.21+Vector3.UP*h
  if j%2==0:
   for k in range(3):
    var theta:float=float(k)*TAU/3.
    var side:=Vector3(cos(theta),0,sin(theta))*.032
    var tip:=base+side+Vector3.UP*.045
    for q in [base,tip+Vector3.UP*.023,tip-side*.85,base,tip-side*.85,tip+side*.65]:
     st.set_color(Color(.53,.43,.64));st.add_vertex(q)
 st.generate_normals();return st.commit()

func _pebbles()->ArrayMesh:
 # Four asymmetric weathered small stones in a single mesh, visual only
 # (entirely below foot-height, no false stepping/collision expectations).
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(4):
  var a:float=float(i)*2.39996;var c:=Vector3(cos(a),0,sin(a))*(.12+.08*float(i%3))
  var sides:=7
  var r:float=.075+.026*float(i%4);var h:float=.065+.018*float(i%3)
  var top:=c+Vector3(.01,h,-.01)
  for k in range(sides):
   var u:float=TAU*float(k)/float(sides);var v:float=TAU*float(k+1)/float(sides)
   var p:=c+Vector3(cos(u)*r*(.85+.1*sin(u*4.)),.014,sin(u)*r*.72)
   var q:=c+Vector3(cos(v)*r*(.85+.1*sin(v*4.)),.018,sin(v)*r*.72)
   for vtx in [p,top,q]:
    st.set_color(Color(.27,.29,.31)*(.91+.12*float(i%3)+.04*sin(u*5.)));st.add_vertex(vtx)
 st.generate_normals();return st.commit()

func configure(level:String)->void:
 quality=level;central_grove=false;radius=2 if level=="low" else (4 if level=="high" else 3)
 for m in mats:
  m.set_shader_parameter("inner_distance",PATCH*float(radius)-6.0)
  m.set_shader_parameter("outer_distance",PATCH*float(radius)-.45)
 center=Vector2i(999999,999999);cache.clear();pending.clear();wanted.clear();dirty=true;active=false;hide()
 for n in nodes:n.multimesh.instance_count=0
 total_instances=0

func _deactivate()->void:
 if not active:return
 active=false;hide();cache.clear();wanted.clear();pending.clear()
 for n in nodes:n.multimesh.instance_count=0
 total_instances=0;dirty=false;center=Vector2i(999999,999999)

func _grove_region(x:float,z:float)->bool:
 if not "LAIR_PADS" in stream.realm:return false
 if maxf(absf(x),absf(z))>391.0:return false
 # Existing game has an authored fern/grass ring around the lairs.
 # Fill the bare spaces between those large clumps, never inside a den,
 # the safe settlement areas, physical roads or the main castle.
 for at:Vector2 in stream.realm.LAIR_PADS:
  var d:float=Vector2(x,z).distance_to(at)
  if d>=57.0 and d<=122.0:return true
 return false

func _grove_ground(x:float,z:float)->bool:
 if not _grove_region(x,z):return false
 var r:Node3D=stream.realm
 if r.is_hamlet_pad(x,z) or r.is_lord_arena_pad(x,z):return false
 if absf(x-r.path_x(z))<maxf(r.pavement_half(z),r.plaza_pavement_half(z))+2.0:return false
 if r.terrain_fill._on_trail(x,z) or r.terrain_fill._near_branch(x,z,.80):return false
 if is_finite(r.water_surface_at(x,z)) or is_finite(r.bridge_surface_at(x,z)):return false
 return true

func _mode(p:Vector3)->int:
 if stream._valid(stream._key(p)):
  return 1 if absf(p.y-stream.height_at(p.x,p.z))<14.0 else 0
 if quality=="low" or not _grove_region(p.x,p.z):return 0
 # Keep the central fill a visual luxury: adaptive mobile pressure can
 # retire it before reducing the established village/road/monster detail.
 if "mobile_scene" in stream.realm and "perf_tier" in stream.realm and bool(stream.realm.mobile_scene) and int(stream.realm.perf_tier)>=2:return 0
 return 2 if absf(p.y-stream.realm.height_at(p.x,p.z))<2.0 else 0

func _valid_player(p:Vector3)->bool:
 return _mode(p)>0

func _queue(new_center:Vector2i)->void:
 center=new_center;wanted.clear();pending.clear()
 for x in range(-radius,radius+1):
  for z in range(-radius,radius+1):
   var k:=center+Vector2i(x,z);wanted[k]=true
   if not cache.has(k):pending.append(k)
 for k in cache.keys():
  if not wanted.has(k):cache.erase(k)
 pending.sort_custom(func(a:Vector2i,b:Vector2i)->bool:return (a-center).length_squared()<(b-center).length_squared())
 dirty=true

func _cell(k:Vector2i)->Array:
 if central_grove:return _grove_cell(k)
 # Coordinate-based deterministic seeds; no RNG dependency on load order.
 var rng:=RandomNumberGenerator.new();rng.seed=absi(k.x*92837111+k.y*689287499)+29531
 var out:Array=[[],[],[]]
 for i in range(PER_CELL):
  var x:float=k.x*PATCH+(float(i%4)+.5)*2.0+rng.randf_range(-.76,.76)
  var z:float=k.y*PATCH+(float(i/4)+.5)*2.0+rng.randf_range(-.76,.76)
  # Actual terrain cells; never scatter in city/royal/camp pads or over
  # cobbled road shoulder. Skip central authored terrain.
  var real_key:Vector2i=stream._key(Vector3(x,0,z))
  if not stream._valid(real_key) or stream._pad_mask(x,z):continue
  var road:float=stream._surface_road_info(x,z).x
  if road<10.7:continue
  if stream.realm.has_method("water_surface_at") and is_finite(stream.realm.water_surface_at(x,z)):continue
  var y:float=stream.height_at(x,z)
  var h2:float=stream.height_at(x+.35,z+.35)
  if absf(h2-y)>.38:continue
  var field:float=.5+.5*sin(x*.19+z*.093)*cos(z*.17-x*.12)
  var species:int=0
  if rng.randf()<.12+.28*field:species=1
  if rng.randf()<.14+maxf(0.,(y-45.)*.005):species=2
  # More open patches in the moor; clusters of taller foliage beside the
  # road and moist valleys. Slightly uneven x/y/z creates natural shapes.
  var s:float=rng.randf_range(.78,1.75) if species!=2 else rng.randf_range(.72,1.44)
  var t:=Transform3D(Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3(s,s*rng.randf_range(.77,1.24),s)),Vector3(x,y-.018,z))
  out[species].append(t)
  if species==0 and field>.58 and quality!="low":
   var q:=Vector2(x,z)+Vector2(rng.randf_range(-.56,.56),rng.randf_range(-.56,.56))
   if stream._surface_road_info(q.x,q.y).x>=10.7 and not stream._pad_mask(q.x,q.y) and stream._valid(stream._key(Vector3(q.x,0,q.y))) and (not stream.realm.has_method("water_surface_at") or not is_finite(stream.realm.water_surface_at(q.x,q.y))):
    var yq:float=stream.height_at(q.x,q.y)
    var s2:float=s*rng.randf_range(.55,1.02)
    out[0].append(Transform3D(Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3.ONE*s2),Vector3(q.x,yq-.018,q.y)))
 return out

# Shares the three existing native batches and dynamic fading with remote
# terrain; no extra draw groups or central collision bodies. 5x5 small cells
# cap generation to 400 low-height plants/stone clusters near the viewer.
func _grove_cell(k:Vector2i)->Array:
 var rng:=RandomNumberGenerator.new();rng.seed=absi(k.x*92837111+k.y*689287499)+77521
 var out:Array=[[],[],[]]
 var r:Node3D=stream.realm
 for i in range(PER_CELL):
  var x:float=k.x*PATCH+(float(i%4)+.5)*2.0+rng.randf_range(-.85,.85)
  var z:float=k.y*PATCH+(float(i/4)+.5)*2.0+rng.randf_range(-.85,.85)
  if not _grove_ground(x,z):continue
  var y:float=r.terrain_fill.mesh_height(x,z)
  if absf(r.terrain_fill.mesh_height(x+.35,z+.35)-y)>.28:continue
  if not r.legal_position(Vector3(x,y,z)):continue
  var field:float=.5+.5*sin(x*.16+z*.11)*sin(z*.13-x*.06)
  if field<.27 and rng.randf()<.55:continue
  var species:int=0
  if rng.randf()<.20+.25*field:species=1
  if rng.randf()<.12:species=2
  var s:float=rng.randf_range(.72,1.7) if species!=2 else rng.randf_range(.72,1.3)
  var t:=Transform3D(Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3(s,s*rng.randf_range(.79,1.22),s)),Vector3(x,y-.013,z))
  out[species].append(t)
 return out

func _rebuild()->void:
 var arrays:Array=[[],[],[]]
 for k in cache.keys():
  var batch:Array=cache[k]
  for i in range(3):arrays[i].append_array(batch[i])
 total_instances=0
 for i in range(3):
  var mm:MultiMesh=nodes[i].multimesh
  var transforms:Array=arrays[i];mm.instance_count=transforms.size()
  # Native packed buffer assignment: one GPU upload per species, no
  # thousands of individual engine transform calls.
  var data:=PackedFloat32Array();data.resize(transforms.size()*12)
  var idx:=0
  for t:Transform3D in transforms:
   data[idx]=t.basis.x.x;data[idx+1]=t.basis.y.x;data[idx+2]=t.basis.z.x;data[idx+3]=t.origin.x
   data[idx+4]=t.basis.x.y;data[idx+5]=t.basis.y.y;data[idx+6]=t.basis.z.y;data[idx+7]=t.origin.y
   data[idx+8]=t.basis.x.z;data[idx+9]=t.basis.y.z;data[idx+10]=t.basis.z.z;data[idx+11]=t.origin.z
   idx+=12
  mm.buffer=data
  total_instances+=transforms.size()
 rebuild_count+=1;dirty=false

func tick(p:Vector3,initial:bool=false)->void:
 player=p
 var mode:=_mode(p)
 if mode==0:_deactivate();return
 var grove:bool=mode==2
 if grove!=central_grove:
  _deactivate()
  central_grove=grove
  radius=2 if grove or quality=="low" else (4 if quality=="high" else 3)
  for m in mats:
   m.set_shader_parameter("inner_distance",PATCH*float(radius)-6.)
   m.set_shader_parameter("outer_distance",PATCH*float(radius)-.45)
 var k:=Vector2i(floori(p.x/PATCH),floori(p.z/PATCH))
 if not active:active=true;show()
 if k!=center:_queue(k)
 for m in mats:m.set_shader_parameter("viewer",p)
 var begin:=Time.get_ticks_usec()
 var changed:=false
 var limit:=5 if initial else CELLS_PER_TICK
 for i in range(limit):
  if pending.is_empty():break
  var c:Vector2i=pending.pop_front();cache[c]=_cell(c);changed=true
  if not initial and Time.get_ticks_usec()-begin>1600:break
 generation_tick_us=Time.get_ticks_usec()-begin
 # Upload only once queue settles, or initial nearby batch ready. Retained
 # old roots fade in world-space; incoming roots fill at distant edge.
 if dirty and (initial or pending.is_empty()):_rebuild()
 elif changed and pending.is_empty():_rebuild()
 largest_tick_us=maxi(largest_tick_us,Time.get_ticks_usec()-begin)

func stats()->Dictionary:
 return {"active":active,"cells":cache.size(),"pending":pending.size(),"instances":total_instances,"rebuilds":rebuild_count,"last_generation_us":generation_tick_us,"max_tick_us":largest_tick_us}
