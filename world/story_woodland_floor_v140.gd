extends Node3D
## Viewer-local forest floor, shared real geometry, no collision or terrain
## alterations. Existing Mossvale mushrooms and paths stay exactly intact.
const Ground=preload("res://world/ground_detail_v24.gd")
const CELL:=6.
var realm:Node3D
var batches:Array[MultiMeshInstance3D]=[]
var vegetation:ShaderMaterial
var cache:Dictionary={}
var pending:Array[Vector2i]=[]
var desired:Array[Vector2i]=[]
var last_cell:=Vector2i(99999,99999)
var last_quality:=""
var generated:=0
var max_generation_us:=0
var count:=0
var interval:=0.
var path_index:Dictionary={}
var render_records:Array=[[],[],[]]
func setup(r:Node3D):
 realm=r
 var t:Node3D=r.terrain_fill
 for poly:PackedVector2Array in t.path_polylines:
  for j in range(poly.size()-1):
   var a:Vector2=poly[j];var b:Vector2=poly[j+1]
   if maxf(a.y,b.y)< -115. or minf(a.y,b.y)>12.:continue
   var lo:Vector2=(a.min(b)-Vector2.ONE*3.)/CELL
   var hi:Vector2=(a.max(b)+Vector2.ONE*3.)/CELL
   for ix in range(floori(lo.x),floori(hi.x)+1):
    for iz in range(floori(lo.y),floori(hi.y)+1):
     var k:=Vector2i(ix,iz)
     if not path_index.has(k):path_index[k]=[]
     path_index[k].append([a,b])
 var sh:=Shader.new()
 sh.code="""shader_type spatial;
render_mode cull_disabled;
uniform vec3 viewer;
uniform float reach=20.;
varying float shade;
void vertex(){
 vec3 root=MODEL_MATRIX[3].xyz;
 float d=length(root.xz-viewer.xz);
 VERTEX*=1.-smoothstep(reach-5.,reach,d);
 float wind=sin(TIME*1.3+root.x*.35+root.z*.22)+.35*sin(TIME*3.1+root.z*.9);
 VERTEX.x+=wind*VERTEX.y*VERTEX.y*.22;
 VERTEX.z+=cos(TIME*1.1+root.x*.4)*VERTEX.y*VERTEX.y*.11;
 shade=.83+.17*sin(root.x*1.36+root.z*.83);
}
void fragment(){ALBEDO=COLOR.rgb*shade;ROUGHNESS=.96;SPECULAR=.13;}
"""
 vegetation=ShaderMaterial.new();vegetation.shader=sh
 var meshes:Array=[Ground.grass(),Ground.fern(),t.low_cap_mesh,t.low_stem_mesh]
 for i in range(4):
  var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=meshes[i]
  var n:=MultiMeshInstance3D.new();n.name=["WoodlandGrasses","WoodlandFerns","WoodlandFungusCaps","WoodlandFungusStems"][i]
  n.multimesh=mm;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  n.material_override=vegetation if i<2 else (t.low_cap if i==2 else t.low_stem)
  add_child(n);batches.append(n)
 hide()
func region(x:float,z:float)->bool:
 var d:float=absf(x-realm.path_x(z))
 return d>=4. and d<37. and ((z>-43. and z<9.) or (z>-111. and z< -77.))
func legal_ground(x:float,z:float)->bool:
 if not region(x,z):return false
 var t:Node3D=realm.terrain_fill
 var edge:float=maxf(realm.pavement_half(z),realm.plaza_pavement_half(z))
 if absf(x-realm.path_x(z))<edge+1.05 or realm.is_hamlet_pad(x,z) or realm.is_lord_arena_pad(x,z):return false
 if t._near_branch(x,z,1.35):return false
 var p:=Vector2(x,z)
 for seg in path_index.get(Vector2i(floori(x/CELL),floori(z/CELL)),[]):
  if Geometry2D.get_closest_point_to_segment(p,seg[0],seg[1]).distance_squared_to(p)<6.25:return false
 if is_finite(realm.water_surface_at(x,z)) or is_finite(realm.bridge_surface_at(x,z)):return false
 var y:float=t.mesh_height(x,z)
 if absf(t.mesh_height(x+.32,z+.32)-y)>.25:return false
 return realm.legal_position(Vector3(x,y,z))
