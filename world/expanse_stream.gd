extends Node3D
## Distributed 9.6km physical wilderness, streamed in bounded cells. The original
## central 800m terrain is never replaced; tile boundaries match its real mesh.
const EXTENT:float=4800.0
const TILE:float=160.0
const ORIGIN:float=-400.0
const CELL:float=4.0
const CITIES:Array[Vector2]=[Vector2(46,3020),Vector2(3020,46),Vector2(-62,-3020),Vector2(-3020,-62)]
const PALACE:=Vector2(-2910,-60)
var realm:Node3D
var paths:Array[PackedVector2Array]=[]
var path_names:Array[String]=[]
var camps:Array[Dictionary]=[]
var road_cells:Dictionary={}
var tiles:Dictionary={}
var pending:Array[Dictionary]=[]
var current:=Vector2i(99999,99999)
var material:ShaderMaterial
var trunk_mesh:Mesh
var leaf_mesh:Mesh
var trunk_far:Mesh
var leaf_far:Mesh
const ForestArt=preload("res://world/forest_art_v31.gd")
var rock_mesh:Mesh
const RuinMasonry=preload("res://world/ruin_masonry_bo.gd")
var ruin_mesh:ArrayMesh
var ruin_stone:StandardMaterial3D
var bark:StandardMaterial3D
var bark_near:StandardMaterial3D
var leaf:StandardMaterial3D
var simple_canopy_requested:=false
var canopy_wind_material:ShaderMaterial
const CanopyWind=preload("res://world/forest_canopy_wind_v145.gd")

var rock:StandardMaterial3D
var mushroom_cap:Mesh
var mushroom_stem:Mesh
var mushroom_cap_mat:StandardMaterial3D
var mushroom_stem_mat:StandardMaterial3D
const GroundDetail=preload("res://world/ground_detail_v24.gd")
const Traversal=preload("res://world/traversal_surfaces_v19.gd")
var ground_grass:Mesh
var ground_fern:Mesh
var ground_foliage:StandardMaterial3D
# Actual local foliage casts native directional shadows only inside a small
# mobile budget. The visible instanced meshes remain unchanged.
var tree_shadow_wood:MultiMeshInstance3D
var tree_shadow_leaf:MultiMeshInstance3D
var shadow_tree_count:int=0
var shadow_signature:String=""
var microdetail:Node3D
const Microdetail=preload("res://world/wilderness_microdetail_v29.gd")
var quality:String="medium"
var created_count:int=0
# Routes are immutable after build. Cache local segment lists and exact 4m
# sample values; interpolation is still the same collision triangle.
var nearby_segments:Dictionary={}
# Narrow immutable road candidates per 16m cell; only intersections inside
# 22m matter to carved terrain and foliage, preserving all actual heights.
var surface_segments:Dictionary={}
var grid_samples:Dictionary={}
# City and palace plateaus are immutable analytical heights outside the
# editable central terrain. Cache their exact Float64 values once.
var pad_height_cache:PackedFloat64Array=PackedFloat64Array()
const GRID_CACHE_LIMIT:int=65536
var stream_tick:int=0
var wilderness_daylight:float=-1.0
# Resource-only bounded LRU. Scene nodes, collisions and edited props are
# still immediately unloaded; a recent geometry resource avoids regeneration
# during normal border oscillation and backtracking.
const TILE_CACHE_LIMIT:int=48
var tile_geometry_cache:Dictionary={}
var tile_cache_order:Array[Vector3i]=[]
var cache_hits:int=0
var near_indices:=PackedInt32Array()
## One incremental CPU-side mesh job. Never build the whole neighboring
## terrain grid in a physics tick; explicit landing/current-cell still sync.
var stream_job:Dictionary={}
const STREAM_ROW_BUDGET_US:int=1400
const STREAM_ROWS_LIMIT:int=5

func build(owner:Node3D)->void:
	realm=owner
	for c in CITIES:pad_height_cache.append(_terrain_base(c.x,c.y))
	pad_height_cache.append(_terrain_base(PALACE.x,PALACE.y))
	_prepare_routes()
	_prepare_material()
	_prepare_props()
	microdetail=Microdetail.new();add_child(microdetail);microdetail.build(self);microdetail.configure(quality)
	name="PhysicalWildernessStreaming"

func _curve(control:Array[Vector2])->PackedVector2Array:
	var points:=PackedVector2Array()
	for i in range(control.size()-1):
		var a:Vector2=control[maxi(0,i-1)];var b:Vector2=control[i];var c:Vector2=control[i+1];var d:Vector2=control[mini(i+2,control.size()-1)]
		var rows:int=maxi(1,ceili(b.distance_to(c)/7.5))
		for j in range(rows):
			var t:float=float(j)/rows
			points.append(0.5*((2.0*b)+(-a+c)*t+(2.0*a-5.0*b+4.0*c-d)*t*t+(-a+3.0*b-3.0*c+d)*t*t*t))
	points.append(control[-1]);return points

func _relocate_control(p:Vector2)->Vector2:
	var edge:float=maxf(absf(p.x),absf(p.y))
	if edge<=400.0:return p
	var mapped:float=400.0+(edge-400.0)*(2620.0/3520.0)
	return p*(mapped/edge)

func _route(title:String,control:Array[Vector2],already_scaled:bool=false)->void:
	var actual:Array[Vector2]=[]
	for point in control:actual.append(point if already_scaled else _relocate_control(point))
	var p:=_curve(actual);paths.append(p);path_names.append(title)
	var h:=PackedFloat32Array()
	for q in p:h.append(_terrain_base(q.x,q.y))
	var target:=PackedFloat32Array()
	for i in range(h.size()):
		var sum:float=0.0;var w:float=0.0
		for j in range(maxi(0,i-4),mini(h.size(),i+5)):
			var a:float=5.0-absf(float(j-i));sum+=h[j]*a;w+=a
		target.append(sum/w)
	for i in range(1,target.size()):
		var c:float=p[i-1].distance_to(p[i])*0.24
		target[i]=clampf(target[i],target[i-1]-c,target[i-1]+c)
	for i in range(target.size()-2,-1,-1):
		var c:float=p[i+1].distance_to(p[i])*0.24
		target[i]=clampf(target[i],target[i+1]-c,target[i+1]+c)
	for i in range(p.size()-1):
		var mid:Vector2=(p[i]+p[i+1])*0.5
		var key:=Vector2i(floori(mid.x/64.0),floori(mid.y/64.0))
		if not road_cells.has(key):road_cells[key]=[]
		var delta:Vector2=p[i+1]-p[i]
		road_cells[key].append({"a":p[i],"b":p[i+1],"ay":target[i],"by":target[i+1],"d":delta,"inv":1.0/maxf(0.0001,delta.length_squared())})

