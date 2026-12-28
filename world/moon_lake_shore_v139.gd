extends Node3D
## Original, view-local reed and meadow clusters on actual dry Moon Lake
## shore. No terrain edits, no collisions, no emitters, two instanced draws.
const Ground=preload("res://world/ground_detail_v24.gd")
const CELL:=10.
var realm:Node3D
var groups:Array[MultiMeshInstance3D]=[]
var mats:Array[ShaderMaterial]=[]
var cache:Dictionary={}
var last_cell:=Vector2i(99999,99999)
var last_quality:=""
var count:=0
var generated_cells:=0
var pending:Array[Vector2i]=[]
var desired:Array[Vector2i]=[]
var largest_generation_us:=0
func setup(r:Node3D):
 realm=r
 for i in range(2):
  var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D
  mm.mesh=Ground.grass() if i==0 else Ground.hamlet_meadow()
  var inst:=MultiMeshInstance3D.new();inst.name="LakesideGrass" if i==0 else "LakesideFlowers"
  inst.multimesh=mm;inst.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  var sh:=Shader.new()
  sh.code="""shader_type spatial;
render_mode cull_disabled;
uniform vec3 viewer;
uniform float reach=24.;
varying float tonal;
void vertex(){
 vec3 center=MODEL_MATRIX[3].xyz;
 float d=length(center.xz-viewer.xz);
 float fade=1.-smoothstep(reach-7.,reach,d);
 VERTEX*=fade;
 VERTEX.x+=sin(TIME*1.8+center.x*.72+center.z*.36)*VERTEX.y*.13;
 VERTEX.z+=cos(TIME*1.1+center.z*.63)*VERTEX.y*.07;
 tonal=.88+.12*sin(center.x*1.7+center.z*.82);
}
void fragment(){ALBEDO=COLOR.rgb*tonal;ROUGHNESS=.96;SPECULAR=.12;}
"""
  var mat:=ShaderMaterial.new();mat.shader=sh;inst.material_override=mat
  groups.append(inst);mats.append(mat);add_child(inst)
 hide()
func _generate(cell:Vector2i)->Array:
 var result=[[],[]]
 var rng:=RandomNumberGenerator.new();rng.seed=139021+int(cell.x)*7369+int(cell.y)*15013
 for j in range(84):
  var x:float=(cell.x+rng.randf())*CELL;var z:float=(cell.y+rng.randf())*CELL
  if realm.lake_outline_distance(x,z)>1.44:continue
  if is_finite(realm.water_surface_at(x,z)):continue
  var h:float=realm.height_at(x,z)
  if h<realm.MOON_LAKE_LEVEL+.08 or h>realm.MOON_LAKE_LEVEL+4.4:continue
  if not realm.legal_position(Vector3(x,h,z)) or realm.terrain_fill._on_trail(x,z) or realm.terrain_fill._near_branch(x,z,.7):continue
  # No grass floating above the real dry shoreline or crossing a path.
  var near:=false
  for delta in [Vector2(4,0),Vector2(-4,0),Vector2(0,4),Vector2(0,-4),Vector2(7,0),Vector2(-7,0),Vector2(0,7),Vector2(0,-7)]:
   if is_finite(realm.water_surface_at(x+delta.x,z+delta.y)):near=true;break
  if not near:continue
  var flower:bool=j%8==0
  var f:float=rng.randf_range(.88,1.80) if not flower else rng.randf_range(.84,1.30)
  var scale:=Vector3(f*.83,f*.98,f*.83)
  result[1 if flower else 0].append(Transform3D(Basis(Vector3.UP,rng.randf()*TAU).scaled(scale),Vector3(x,h+.012,z)))
 generated_cells+=1
 return result
func update_view(p:Vector3,quality:String):
 if Vector2(p.x+68.,p.z-132.).length()>105.:
  if visible:hide();last_cell=Vector2i(99999,99999);pending.clear();desired.clear()
  return
 show()
 var radius:=1 if quality=="low" else 2
 var reach:=17.0 if quality=="low" else (24. if quality=="medium" else 29.)
 for m in mats:m.set_shader_parameter("viewer",p);m.set_shader_parameter("reach",reach)
 var cell:=Vector2i(floori(p.x/CELL),floori(p.z/CELL))
 var moved:bool=cell!=last_cell or last_quality!=quality
 if moved:
  last_cell=cell;last_quality=quality;desired.clear();pending.clear()
  for dx in range(-radius,radius+1):
   for dz in range(-radius,radius+1):
    var c=cell+Vector2i(dx,dz);desired.append(c)
    if not cache.has(c):pending.append(c)
  pending.sort_custom(func(a,b):return Vector2(a.x-cell.x,a.y-cell.y).length_squared()<Vector2(b.x-cell.x,b.y-cell.y).length_squared())
 if not moved and pending.is_empty():return
 var start:=Time.get_ticks_usec()
 for j in mini(2,pending.size()):
  var c=pending.pop_front();cache[c]=_generate(c)
 largest_generation_us=maxi(largest_generation_us,Time.get_ticks_usec()-start)
 var all=[[],[]]
 for c in desired:
  if not cache.has(c):continue
  var batch:Array=cache[c]
  for k in range(2):all[k].append_array(batch[k])
 count=0
 for i in range(2):
  var mm=groups[i].multimesh;var max_count:=160 if quality=="low" else (340 if quality=="medium" else 520)
  if i==1:max_count=roundi(max_count*.22)
  # Keep closest clusters first rather than allocating distant hidden grass.
  all[i].sort_custom(func(a,b):return a.origin.distance_squared_to(p)<b.origin.distance_squared_to(p))
  var n=mini(max_count,all[i].size());mm.instance_count=n
  for j in n:mm.set_instance_transform(j,all[i][j])
  count+=n
 # Bound cell memory as the player rides across the banks.
 for c in cache.keys():
  if absi(c.x-cell.x)>4 or absi(c.y-cell.y)>4:cache.erase(c)