func _generate(c:Vector2i)->Array:
 var lists:Array=[[],[],[]]
 var rng:=RandomNumberGenerator.new();rng.seed=140591+c.x*13271+c.y*97531
 var t:Node3D=realm.terrain_fill
 for j in range(60):
  var p:=Vector2(c.x+rng.randf(),c.y+rng.randf())*CELL
  if not legal_ground(p.x,p.y):continue
  var density:float=.5+.5*sin(p.x*.31+p.y*.19)*cos(p.y*.29-p.x*.14)
  if density<.22 and rng.randf()<.70:continue
  var kind:=0
  if j%7==0:kind=1
  if p.y< -77. and j%11==0:kind=2
  var scale:float=rng.randf_range(.85,1.65) if kind<2 else rng.randf_range(.19,.52)
  var y:float=t.mesh_height(p.x,p.y)
  var tr:=Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(scale,scale*rng.randf_range(.84,1.1),scale)),Vector3(p.x,y+.008,p.y))
  lists[kind].append(tr)
 generated+=1
 return lists
func set_active(on:bool):
 if not on and visible:
  hide();last_cell=Vector2i(99999,99999);pending.clear();desired.clear()
func tick(dt:float,p:Vector3,active:bool):
 if not active or absf(p.x-realm.path_x(p.z))>45. or not ((p.z>-59. and p.z<20.) or (p.z> -126. and p.z< -61.)) or absf(p.y-realm.terrain_fill.mesh_height(p.x,p.z))>4.:
  set_active(false);return
 show()
 var q:String=realm.quality
 if realm.mobile_scene and realm.perf_tier>=2:q="low"
 var radius:=1 if q=="low" else 2
 var reach:=9.5 if q=="low" else (15.5 if q=="medium" else 17.)
 vegetation.set_shader_parameter("viewer",p);vegetation.set_shader_parameter("reach",reach)
 var c:=Vector2i(floori(p.x/CELL),floori(p.z/CELL))
 var moved:=c!=last_cell or q!=last_quality
 if moved:
  last_cell=c;last_quality=q;desired.clear();pending.clear()
  for dx in range(-radius,radius+1):
   for dz in range(-radius,radius+1):
    var k=c+Vector2i(dx,dz);desired.append(k)
    if not cache.has(k):pending.append(k)
  pending.sort_custom(func(a,b):return (a-c).length_squared()<(b-c).length_squared())
  for k in cache.keys():
   if absi(k.x-c.x)>3 or absi(k.y-c.y)>3:cache.erase(k)
 interval+=dt
 if not moved and pending.is_empty():return
 if interval<.045 and not moved:return
 interval=0.
 var start:=Time.get_ticks_usec()
 if not pending.is_empty():
  var k=pending.pop_front();cache[k]=_generate(k)
 max_generation_us=maxi(max_generation_us,Time.get_ticks_usec()-start)
 var lists:Array=[[],[],[]]
 for k in desired:
  if not cache.has(k):continue
  for i in range(3):lists[i].append_array(cache[k][i])
 var caps:Array=[260,33,18] if q=="low" else ([640,68,40] if q=="medium" else [900,100,55])
 count=0
 for i in range(3):
  lists[i].sort_custom(func(a,b):return a.origin.distance_squared_to(p)<b.origin.distance_squared_to(p))
  var n:int=mini(caps[i],lists[i].size())
  render_records[i]=lists[i].slice(0,n)
  var buf:=PackedFloat32Array();buf.resize(n*12)
  for j in n:
   var tr:Transform3D=lists[i][j]
   var off:=j*12
   for row in range(3):
    buf[off+row*4]=tr.basis.x[row];buf[off+row*4+1]=tr.basis.y[row];buf[off+row*4+2]=tr.basis.z[row];buf[off+row*4+3]=tr.origin[row]
  var mm:MultiMesh=batches[i].multimesh;mm.instance_count=n;mm.buffer=buf
  if i==2:
   var stems:MultiMesh=batches[3].multimesh;stems.instance_count=n;stems.buffer=buf
  count+=n