func _prepare_routes()->void:
	# All four roads are long genuine traversable routes, not teleport links.
	_route("Northern Embermere Road",[Vector2(0,400),Vector2(-90,740),Vector2(160,1120),Vector2(330,1610),Vector2(160,2020),Vector2(-210,2410),Vector2(-290,2820),Vector2(-90,3320),Vector2(60,3920),Vector2(65,4030)])
	_route("Eastern Moonwillow Road",[Vector2(400,60),Vector2(750,220),Vector2(1210,80),Vector2(1620,-260),Vector2(2070,-390),Vector2(2470,-100),Vector2(2810,190),Vector2(3390,340),Vector2(3920,60),Vector2(4030,60)])
	_route("Southern Gloamreach Road",[Vector2(-20,-400),Vector2(145,-790),Vector2(290,-1210),Vector2(110,-1630),Vector2(-250,-2060),Vector2(-460,-2440),Vector2(-230,-2870),Vector2(130,-3370),Vector2(-80,-3920),Vector2(-85,-4030)])
	_route("Western Ironhollow Road",[Vector2(-400,-60),Vector2(-780,-220),Vector2(-1210,-110),Vector2(-1590,210),Vector2(-2010,390),Vector2(-2450,210),Vector2(-2820,-190),Vector2(-3370,-320),Vector2(-3750,-195),Vector2(-3920,-80),Vector2(-4030,-90)])
	_route("Highland Trade Loop NE",[Vector2(60,3920),Vector2(870,3800),Vector2(1660,3490),Vector2(2400,3070),Vector2(3120,2440),Vector2(3580,1650),Vector2(3810,910),Vector2(3920,60)])
	_route("Moonwillow Coast Loop SE",[Vector2(3920,60),Vector2(3790,-820),Vector2(3440,-1640),Vector2(2910,-2420),Vector2(2310,-3090),Vector2(1530,-3610),Vector2(750,-3800),Vector2(-80,-3920)])
	_route("Southern Iron Trade Loop SW",[Vector2(-80,-3920),Vector2(-930,-3740),Vector2(-1740,-3450),Vector2(-2450,-2920),Vector2(-3150,-2290),Vector2(-3640,-1520),Vector2(-3800,-790),Vector2(-3920,-80)])
	_route("Northwest Pilgrim Loop",[Vector2(-3920,-80),Vector2(-3790,830),Vector2(-3450,1660),Vector2(-2920,2450),Vector2(-2290,3100),Vector2(-1550,3530),Vector2(-730,3820),Vector2(60,3920)])
	# Wilderness cross-roads make a region network rather than one radial corridor.
	_route("Alderwild Pass",[Vector2(330,1610),Vector2(850,1750),Vector2(1300,2200),Vector2(1800,2520),Vector2(2400,3070)])
	_route("Silver Marsh Road",[Vector2(2070,-390),Vector2(2240,-910),Vector2(2650,-1410),Vector2(2910,-2420)])
	_route("Ashen Bastion Pass",[Vector2(-460,-2440),Vector2(-920,-2610),Vector2(-1490,-2900),Vector2(-1740,-3450)])
	_route("Ravenwood Trail",[Vector2(-2010,390),Vector2(-2140,1070),Vector2(-2550,1650),Vector2(-2920,2450)])
	# Alternate physical passes connect the older arterial controls without
	# crossing walls, settlement pads, or the central chasm. These are full
	# terrain-carved roads (road_cells); the map only reads these actual paths.
	_route("Moonbridge Inner Pass",[Vector2(160,1120),Vector2(640,940),Vector2(960,510),Vector2(1210,80)])
	_route("Cinderfen Inner Pass",[Vector2(1210,80),Vector2(1030,-470),Vector2(620,-920),Vector2(290,-1210)])
	_route("Hollowthorn Inner Pass",[Vector2(290,-1210),Vector2(-270,-1030),Vector2(-750,-630),Vector2(-1210,-110)])
	_route("Nightfall Inner Pass",[Vector2(-1210,-110),Vector2(-800,380),Vector2(-340,910),Vector2(160,1120)])
	_route("Azure Pilgrim Ridge",[Vector2(160,2020),Vector2(570,2340),Vector2(1320,2880),Vector2(1660,3490)])
	_route("Ember Coast Traverse",[Vector2(2470,-100),Vector2(3150,-320),Vector2(3470,-660),Vector2(3790,-820)])
	_route("Sentinel Ravine Traverse",[Vector2(-250,-2060),Vector2(-810,-1710),Vector2(-1420,-1530),Vector2(-1960,-1700),Vector2(-2450,-2920)])
	_route("Ironwood Hinterland",[Vector2(-2010,390),Vector2(-1340,820),Vector2(-1020,1470),Vector2(-210,2410)])
	_route("Royal Palace Avenue",[Vector2(-3020,-62),Vector2(-2971,-62),Vector2(-2950,-60),Vector2(-2935,-60)],true)
	for i in range(4):
		var line:PackedVector2Array=paths[i]
		for j in range(5):
			var fraction:float=[0.18,0.36,0.56,0.75,0.88][j]
			var idx:int=clampi(roundi(float(line.size()-1)*fraction),1,line.size()-2)
			var q:Vector2=line[idx];var direction:Vector2=(line[idx+1]-line[idx-1]).normalized()
			var normal:=Vector2(-direction.y,direction.x)*(1.0 if j%2==0 else -1.0)
			var at:=q+normal*35.0
			var title:String=["Raven Watch","Ash Camp","Broken Shrine","Wayfarer Ruin","Nightwarden Outpost"][j]+" %d"%(i+1)
			camps.append({"name":title,"xz":at,"route":i,"tier":clampi(1+int(fraction*4.0),1,4)})
			_route(title+" Track",[q,q+normal*17.0,at],true)

func map_paths()->Array:return paths.duplicate(true)
func road_lengths()->Dictionary:
	var result:Dictionary={}
	for i in range(paths.size()):
		var length:float=0.0;var p:PackedVector2Array=paths[i]
		for j in range(p.size()-1):length+=p[j].distance_to(p[j+1])
		result[path_names[i]]=length
	return result

func _terrain_base(x:float,z:float)->float:
	var edge:float=maxf(absf(x),absf(z))
	var rolling:float=12.0+23.0*sin(x*0.00155+z*0.00112)+19.0*cos(z*0.00183-x*0.00109)+8.8*sin(x*0.0041+z*0.0034)+6.0*cos(z*0.0062-x*0.0035)
	var range_mask:float=smoothstep(0.28,0.88,0.5+0.5*sin(x*0.00089-z*0.00109))
	var ridge:float=1.0-absf(sin(x*0.0028+z*0.0036))
	var mountains:float=range_mask*(8.0+pow(ridge,2.0)*67.0+9.0*sin(x*0.011-z*0.008))
	var channel:float=1220.0+270.0*sin(x*0.0018)+85.0*sin(x*0.0054)
	rolling-=exp(-pow((z-channel)/55.0,2.0))*7.5
	var h:float=rolling+mountains
	# Continuous seam with inherited central collider, not a visibly overlapping plane.
	if edge<630.0:
		var cx:float=clampf(x,-400.0,400.0);var cz:float=clampf(z,-400.0,400.0)
		var central:float=realm.terrain_fill.mesh_height(cx,cz)+0.04
		h=lerpf(central,h,smoothstep(400.0,630.0,edge))
	return h

func _local_segments(key:Vector2i)->Array:
	if nearby_segments.has(key):return nearby_segments[key]
	var nearby:Array=[]
	for dx in range(-1,2):
		for dz in range(-1,2):
			var k:=key+Vector2i(dx,dz)
			if road_cells.has(k):nearby.append_array(road_cells[k])
	# Only road-near cells with data are retained; empty wilderness cells are cheap.
	# Bound the lookup cache on long exploratory rides.
	if nearby_segments.size()>=4096:nearby_segments.clear()
	nearby_segments[key]=nearby
	return nearby

func _road_info(x:float,z:float)->Vector2:
	var pos:=Vector2(x,z);var key:=Vector2i(floori(x/64.0),floori(z/64.0))
	var best:float=1000.0;var grade:float=0.0;var weighted:float=0.0;var total:float=0.0
	for seg in _local_segments(key):
		var a:Vector2=seg.a;var d:Vector2=seg.d
		var t:float=clampf((pos-a).dot(d)*float(seg.inv),0.0,1.0)
		var distance:float=pos.distance_to(a+d*t)
		if distance<best:
			best=distance;grade=lerpf(seg.ay,seg.by,t)
		if distance<18.0:
			var w:float=pow(1.0-distance/18.0,3.0)
			weighted+=lerpf(seg.ay,seg.by,t)*w;total+=w
	return Vector2(best,weighted/total if total>0.00001 else grade)

func _surface_road_info(x:float,z:float)->Vector2:
	var key:=Vector2i(floori(x/16.0),floori(z/16.0))
	if not surface_segments.has(key):
		var nearby:Array=[]
		var lo:=Vector2(key)*16.0-Vector2.ONE*22.0
		var hi:=lo+Vector2.ONE*60.0
		var broad_key:=Vector2i(floori(x/64.0),floori(z/64.0))
		for seg in _local_segments(broad_key):
			var a:Vector2=seg.a;var b:Vector2=seg.b
			if maxf(a.x,b.x)<lo.x or minf(a.x,b.x)>hi.x or maxf(a.y,b.y)<lo.y or minf(a.y,b.y)>hi.y:continue
			nearby.append(seg)
		if surface_segments.size()>=8192:surface_segments.clear()
		surface_segments[key]=nearby
	var pos:=Vector2(x,z)
	var best:float=484.0;var grade:float=0.0;var weighted:float=0.0;var total:float=0.0
	for seg in surface_segments[key]:
		var a:Vector2=seg.a;var d:Vector2=seg.d
		var t:float=clampf((pos-a).dot(d)*float(seg.inv),0.0,1.0)
		var dsq:float=pos.distance_squared_to(a+d*t)
		if dsq<best:best=dsq;grade=lerpf(seg.ay,seg.by,t)
		if dsq<324.0:
			var w:float=pow(1.0-sqrt(dsq)/18.0,3.0)
			weighted+=lerpf(seg.ay,seg.by,t)*w;total+=w
	return Vector2(sqrt(best),weighted/total if total>0.00001 else grade)

func _pad_mask(x:float,z:float)->bool:
	for i in range(CITIES.size()):
		var c:Vector2=CITIES[i];var radius:float=56.0 if i==0 else 78.0
		if maxf(absf(x-c.x),absf(z-c.y))<radius:return true
	return maxf(absf(x-PALACE.x),absf(z-PALACE.y))<46.0

func terrain_height(x:float,z:float)->float:
	return _height_with_road_info(x,z,_surface_road_info(x,z))

func _height_with_road_info(x:float,z:float,ri:Vector2)->float:
	var h:float=_terrain_base(x,z)
	var edge:float=maxf(absf(x),absf(z))
	if ri.x<22.0:
		var blend:float=(1.0-smoothstep(4.5,22.0,ri.x))*smoothstep(400.0,430.0,edge)
		h=lerpf(h,clampf(ri.y,h-1.6,h+1.6),blend)
	for i in range(CITIES.size()):
		var c:Vector2=CITIES[i];var core:float=48.0 if i==0 else 69.0
		var dist:float=maxf(absf(x-c.x),absf(z-c.y))
		if dist<core+18.0:h=lerpf(h,(pad_height_cache[i] if not pad_height_cache.is_empty() else _terrain_base(c.x,c.y)),1.0-smoothstep(core,core+18.0,dist))
	var d:float=maxf(absf(x-PALACE.x),absf(z-PALACE.y))
	if d<46.0:h=lerpf(h,(pad_height_cache[CITIES.size()] if not pad_height_cache.is_empty() else _terrain_base(PALACE.x,PALACE.y)),1.0-smoothstep(38.0,46.0,d))
	return h

func _grid_sample(ix:int,iz:int)->Vector2:
	var key:=Vector2i(ix,iz)
	if grid_samples.has(key):return grid_samples[key]
	var x:float=ORIGIN+float(ix)*CELL;var z:float=ORIGIN+float(iz)*CELL
	var ri:=_surface_road_info(x,z)
	var sample:=Vector2(_height_with_road_info(x,z,ri),ri.x)
	if grid_samples.size()>=GRID_CACHE_LIMIT:grid_samples.clear()
	grid_samples[key]=sample
	return sample

func height_at(x:float,z:float)->float:
	# Interior of a real graded district is exactly level in all near triangles.
	# Avoid repeated road searches when authoring thousands of street vertices.
	if maxf(absf(x-PALACE.x),absf(z-PALACE.y))<=21.5:return (pad_height_cache[CITIES.size()] if not pad_height_cache.is_empty() else _terrain_base(PALACE.x,PALACE.y))
	for i in range(CITIES.size()):
		var c:Vector2=CITIES[i];var core:float=43.5 if i==0 else 64.5
		if maxf(absf(x-c.x),absf(z-c.y))<=core:return (pad_height_cache[i] if not pad_height_cache.is_empty() else _terrain_base(c.x,c.y))
	# Exact planar height from the same 4m near collision triangles.
	var ix:int=floori((x-ORIGIN)/CELL);var iz:int=floori((z-ORIGIN)/CELL)
	var x0:float=ORIGIN+float(ix)*CELL;var z0:float=ORIGIN+float(iz)*CELL
	var u:float=(x-x0)/CELL;var v:float=(z-z0)/CELL
	var a:float=_grid_sample(ix,iz).x;var b:float=_grid_sample(ix+1,iz).x
	var c:float=_grid_sample(ix+1,iz+1).x;var d:float=_grid_sample(ix,iz+1).x
	if v<=u:return a*(1.0-u)+b*(u-v)+c*v
	return a*(1.0-v)+d*(v-u)+c*u

func _prepare_material()->void:
	material=ShaderMaterial.new();var shader:=Shader.new()
	shader.code="""shader_type spatial;
uniform sampler2D soil:source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D rock:source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D meadow_scan:source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D landscape_scan:source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D meadow_normal:hint_normal,repeat_enable,filter_linear_mipmap;
uniform sampler2D cobble:source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D cobble_normal:hint_normal,repeat_enable,filter_linear_mipmap;
uniform sampler2D soil_normal:hint_normal,repeat_enable,filter_linear_mipmap;
uniform sampler2D rock_normal:hint_normal,repeat_enable,filter_linear_mipmap;
uniform float normal_gain=0.65;
uniform float heath_variation=1.0;
uniform float wilderness_daylight=1.0;
varying vec4 weights;
varying vec3 world_p;
void vertex(){weights=COLOR;world_p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;vec3 t=vec3(1.,0.,0.)-NORMAL*dot(NORMAL,vec3(1.,0.,0.));if(length(t)<.01){t=vec3(0.,0.,1.)-NORMAL*dot(NORMAL,vec3(0.,0.,1.));}TANGENT=normalize(t);BINORMAL=normalize(cross(TANGENT,NORMAL));}
void fragment(){
 vec3 earth=texture(soil,UV).rgb;
 vec3 stone=texture(rock,UV*0.61).rgb;
 float lane=smoothstep(.10,.78,weights.b);
 vec3 road=vec3(0.0);
 // At the overwhelmingly large off-road pixels the cobble and normal
 // contribution is exactly zero; avoid sampling those textures.
 if (lane>0.0){road=texture(cobble,UV*2.45).rgb;}
 // True scanned aerial grass breaks the kilometer-scale flat green tint.
 // Blend real 2m leaf-and-grass microdetail only near the camera. World
 // coordinates make this continuous across the exact original 160m tiles.
 float dist=distance(world_p,CAMERA_POSITION_WORLD);
 float near_detail=1.-smoothstep(30.,60.,dist);
 vec3 macro=texture(landscape_scan,world_p.xz/90.).rgb;
 vec3 grass=macro*vec3(.99,1.27,1.04)+vec3(.021,.029,.018);
 float moisture=mix(.78,1.18,weights.g);
 grass*=moisture*(.81+.24*earth.r);
 if(lane<.98&&weights.r<.98&&near_detail>.01){
  vec3 leafy=texture(meadow_scan,world_p.xz*.5).rgb*vec3(.75,1.22,.82);
  // Preserve natural local browns, olive leaves and tiny real stems rather
  // than painting all material channels one solid green.
  grass=mix(grass,leafy*(.62+.55*moisture)*(.76+.42*macro.g),near_detail*.69);
 }
 // Dark-fantasy palette retains natural scan detail but avoids neon
 // chartreuse under the bright midday directional source.
 float grass_luma=dot(grass,vec3(.2126,.7152,.0722));
 grass=mix(vec3(grass_luma),grass,.52)*vec3(.63,.70,.71);
 // Broad irregular heath, damp moss and mineral soil from the existing
 // photogrammetric scan, not uniform stripes or extra texture lookups.
 // The variation remains visible even when near leaf detail mipmaps out.
 float scan_luma=dot(macro,vec3(.2126,.7152,.0722));
 float turf=smoothstep(.052,.096,scan_luma);
 float ochre=smoothstep(.00,.25,(macro.r-macro.g)/max(.018,scan_luma));
 float broad=.5+.5*sin(world_p.x*.118+world_p.z*.074+macro.r*2.2)*sin(world_p.z*.165-world_p.x*.041+macro.g*2.9);
 float patch=smoothstep(.28,.75,turf*.42+ochre*.15+broad*.43);
 vec3 dry_turf=grass*vec3(1.15,1.03,.74);
 vec3 wet_turf=grass*vec3(.55,.75,.81);
 vec3 varied=mix(wet_turf,dry_turf,patch);
 // Existing fine soil and rock signals erode the color boundary naturally.
 float erosion=smoothstep(.065,.20,earth.r)*smoothstep(.66,.92,turf);
 varied=mix(varied,stone*vec3(.27,.24,.17),erosion*.35);
 grass=mix(grass,varied,heath_variation);
 vec3 rugged=stone*vec3(.46,.48,.56)+vec3(.055,.05,.07);
 vec3 dirt=mix(vec3(.22,.15,.092)*(0.68+earth.r),road*vec3(.63,.67,.75),0.86);
 vec3 daytime=mix(mix(grass,rugged,weights.r),dirt,lane);
 // Far wilderness moonlight: cooler damp heath and legible silver paving,
 // not daytime green/grey against a black sky. Day remains pixel-identical.
 vec3 moonlit=daytime*mix(vec3(.54,.67,.86),vec3(.74,.81,.96),lane);
 ALBEDO=mix(moonlit,daytime,wilderness_daylight);
 NORMAL_MAP=vec3(.5,.5,1.0);
 if(normal_gain>0.0&&near_detail>.01){
  vec3 normal_detail=lane>.5?texture(cobble_normal,UV*2.45).rgb:(weights.r>.5?texture(rock_normal,UV).rgb:texture(meadow_normal,world_p.xz*.5).rgb);
  float gain=.32; if(lane>.5||weights.r>.5){gain=.60;}
  NORMAL_MAP=mix(NORMAL_MAP,normal_detail,normal_gain*near_detail*gain);
 }
 NORMAL_MAP_DEPTH=1.0;
 ROUGHNESS=mix(.94,.73,lane);SPECULAR=mix(.18,.33,lane);
}
"""
	material.shader=shader
	material.set_shader_parameter("soil",load("res://assets/pbr/forest_ground_04_diff.jpg"))
	material.set_shader_parameter("rock",load("res://assets/pbr/rocks_ground_02_diff.jpg"))
	material.set_shader_parameter("soil_normal",load("res://assets/pbr/forest_ground_04_nor_gl.jpg"))
	material.set_shader_parameter("rock_normal",load("res://assets/pbr/rocks_ground_02_nor_gl.jpg"))
	material.set_shader_parameter("cobble",load("res://assets/pbr/cobblestone_floor_04_diff.jpg"))
	material.set_shader_parameter("cobble_normal",load("res://assets/pbr/cobblestone_floor_04_nor_gl.jpg"))
	material.set_shader_parameter("meadow_scan",load("res://assets/pbr/wilderness_v53/leafy_grass_diff_1k.jpg"))
	material.set_shader_parameter("landscape_scan",load("res://assets/pbr/wilderness_v53/rocky_terrain_02_diff_1k.jpg"))
	material.set_shader_parameter("meadow_normal",load("res://assets/pbr/wilderness_v53/leafy_grass_nor_gl_1k.jpg"))

func _make_prop_material(path:String,col:Color)->StandardMaterial3D:
	var m:=StandardMaterial3D.new();m.albedo_color=col;m.albedo_texture=load(path);m.roughness=.95
	return m

func _prepare_props()->void:
	# The same shared physical-sized tree variants as central terrain.
	var model:Array=realm.terrain_fill.tree_templates[0] if realm.terrain_fill.tree_templates.size()>0 else ForestArt.build(812,false,false)
	trunk_mesh=model[0];leaf_mesh=model[1]
	if model.size()<4:model.append_array(ForestArt.build(812,false,true))
	trunk_far=model[2];leaf_far=model[3]
	# The shared real scan replaces the old distorted sphere with a closed
	# 320-triangle mobile mesh. Its exact same faces build the near collider.
	var scan_scene:PackedScene=load("res://assets/pbr/boulder_v61/boulder_01_mobile.glb")
	var scan_root:Node=scan_scene.instantiate()
	var scan:MeshInstance3D=scan_root.find_child("Weathered_Lichen_Boulder_CC0",true,false) as MeshInstance3D
	if scan==null:scan=scan_root as MeshInstance3D
	if scan!=null and scan.mesh!=null:
		rock_mesh=scan.mesh
		rock=rock_mesh.surface_get_material(0) as StandardMaterial3D
		if rock!=null:rock.albedo_color=Color(.64,.70,.80)
	else:
		rock_mesh=GroundDetail.weathered_rock()
	scan_root.free()
	ground_grass=GroundDetail.grass();ground_fern=GroundDetail.fern();ground_foliage=GroundDetail.foliage_material()
	bark=ForestArt.bark_material(false)
	# Retain real scanned bark/leaf textures with a deeper woodland palette.
	bark.albedo_color=Color(.70,.65,.58)
	# The original globally shared low-cost bark remains on distant trees
	# and shadows. One detailed medium cell (or 1–4 high cells) samples the
	# already-authored CC0 normal map; adaptive pressure always restores flat.
	bark_near=bark.duplicate() as StandardMaterial3D
	bark_near.normal_enabled=true
	leaf=ForestArt.foliage_material()
	leaf.albedo_color=Color(.66,.79,.56)
	tree_shadow_wood=_make_tree_shadow(trunk_far,bark,"NearTreeBarkShadow")
	tree_shadow_leaf=_make_tree_shadow(leaf_far,leaf,"NearTreeCanopyShadow")
	if rock==null:rock=_make_prop_material("res://assets/pbr/rocks_ground_02_diff.jpg",Color(.69,.70,.74))
	ruin_mesh=RuinMasonry.build()
	ruin_stone=_make_prop_material("res://assets/pbr/lichen_rock_diff.jpg",Color(.63,.65,.66))
	ruin_stone.vertex_color_use_as_albedo=true
	ruin_stone.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ruin_stone.roughness=.94
	# Original authored organic three-mushroom cluster decimated from
	# mushroom.glb, not generic bright flattened spheres and cylinders.
	var fungi_root:Node3D=load("res://assets/world/mushroom_roadside.glb").instantiate()
	for mi in fungi_root.find_children("*","MeshInstance3D",true,false):
		if String(mi.name).contains("MushroomCap"):mushroom_cap=mi.mesh
		elif String(mi.name).contains("MushroomStem"):mushroom_stem=mi.mesh
	fungi_root.free()
	mushroom_cap_mat=_make_prop_material("res://assets/world/mushroom_cap_organic_v22.png",Color(.76,.63,.89))
	mushroom_cap_mat.emission_enabled=true;mushroom_cap_mat.emission=Color(.15,.08,.24);mushroom_cap_mat.emission_energy_multiplier=.21
	mushroom_cap_mat.normal_texture=load("res://assets/world/mushroom_cap_normal_v22.png")
	mushroom_cap_mat.normal_scale=.35;mushroom_cap_mat.normal_enabled=quality=="high"
	mushroom_stem_mat=_make_prop_material("res://assets/world/mushroom_MushroomStem.png",Color(.67,.72,.53))

func _make_tree_shadow(mesh:Mesh,mat:Material,label:String)->MultiMeshInstance3D:
	var node:=MultiMeshInstance3D.new()
	var inst:=MultiMesh.new();inst.transform_format=MultiMesh.TRANSFORM_3D;inst.mesh=mesh;inst.instance_count=0
	node.name=label;node.multimesh=inst;node.material_override=mat
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	node.visible=false;add_child(node);return node

func _clear_tree_shadows()->void:
	if not is_instance_valid(tree_shadow_wood):return
	tree_shadow_wood.multimesh.instance_count=0
	tree_shadow_leaf.multimesh.instance_count=0
	tree_shadow_wood.visible=false;tree_shadow_leaf.visible=false
	shadow_tree_count=0;shadow_signature=""

func _update_tree_shadows(p:Vector3)->void:
	if not is_instance_valid(tree_shadow_wood):return
	var mobile:bool=bool(realm.get("mobile_scene")) if "mobile_scene" in realm else false
	var pressure:bool=mobile and int(realm.get("perf_tier"))>=2 if "perf_tier" in realm else false
	if quality=="low" or pressure or not _valid(_key(p)):
		_clear_tree_shadows();return
	# Use only living trees with actual authored visible silhouettes, never
	# fake invisible discs or duplicate rendered trees. Local budget <=14/22.
	var limit:int=22 if quality=="high" else 14
	var radius:float=48.0 if quality=="high" else (26.0 if mobile else 38.0)
	var roots:Array[Dictionary]=[]
	for tile in tiles.values():
		if not bool(tile.near):continue
		var n:Node3D=tile.node
		# Roots are inside their own 160m cell. Skip a cell only when its
		# nearest possible location lies beyond the exact shadow radius.
		var x:float=clampf(p.x,n.position.x,n.position.x+TILE)
		var z:float=clampf(p.z,n.position.z,n.position.z+TILE)
		if Vector2(x-p.x,z-p.z).length_squared()>radius*radius:continue
		for t:Transform3D in n.get_meta("native_living_tree_roots",[]):
			var at:=n.position+t.origin
			var d:=Vector2(at.x-p.x,at.z-p.z).length_squared()
			if d<=radius*radius:roots.append({"d":d,"t":Transform3D(t.basis,at)})
	roots.sort_custom(func(a,b):return a.d<b.d)
	var count:int=mini(limit,roots.size())
	var signature:String=""
	for i in range(count):signature+=str(roots[i].t)
	if count==shadow_tree_count and signature==shadow_signature:return
	for n in [tree_shadow_wood,tree_shadow_leaf]:
		var m:MultiMesh=n.multimesh;m.instance_count=count
		for i in range(count):m.set_instance_transform(i,roots[i].t)
		n.visible=count>0
	shadow_tree_count=count;shadow_signature=signature
	# Editor-native geometry audit needs exact roots because Dummy renderer
	# intentionally does not expose instance transforms via getter.
	if OS.has_feature("editor"):
		var selected:=PackedVector3Array()
		for i in range(count):selected.append(roots[i].t.origin)
		tree_shadow_wood.set_meta("native_shadow_roots",selected)

func _key(p:Vector3)->Vector2i:return Vector2i(floori((p.x-ORIGIN)/TILE),floori((p.z-ORIGIN)/TILE))
func _central(key:Vector2i)->bool:return key.x>=0 and key.x<5 and key.y>=0 and key.y<5
func _valid(key:Vector2i)->bool:
	var x:float=ORIGIN+key.x*TILE;var z:float=ORIGIN+key.y*TILE
	return not _central(key) and x<EXTENT and z<EXTENT and x+TILE>-EXTENT and z+TILE>-EXTENT

func set_quality(level:String)->void:
	quality=level
	if is_instance_valid(mushroom_cap_mat):mushroom_cap_mat.normal_enabled=quality=="high"
	if is_instance_valid(microdetail):microdetail.configure(level)
	if level=="low":_clear_tree_shadows()
	if is_instance_valid(material):material.set_shader_parameter("normal_gain",0.0 if level=="low" else 0.65)
	current=Vector2i(99999,99999)

func _new_mesh_job(key:Vector2i,near:bool)->Dictionary:
	var step:float=CELL if near else 16.0
	var count:int=roundi(TILE/step)+1
	var vertices:=PackedVector3Array();vertices.resize(count*count)
	var uvs:=PackedVector2Array();uvs.resize(count*count)
	var colors:=PackedColorArray();colors.resize(count*count)
	return {"key":key,"near":near,"step":step,"count":count,"row":0,"vx":vertices,"uv":uvs,"cc":colors}

func _sample_mesh_rows(job:Dictionary,rows:int,budget_us:int=0)->void:
	var key:Vector2i=job.key;var near:bool=job.near
	var step:float=job.step;var count:int=job.count
	var vx:PackedVector3Array=job.vx;var uv:PackedVector2Array=job.uv;var cc:PackedColorArray=job.cc
	var sx:float=ORIGIN+key.x*TILE;var sz:float=ORIGIN+key.y*TILE
	var start:=Time.get_ticks_usec()
	var row:int=job.row
	var shoulder:float=9.5 if near else 15.0
	for j in range(row,mini(count,row+rows)):
		for i in range(count):
			var x:float=sx+i*step;var z:float=sz+j*step
			var sample:=_grid_sample(roundi((x-ORIGIN)/CELL),roundi((z-ORIGIN)/CELL))
			var h:float=sample.x;var index:int=j*count+i
			vx[index]=Vector3(i*step,h,j*step);uv[index]=Vector2(x,z)*0.22
			var road:float=1.0-smoothstep(3.8,shoulder,sample.y)
			var biome:float=0.5+0.5*sin(x*.0015+z*.0014)*cos(z*.0021-x*.0011)
			var rocky:float=clampf(smoothstep(35.0,76.0,h)*0.82+0.20*(1.0-biome),0.0,1.0)
			cc[index]=Color(rocky,biome,road,1.0)
		job.row=j+1
		if budget_us>0 and Time.get_ticks_usec()-start>=budget_us:break
	job.vx=vx;job.uv=uv;job.cc=cc

func _tile_mesh(key:Vector2i,near:bool)->ArrayMesh:
	var job:=_new_mesh_job(key,near)
	_sample_mesh_rows(job,int(job.count))
	return _finish_mesh_job(job)

func _finish_mesh_job(job:Dictionary)->ArrayMesh:
	var near:bool=job.near;var count:int=job.count
	var vx:PackedVector3Array=job.vx;var uv:PackedVector2Array=job.uv;var cc:PackedColorArray=job.cc
	var ids:=PackedInt32Array()
	if near and not near_indices.is_empty():ids=near_indices
	else:
		ids.resize((count-1)*(count-1)*6)
		var index:=0
		for j in range(count-1):
			for i in range(count-1):
				var a:int=j*count+i;var b:int=a+1;var d:int=a+count;var c:int=d+1
				ids[index]=a;ids[index+1]=b;ids[index+2]=c;ids[index+3]=a;ids[index+4]=c;ids[index+5]=d
				index+=6
		if near:near_indices=ids
	# Normals generated from shared vertices; coarse distant skirts hide LOD seams
	# but never enter the physical collision (near meshes have exact common borders).
	var st:=SurfaceTool.new()
	if near:
		# Native import of packed arrays avoids 3*vertex + 9,600 individual
		# GDScript/engine calls. Native normal generation remains identical.
		var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=vx;arrays[Mesh.ARRAY_TEX_UV]=uv
		arrays[Mesh.ARRAY_COLOR]=cc;arrays[Mesh.ARRAY_INDEX]=ids
		st.create_from_arrays(arrays,Mesh.PRIMITIVE_TRIANGLES)
		st.generate_normals()
		return st.commit()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(vx.size()):
		st.set_uv(uv[i]);st.set_color(cc[i]);st.add_vertex(vx[i])
	for i in ids:st.add_index(i)
	if not near:
		var start:int=vx.size()
		for edge in range(4):
			for k in range(count-1):
				var a:int=k if edge==0 else (count-1)*count+k if edge==1 else k*count if edge==2 else k*count+count-1
				var b:int=a+1 if edge<2 else a+count
				var v0:Vector3=vx[a];var v1:Vector3=vx[b]
				var u0:Vector2=uv[a];var u1:Vector2=uv[b]
				for j in range(4):
					st.set_uv(u0 if j%2==0 else u1);st.set_color(cc[a] if j%2==0 else cc[b])
					var v:Vector3=v0 if j%2==0 else v1
					if j>=2:v.y-=5.5
					st.add_vertex(v)
				for idx in [0,1,3,0,3,2,0,3,1,0,2,3]:st.add_index(start+idx)
				start+=4
	st.generate_normals()
	return st.commit()

func _multi(parent:Node3D,mesh:Mesh,mat:Material,transforms:Array[Transform3D],label:String)->void:
	if transforms.is_empty():return
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh;mm.instance_count=transforms.size()
	for i in range(transforms.size()):mm.set_instance_transform(i,transforms[i])
	var n:=MultiMeshInstance3D.new();n.name=label;n.multimesh=mm;n.material_override=mat
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(n)
	# Keep exact source positions for the native headless geometry audit.
	# The dummy renderer does not expose MultiMesh instance transforms.
	if OS.has_feature("editor") and label in ["WeatheredOutcropBatches","WildernessGroundGrass","WildernessGroundFerns","WildernessRuinStoneRemnants","LuminousHighwayFungalCaps","HighwayFungalStems"]:
		var points:=PackedVector3Array()
		for transform in transforms:points.append(transform.origin)
		n.set_meta("source_instance_origins",points)

func _decorate(tile:Node3D,key:Vector2i,near:bool)->void:
	var rng:=RandomNumberGenerator.new();rng.seed=absi(key.x*73856093+key.y*19349663)+14227
	var sx:float=ORIGIN+key.x*TILE;var sz:float=ORIGIN+key.y*TILE
	var trees:Array[Transform3D]=[];var rocks:Array[Transform3D]=[]
	var bare:Array[Transform3D]=[];var caps:Array[Transform3D]=[];var stems:Array[Transform3D]=[]
	var biome:float=0.5+0.5*sin(sx*.0015+sz*.0014)*cos(sz*.0021-sx*.0011)
	var amount:int=roundi(lerpf(25.0,90.0,biome)) if near else roundi(lerpf(6.0,24.0,biome))
	for i in range(amount):
		var x:float=sx+rng.randf_range(2.0,TILE-2.0);var z:float=sz+rng.randf_range(2.0,TILE-2.0)
		if _pad_mask(x,z) or _surface_road_info(x,z).x<11.0:continue
		var y:float=height_at(x,z) if near else terrain_height(x,z)
		var scale:float=rng.randf_range(0.85,1.65)
		var t:=Transform3D(Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3(scale,scale,scale)),Vector3(x-sx,y,z-sz))
		if i%5==0 or biome<.22:
			t.basis=t.basis.scaled(Vector3(2.4,1.3,1.8));rocks.append(t)
		else:trees.append(t)
	# Authored highway scenery: visible grove clusters, tall twisted silhouettes,
	# luminous fungus and jagged monoliths flank each travelled road. The path and
	# terrain remain exactly the already-verified physical surfaces.
	var seen:Dictionary={}
	var start_cell:=Vector2i(floori((sx-32.0)/64.0),floori((sz-32.0)/64.0))
	var end_cell:=Vector2i(floori((sx+TILE+32.0)/64.0),floori((sz+TILE+32.0)/64.0))
	for ix in range(start_cell.x,end_cell.x+1):
		for iz in range(start_cell.y,end_cell.y+1):
			var ck:=Vector2i(ix,iz)
			if not road_cells.has(ck):continue
			for seg in road_cells[ck]:
				var a:Vector2=seg.a;var b:Vector2=seg.b
				var mid:Vector2=(a+b)*0.5
				var mark:=Vector2i(roundi(mid.x*3.0),roundi(mid.y*3.0))
				if seen.has(mark):continue
				seen[mark]=true
				var seed:int=absi(mark.x*3241+mark.y*7369)
				if seed%(3 if near else 5)!=0:continue
				var direction:Vector2=(b-a).normalized();var normal:=Vector2(-direction.y,direction.x)
				var local_rng:=RandomNumberGenerator.new();local_rng.seed=seed+193
				for side in [-1.0,1.0]:
					for g in range(3 if near else 1):
						var loc:=mid+normal*float(side)*local_rng.randf_range(16.0,31.0)+direction*local_rng.randf_range(-7.0,7.0)
						if _key(Vector3(loc.x,0,loc.y))!=key or _pad_mask(loc.x,loc.y) or _surface_road_info(loc.x,loc.y).x<13.0:continue
						var y:float=height_at(loc.x,loc.y) if near else terrain_height(loc.x,loc.y)
						var scale:float=local_rng.randf_range(1.1,2.05)
						var basis:=Basis(Vector3.UP,local_rng.randf_range(-PI,PI)).scaled(Vector3(scale,scale*local_rng.randf_range(.85,1.18),scale))
						var transform:=Transform3D(basis,Vector3(loc.x-sx,y,loc.y-sz))
						if g==0 and seed%7==0:
							transform.basis=transform.basis.scaled(Vector3(1.5,2.6,1.4));rocks.append(transform)
						elif seed%5==0:bare.append(transform)
						else:trees.append(transform)
						if near and g==0 and seed%3==0:
							for q in range(3):
								var fungi:=loc+Vector2(local_rng.randf_range(-3,3),local_rng.randf_range(-3,3))
								if _surface_road_info(fungi.x,fungi.y).x<12.0:continue
								var fy:float=height_at(fungi.x,fungi.y);var fs:float=local_rng.randf_range(.65,1.7)
								stems.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*fs),Vector3(fungi.x-sx,fy,fungi.y-sz)))
								caps.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*fs),Vector3(fungi.x-sx,fy,fungi.y-sz)))
	# Restore sheltered tree groves in the bare moor biome without altering
	# authored terrain, rock locations, roads or any existing random stream.
	# The same far-model silhouettes persist at every streaming radius.
	var grove:Array[Transform3D]=_moor_groves(key,biome,near)
	# Dense, bounded copses give selected forest cells a real sheltered
	# silhouette. Reuse the same two batches and near/far root positions.
	var woodland:Array[Transform3D]=_woodland_copse(key,biome,near)
	grove.append_array(woodland)
	trees.append_array(grove)
	if near and not grove.is_empty():_grove_trunks(tile,grove)
	if OS.has_feature("editor"):
		tile.set_meta("woodland_copse_roots",woodland)
	if near:tile.set_meta("native_living_tree_roots",trees.duplicate())
	_multi(tile,trunk_far,bark,trees,"AncientWildernessTrunks")
	_multi(tile,trunk_far,bark,bare,"DeadGnarledHighwayTrees")
	_multi(tile,mushroom_cap,mushroom_cap_mat,caps,"LuminousHighwayFungalCaps")
	_multi(tile,mushroom_stem,mushroom_stem_mat,stems,"HighwayFungalStems")
	_multi(tile,leaf_far,leaf,trees,"AncientWildernessCanopy")
	_multi(tile,rock_mesh,rock,rocks,"WeatheredOutcropBatches")
	if near:
		# All near-field outcrops have their exact rendered surfaces. A
		# single static shape per cell avoids separate bodies for rocks.
		_rock_solids(tile,rocks)
		_ground_clusters(tile,key,trees,rocks)
		_decorate_camps(tile,key)

# Two small uneven copses break up the vast treeless hill silhouette. Only
# low-density barren cells gain trees; all existing landmarks stay intact.
func _moor_groves(key:Vector2i,biome:float,near:bool)->Array[Transform3D]:
	var result:Array[Transform3D]=[]
	if biome>=.29:return result
	var sx:float=ORIGIN+key.x*TILE;var sz:float=ORIGIN+key.y*TILE
	var rng:=RandomNumberGenerator.new();rng.seed=absi(key.x*59333411+key.y*18008327)+811699
	for c in range(2):
		var center:=Vector2(sx+rng.randf_range(22.,TILE-22.),sz+rng.randf_range(22.,TILE-22.))
		for i in range(7):
			var angle:float=i*2.399963+rng.randf_range(-.28,.28)
			var radius:float=4.+4.5*sqrt(float(i))+rng.randf_range(-1.,1.)
			var loc:=center+Vector2(cos(angle),sin(angle))*radius
			var scale:float=rng.randf_range(.83,1.55)
			var yaw:float=rng.randf_range(-PI,PI)
			var stretch:float=rng.randf_range(.89,1.15)
			if _key(Vector3(loc.x,0,loc.y))!=key or _pad_mask(loc.x,loc.y) or _surface_road_info(loc.x,loc.y).x<18.:continue
			if realm.has_method("water_surface_at") and is_finite(realm.water_surface_at(loc.x,loc.y)):continue
			var terrain_y:float=terrain_height(loc.x,loc.y)
			if absf(terrain_height(loc.x+1.,loc.y+1.)-terrain_y)>.86:continue
			var y:float=height_at(loc.x,loc.y) if near else terrain_y
			var basis:=Basis(Vector3.UP,yaw).scaled(Vector3(scale,scale*stretch,scale))
			result.append(Transform3D(basis,Vector3(loc.x-sx,y,loc.y-sz)))
	return result

# At most 12 extra trees in one third of suitable cells, no new mesh,
# texture, draw call or shadow budget. Reconstruct the original near-cell
# placements from the exact same RNG to avoid intersecting rocks and trunks
# at both LODs without depending on a tile's current streaming radius.
func _woodland_copse(key:Vector2i,biome:float,near:bool)->Array[Transform3D]:
	var result:Array[Transform3D]=[]
	if biome<.57 or posmod(key.x+key.y*2,3)!=0:return result
	var sx:float=ORIGIN+key.x*TILE;var sz:float=ORIGIN+key.y*TILE
	var original:=RandomNumberGenerator.new();original.seed=absi(key.x*73856093+key.y*19349663)+14227
	var reserved:=PackedVector2Array()
	for i in range(roundi(lerpf(25.,90.,biome))):
		var loc:=Vector2(sx+original.randf_range(2.,TILE-2.),sz+original.randf_range(2.,TILE-2.))
		if _pad_mask(loc.x,loc.y) or _surface_road_info(loc.x,loc.y).x<11.:continue
		reserved.append(loc)
		original.randf_range(.85,1.65)
		original.randf_range(-PI,PI)
	var rng:=RandomNumberGenerator.new();rng.seed=absi(key.x*68417831+key.y*97431511)+647255
	var center:=Vector2(sx+rng.randf_range(28.,TILE-28.),sz+rng.randf_range(28.,TILE-28.))
	# A few attempts find a forest pocket beside rather than across the road.
	for attempt in range(5):
		if not _pad_mask(center.x,center.y) and _road_info(center.x,center.y).x>=58.:break
		center=Vector2(sx+rng.randf_range(28.,TILE-28.),sz+rng.randf_range(28.,TILE-28.))
	for i in range(25):
		if result.size()>=12:break
		var angle:float=i*2.399963+rng.randf_range(-.18,.18)
		var r:float=2.7+3.55*sqrt(float(i))+rng.randf_range(-.6,.6)
		var loc:=center+Vector2(cos(angle),sin(angle))*r
		var scale:float=rng.randf_range(1.15,1.90)
		var yaw:float=rng.randf_range(-PI,PI)
		var stretch:float=rng.randf_range(.90,1.19)
		if _key(Vector3(loc.x,0,loc.y))!=key or _pad_mask(loc.x,loc.y) or _road_info(loc.x,loc.y).x<42.:continue
		if realm.has_method("water_surface_at") and is_finite(realm.water_surface_at(loc.x,loc.y)):continue
		var terrain_y:=terrain_height(loc.x,loc.y)
		if absf(terrain_height(loc.x+1.,loc.y+1.)-terrain_y)>.75:continue
		var intersects:=false
		for at in reserved:
			if loc.distance_squared_to(at)<16.0:intersects=true;break
		if intersects:continue
		reserved.append(loc)
		var y:float=height_at(loc.x,loc.y) if near else terrain_y
		var basis:=Basis(Vector3.UP,yaw).scaled(Vector3(scale,scale*stretch,scale))
		result.append(Transform3D(basis,Vector3(loc.x-sx,y,loc.y-sz)))
	return result

func _grove_trunks(tile:Node3D,grove:Array[Transform3D])->void:
	# Exact rendered bark triangles within the walkable lower trunk. One
	# static batch per terrain tile, no dynamic bodies or canopy colliders.
	var raw:PackedVector3Array=trunk_far.get_faces()
	var lower:PackedVector3Array=PackedVector3Array()
	for i in range(0,raw.size(),3):
		var a:=raw[i];var b:=raw[i+1];var c:=raw[i+2]
		if minf(a.y,minf(b.y,c.y))>2.1:continue
		if (b-a).cross(c-a).length_squared()<.000000001:continue
		lower.append_array(PackedVector3Array([a,b,c]))
	if lower.is_empty():return
	var faces:=PackedVector3Array();faces.resize(lower.size()*grove.size())
	var index:=0
	for tr in grove:
		for vertex in lower:faces[index]=tr*vertex;index+=1
	var body:=StaticBody3D.new();body.name="MoorGroveTrunkSolids";tile.add_child(body)
	Traversal.set_faces_shape(body,faces,"moor_grove_trunk")
	if OS.has_feature("editor"):body.set_meta("grove_count",grove.size())

func _rock_solids(tile:Node3D,rocks:Array[Transform3D])->void:
	if rocks.is_empty():return
	var raw:PackedVector3Array=rock_mesh.get_faces()
	var local_faces:=PackedVector3Array()
	for i in range(0,raw.size(),3):
		if (raw[i+1]-raw[i]).cross(raw[i+2]-raw[i]).length_squared()>.000000001:
			local_faces.append(raw[i]);local_faces.append(raw[i+1]);local_faces.append(raw[i+2])
	var faces:=PackedVector3Array();faces.resize(local_faces.size()*rocks.size())
	var i:=0
	for tr in rocks:
		for v in local_faces:faces[i]=tr*v;i+=1
	var body:=StaticBody3D.new();body.name="WildernessOutcropSolids";tile.add_child(body)
	Traversal.set_faces_shape(body,faces,"wilderness_outcrop")

func _ground_clusters(tile:Node3D,key:Vector2i,trees:Array[Transform3D],rocks:Array[Transform3D])->void:
	var sx:float=ORIGIN+key.x*TILE;var sz:float=ORIGIN+key.y*TILE
	var rng:=RandomNumberGenerator.new();rng.seed=absi(key.x*30937+key.y*85793)+240118
	var anchors:Array[Vector2]=[]
	# A bounded, independently seeded sample around existing large props.
	# Preserve all previous route / gameplay coordinates and RNG ordering.
	var landmarks:Array[Transform3D]=trees.duplicate();landmarks.append_array(rocks)
	for i in range(mini(landmarks.size(),12)):
		var tr:Transform3D=landmarks[int(float(i)*landmarks.size()/mini(landmarks.size(),12))]
		anchors.append(Vector2(sx+tr.origin.x,sz+tr.origin.z)+Vector2(rng.randf_range(-3,3),rng.randf_range(-3,3)))
	var start:=Vector2i(floori(sx/64.),floori(sz/64.));var end:=Vector2i(floori((sx+TILE)/64.),floori((sz+TILE)/64.))
	for ix in range(start.x-1,end.x+2):
		for iz in range(start.y-1,end.y+2):
			var ck:=Vector2i(ix,iz)
			for seg in road_cells.get(ck,[]):
				if anchors.size()>=24:break
				var mid:Vector2=(seg.a+seg.b)*.5
				var vector:Vector2=(seg.b-seg.a).normalized()
				var loc:=mid+Vector2(-vector.y,vector.x)*rng.randf_range(10.8,15.)*(-1. if rng.randf()<.5 else 1.)
				if _key(Vector3(loc.x,0,loc.y))==key:anchors.append(loc)
	var grass_trans:Array[Transform3D]=[];var fern_trans:Array[Transform3D]=[]
	for p in anchors:
		for j in range(7):
			var loc:=p+Vector2(rng.randf_range(-2.4,2.4),rng.randf_range(-2.4,2.4))
			if _key(Vector3(loc.x,0,loc.y))!=key or _pad_mask(loc.x,loc.y) or _surface_road_info(loc.x,loc.y).x<10.2:continue
			var height:float=height_at(loc.x,loc.y)
			var scale:float=rng.randf_range(.8,1.45)
			var tr:=Transform3D(Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3.ONE*scale),Vector3(loc.x-sx,height-.015,loc.y-sz))
			if j==0:fern_trans.append(tr)
			else:grass_trans.append(tr)
	_multi(tile,ground_grass,ground_foliage,grass_trans,"WildernessGroundGrass")
	_multi(tile,ground_fern,ground_foliage,fern_trans,"WildernessGroundFerns")

func _decorate_camps(tile:Node3D,key:Vector2i)->void:
	# Original textured ruined masonry arranged around genuine enemy camp clearings.
	var sx:float=ORIGIN+key.x*TILE;var sz:float=ORIGIN+key.y*TILE
	for camp in camps:
		var p:Vector2=camp.xz
		if _key(Vector3(p.x,0,p.y))!=key:continue
		var rng:=RandomNumberGenerator.new();rng.seed=absi(roundi(p.x*98.0+p.y*151.0))
		var pieces:Array[Transform3D]=[]
		
		for j in range(8):
			var a:float=TAU*j/8.0
			if j==2 or j==6:continue
			var loc:=p+Vector2(cos(a),sin(a))*rng.randf_range(7.0,9.0)
			var h:float=rng.randf_range(.7,2.8)
			var at:=Vector3(loc.x-sx,height_at(loc.x,loc.y)+h*0.42,loc.y-sz)
			pieces.append(Transform3D(Basis(Vector3.UP,-a).scaled(Vector3(rng.randf_range(1.8,3.4),h,.65)),at))
		_multi(tile,ruin_mesh,ruin_stone,pieces,"WildernessRuinStoneRemnants")
		# The original perimeter positions and open north/south entry gaps
		# remain; each actual irregular closed stone face is now physical.
		var local_faces:PackedVector3Array=ruin_mesh.get_faces()
		var physical:=PackedVector3Array()
		for tr in pieces:
			for i in range(0,local_faces.size(),3):
				var a:Vector3=tr*local_faces[i]
				var b:Vector3=tr*local_faces[i+1]
				var c:Vector3=tr*local_faces[i+2]
				if (b-a).cross(c-a).length_squared()>.00000001:physical.append_array(PackedVector3Array([a,b,c]))
		var body:=StaticBody3D.new()
		body.name="WildernessRuinStoneSolids"
		tile.add_child(body)
		Traversal.set_faces_shape(body,physical,"wilderness_ruin_remnant")
		body.set_meta("native_ruin_piece_count",pieces.size())
		body.set_meta("native_ruin_triangles",physical.size()/3)
		var ring:Array[Transform3D]=[]
		for j in range(8):
			var a:float=TAU*j/8.0
			var loc:=p+Vector2(cos(a),sin(a))*1.4
			ring.append(Transform3D(Basis.IDENTITY.scaled(Vector3(.56,.40,.56)),Vector3(loc.x-sx,height_at(loc.x,loc.y)+.18,loc.y-sz)))
		_multi(tile,rock_mesh,rock,ring,"AbandonedCampFireRing")

func _cache_mesh(key:Vector2i,near:bool,mesh:ArrayMesh)->Dictionary:
	var cache_key:=Vector3i(key.x,key.y,1 if near else 0)
	var collider:ConcavePolygonShape3D=null
	if near:
		collider=mesh.create_trimesh_shape()
		collider.backface_collision=true
	var data:Dictionary={"mesh":mesh,"shape":collider}
	tile_geometry_cache[cache_key]=data
	tile_cache_order.erase(cache_key);tile_cache_order.append(cache_key)
	while tile_cache_order.size()>TILE_CACHE_LIMIT:
		tile_geometry_cache.erase(tile_cache_order.pop_front())
	return data

func _geometry_for(key:Vector2i,near:bool)->Dictionary:
	var cache_key:=Vector3i(key.x,key.y,1 if near else 0)
	if tile_geometry_cache.has(cache_key):
		cache_hits+=1
		tile_cache_order.erase(cache_key);tile_cache_order.append(cache_key)
		return tile_geometry_cache[cache_key]
	return _cache_mesh(key,near,_tile_mesh(key,near))

func _make_tile(key:Vector2i,near:bool)->void:
	if not _valid(key):return
	if tiles.has(key):
		if bool(tiles[key].near)==near:return
		var old:Node3D=tiles[key].node
		remove_child(old);old.queue_free();tiles.erase(key)
	var chunk:=Node3D.new();chunk.name="TerrainTile_%d_%d"%[key.x,key.y]
	chunk.position=Vector3(ORIGIN+key.x*TILE,0,ORIGIN+key.y*TILE);add_child(chunk)
	var geometry:=_geometry_for(key,near)
	var m:=MeshInstance3D.new();m.mesh=geometry.mesh;m.material_override=material
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;chunk.add_child(m)
	if near:
		var body:=StaticBody3D.new();body.name="PhysicalTerrainLayer7";body.collision_layer=7;body.collision_mask=0;chunk.add_child(body)
		var cs:=CollisionShape3D.new();cs.shape=geometry.shape;body.add_child(cs)
	_decorate(chunk,key,near)
	tiles[key]={"node":chunk,"near":near};created_count+=1

func _requeue(center:Vector2i)->void:
	current=center;pending.clear();stream_job.clear()
	var radius:int=2 if quality=="low" else (3 if quality=="medium" else 5)
	var want:Dictionary={}
	for dx in range(-radius,radius+1):
		for dz in range(-radius,radius+1):
			var k:=center+Vector2i(dx,dz)
			if not _valid(k):continue
			var distance:int=maxi(absi(dx),absi(dz))
			var near:bool=distance<=1
			want[k]=near
			if not tiles.has(k) or bool(tiles[k].near)!=near:
				pending.append({"key":k,"near":near,"priority":distance*10+absi(dx)+absi(dz)})
	pending.sort_custom(func(a,b):return a.priority<b.priority)
	for k in tiles.keys():
		if not want.has(k):
			var n:Node3D=tiles[k].node;remove_child(n);n.queue_free();tiles.erase(k)

func _update_wilderness_palette()->void:
	if not ("day_night" in realm) or not is_instance_valid(realm.day_night):return
	var daylight:float=clampf(float(realm.day_night.daylight),0.,1.)
	if absf(daylight-wilderness_daylight)<.012 and daylight>0. and daylight<1.:return
	if daylight==wilderness_daylight:return
	wilderness_daylight=daylight
	if is_instance_valid(material):material.set_shader_parameter("wilderness_daylight",daylight)
	if is_instance_valid(leaf):leaf.albedo_color=Color(.43,.59,.56).lerp(Color(.66,.79,.56),daylight)
	if is_instance_valid(ground_foliage):ground_foliage.albedo_color=Color(.70,.77,.86).lerp(Color(.90,.95,.85),daylight)

func ensure_at(p:Vector3)->void:
	_update_wilderness_palette()
	# Explicit synchronous safe landing (new game/continue/debug teleport).
	var c:=_key(p);_requeue(c)
	for dx in range(-1,2):
		for dz in range(-1,2):
			_make_tile(c+Vector2i(dx,dz),true)
	# Remove already satisfied queued entries; don't stall the cosmetic queue.
	pending=pending.filter(func(entry):return not tiles.has(entry.key) or bool(tiles[entry.key].near)!=bool(entry.near))
	if is_instance_valid(microdetail):microdetail.tick(p,true)
	_update_tree_lod(p)
	_update_tree_shadows(p)

func tick(p:Vector3)->void:
	var c:=_key(p)
	if c!=current:_requeue(c)
	# Real physical current-cell safety is never deferred, even during warp.
	if _valid(c) and (not tiles.has(c) or not bool(tiles[c].near)):_make_tile(c,true)
	stream_tick+=1
	if stream_tick%12==0:
		_update_wilderness_palette()
		_update_tree_lod(p);_update_tree_shadows(p)
	if is_instance_valid(microdetail):microdetail.tick(p)
	if pending.is_empty():return
	var next:Dictionary=pending[0]
	var key:Vector2i=next.key;var near:bool=next.near
	if tiles.has(key) and bool(tiles[key].near)==near:
		pending.pop_front();stream_job.clear();return
	var cache_key:=Vector3i(key.x,key.y,1 if near else 0)
	if tile_geometry_cache.has(cache_key):
		pending.pop_front();stream_job.clear();_make_tile(key,near);return
	# Yield the sampling across frames; retain old coarse visual until complete.
	# At normal/Creator speed neighboring 160m cells are far ahead. Explicit
	# teleport and a current-cell crossing still synchronously ensure collision.
	if stream_job.is_empty():
		stream_job=_new_mesh_job(key,near)
	if int(stream_job.row)<int(stream_job.count):
		_sample_mesh_rows(stream_job,STREAM_ROWS_LIMIT,STREAM_ROW_BUDGET_US)
		return
	# Split the measured mesh/collider/decor cost spike across ticks.
	# Keep the currently rendered coarse tile until all native resources are
	# ready; the next cached-geometry branch atomically activates actual
	# near terrain collision and scenery. Explicit/current cell remains sync.
	if not stream_job.has("finished_mesh"):
		stream_job["finished_mesh"]=_finish_mesh_job(stream_job)
		return
	var mesh:Mesh=stream_job.finished_mesh
	_cache_mesh(key,near,mesh)
	# Next tick hits the cache and activates the complete new tile.

# Only the current tile and directly adjacent tile edges get detailed
# crowns; each tile uses the same three instanced surfaces and exact positions.
func set_simple_canopy(enabled:bool)->void:
	simple_canopy_requested=enabled
	if enabled and canopy_wind_material==null and is_instance_valid(leaf):
		canopy_wind_material=CanopyWind.make(leaf)
	if not enabled:
		for item in tiles.values():
			var l:MultiMeshInstance3D=item.node.get_node_or_null("AncientWildernessCanopy")
			if l!=null:l.material_override=leaf

func update_canopy_wind_time(t:float)->void:
	if CanopyWind.permitted(realm,simple_canopy_requested):
		CanopyWind.clock(canopy_wind_material,leaf,t,float(realm.day_night.daylight) if is_instance_valid(realm.day_night) else 1.)

func _update_tree_lod(p:Vector3)->void:
	for item in tiles.values():
		if not bool(item.near):continue
		var n:Node3D=item.node
		var x:float=clampf(p.x,n.position.x,n.position.x+TILE)
		var z:float=clampf(p.z,n.position.z,n.position.z+TILE)
		var d:float=Vector2(p.x-x,p.z-z).length()
		var pressure:bool=bool(realm.get("mobile_scene")) and int(realm.get("perf_tier"))>=2 if "mobile_scene" in realm and "perf_tier" in realm else false
		var t:MultiMeshInstance3D=n.get_node_or_null("AncientWildernessTrunks")
		if t==null:continue
		var bound:float=35.0 if quality=="high" else 21.0
		var near:bool=quality!="low" and not pressure and d<bound+(7.0 if t.multimesh.mesh==trunk_mesh else -5.0)
		var wood:Mesh=trunk_mesh if near else trunk_far
		var crown:Mesh=leaf_mesh if near else leaf_far
		if t.multimesh.mesh!=wood:t.multimesh.mesh=wood
		var detail_bark:bool=near and (quality=="high" or (quality=="medium" and _key(p)==_key(n.position)))
		var chosen_bark:Material=bark_near if detail_bark else bark
		if t.material_override!=chosen_bark:t.material_override=chosen_bark
		var l:MultiMeshInstance3D=n.get_node_or_null("AncientWildernessCanopy")
		if l!=null:
			if l.multimesh.mesh!=crown:l.multimesh.mesh=crown
			var chosen:Material=canopy_wind_material if near and CanopyWind.permitted(realm,simple_canopy_requested) else leaf
			if l.material_override!=chosen:l.material_override=chosen


func stats()->Dictionary:
	var near:int=0
	for k in tiles.keys():
		if tiles[k].near:near+=1
	return {"active":tiles.size(),"physical":near,"pending":pending.size(),"created_total":created_count,"geometry_cache":tile_geometry_cache.size(),"cache_hits":cache_hits}
