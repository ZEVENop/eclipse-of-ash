extends Control
## Dynamic X/Z map. One shared indexed road network serves both HUD and full map.
signal waypoint_selected(position:Vector3)
signal world_point_selected(position:Vector3)
signal destination_selected(position:Vector3,display_name:String)
signal view_changed(overview:bool)
const ATLAS_DIR:="res://assets/maps/"
const MAP_FONT=preload("res://assets/maps/atlas_serif.ttf")
const ROSTER=preload("res://world/monster_roster_v13.gd")
const ICON_TYPES:Array[String]=["city","village","royal","castle","boss","dragon","frost","camp","monster","shrine"]
var atlas_page:=0 # 0 entire realm, 1 the boss-rich 800m heartlands, 2 local/player
var pin_hit_regions:Array[Dictionary]=[]
var tab_hit_regions:Array[Rect2]=[]
var icons:Dictionary={}
var maps:Dictionary={}
var selected_pin_name:=""
var sidebar_scroll:=0
# Pointer indices remain distinct when two fingers touch the atlas. An entire
# multi-touch gesture is never eligible to select a waypoint, even after the
# first finger lifts.
const TAP_SLOP:=8.0
const SCROLL_STEP:=22.0
const MIN_VIEW_SPAN:=96.0
const MOUSE_POINTER:=-2
var pointers:Dictionary={}
var gesture_cancelled:=false
var scroll_anchor_y:=0.0
var view_manually_controlled:=false
var view_span:=0.0
var view_origin:=Vector2.ZERO
var hostile_positions:=PackedVector2Array()
var hostile_labels:=PackedStringArray()
var survival_map:=false
var survival_objectives:Array[Dictionary]=[]
const FALLBACK_EXTENT:=400.0
const SEG_CELL:=128.0
const NODE_CELL:=8.0
var compact:=true
var overview:=false
var player_world:=Vector3.ZERO
var goal_world:=Vector3.ZERO
var route:PackedVector2Array
var active_route:PackedVector2Array
var roads:Array[PackedVector2Array]=[]
var overview_roads:Array[PackedVector2Array]=[]
var map_realm:Node
var graph:=AStar2D.new()
var node_cells:Dictionary={}
var segment_cells:Dictionary={}
var segments:Array[Vector4]=[]
var pins:Array=[]
var cached_path:PackedVector2Array
var path_start:=Vector2(INF,INF)
var path_goal:=Vector2(INF,INF)
var extent:float=FALLBACK_EXTENT
var realm_center:=Vector2.ZERO
var is_pocket_map:=false
var range_min:float=-FALLBACK_EXTENT
var range_max:float=FALLBACK_EXTENT
var heading:=0.0:
	set(value):
		if absf(heading-value)<0.003:return
		heading=value
		if is_visible_in_tree():queue_redraw()
var gold:=Color("#e4be70")
var ink:=Color("#181831")
var path_connected:=false
var route_distance:float=0.0
var cached_distance:float=0.0

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE if compact else Control.MOUSE_FILTER_STOP
	set_process_input(not compact)
	# Imported maps are static, baked relief, not a live secondary 3D camera.
	for kind in ICON_TYPES:
		icons[kind]=load(ATLAS_DIR+kind+".png")
	if not compact:
		maps["realm"]=load(ATLAS_DIR+"realm_relief.jpg")
		maps["heart"]=load(ATLAS_DIR+"heart_relief.jpg")
		maps["blood"]=load(ATLAS_DIR+"red_sea.jpg")

func set_overview(value:bool)->void:
	_switch_page(0 if value else 2)

func _switch_page(index:int)->void:
	atlas_page=clampi(index,0,2)
	overview=atlas_page==0
	# Tabs are useful shortcuts/recenter buttons, not the only means of zoom.
	view_manually_controlled=false
	view_span=0.0
	view_changed.emit(overview)
	queue_redraw()

func _notification(what:int)->void:
	if what==NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		pointers.clear()
		gesture_cancelled=false

func _clamped_origin(center:Vector2,span:float)->Vector2:
	var half:=span*.5
	return center.clamp(realm_center+Vector2.ONE*(-extent+half),realm_center+Vector2.ONE*(extent-half))

func _unproject(point:Vector2)->Vector2:
	return _origin()+(point-_map_center())/maxf(.0001,_zoom())

func _transform_view(old_anchor:Vector2,new_anchor:Vector2,magnification:float=1.0)->void:
	if _atlas_rect().size.x<=1.0:return
	# Keep the same world coordinate beneath the drag/pinch midpoint. Only
	# reaching the actual edge of the kingdom permits the anchor to slip.
	var anchor_world:=_unproject(old_anchor)
	var next_span:=clampf(_map_span()/maxf(.01,magnification),24.0 if is_pocket_map else MIN_VIEW_SPAN,extent*2.0)
	var next_zoom:=_atlas_rect().size.x/next_span
	view_origin=_clamped_origin(anchor_world-(new_anchor-_map_center())/next_zoom,next_span)
	view_span=next_span
	view_manually_controlled=true
	queue_redraw()

func _atlas_rect()->Rect2:
	var width:=minf(size.y-58.0,size.x*.65-14.0)
	return Rect2(Vector2(12.0,40.0),Vector2(width,width))

func _map_center()->Vector2:
	return size*.5 if compact else _atlas_rect().get_center()

func _map_span()->float:
	if compact:return 112.0
	if view_manually_controlled:return view_span
	if atlas_page==0:return extent*2.0
	if atlas_page==1:return minf(112.0,extent*2.0) if is_pocket_map else minf(extent,400.0)*2.0
	return minf(76.0,extent*2.0) if is_pocket_map else minf(340.0,extent*2.0)

func _pin_kind(pin:Dictionary)->String:
	var name_:String=str(pin.get("name","")).to_lower()
	var kind:String=str(pin.get("poi",""))
	if name_.begins_with("cursed") and name_.ends_with("approach"):return "colossi"
	if kind=="dragon" or "dragon" in name_:
		return "frost" if "frost" in name_ else "dragon"
	if name_.begins_with("thornwick · sanctuary"):return "village"
	if name_.begins_with("obsidian castle"):return "castle"
	if "dread citadel" in name_:return "boss"
	return kind

func _pin_label(pin:Dictionary)->String:
	var name_:String=str(pin.get("name",""))
	if name_.begins_with("Thornwick · Sanctuary"):return "Thornwick"
	if name_.begins_with("Royal Palace"):return "Royal Palace"
	if _pin_kind(pin)=="graveyard":return name_.replace(" · "," ")
	if _pin_kind(pin)=="lake":return "Moon Lake"
	if _pin_kind(pin)=="colossi":return name_.replace(" Approach","")
	if "Elder Tree Rest" in name_:return "Elder Tree Rest"
	var roster_id:=str(pin.get("roster_id",""))
	if not roster_id.is_empty():
		var record:=ROSTER.get_record(roster_id)
		if not record.is_empty():return str(record.name).get_slice(" / ",0)
	if _pin_kind(pin) in ["dragon","frost"]:
		if "Frost" in name_:return "Frost Wyvern"
		if "Black" in name_ or "Onyx" in name_:return "Black Onyx Dragon"
		if "Ember" in name_ or "Fire" in name_:return "Ember Dragon"
		return name_.get_slice(" · ",0)
	if "Goblin King" in name_ or "Giant Goblin Chief" in name_:return "Giant Goblin Chief"
	if "Dread Citadel" in name_:return "Dread Citadel"
	if "Plague Weaver" in name_:return "Warden / Weaver"
	if "Mirror Mask" in name_:return "Mirror Mask"
	if "War of" in name_:return "Eclipse War"
	return name_.get_slice(" · ",0).get_slice(" • ",0)

func set_survival_objectives(active:bool, objectives:Array[Dictionary])->void:
	if survival_map==active and survival_objectives==objectives:return
	if survival_map!=active:sidebar_scroll=0
	survival_map=active
	survival_objectives=objectives
	if is_visible_in_tree():queue_redraw()

func _display_pins()->Array:
	if not survival_map:return pins
	var result:Array=[]
	# Keep geography and actual scenic landmarks, but no dead campaign-only
	# combat destinations or absent services in the infected kingdom.
	for pin in pins:
		if _pin_kind(pin) not in ["boss","dragon","frost","monster","camp","portal","graveyard","shop","forge","tavern","riel"]:
			result.append(pin)
	for pin in survival_objectives:
		if int(pin.remaining)>0:result.append(pin)
	return result

func _is_encounter(pin:Dictionary)->bool:
	return _pin_kind(pin) in ["boss","dragon","frost","monster"]

func _cell(p:Vector2,n:float)->Vector2i:
	return Vector2i(floori(p.x/n),floori(p.y/n))

func _get_extent(realm:Node)->float:
	if is_instance_valid(realm) and realm.has_method("world_extent"):
		return maxf(48.0,float(realm.world_extent())) if realm.has_method("map_center_world") else maxf(FALLBACK_EXTENT,float(realm.world_extent()))
	if is_instance_valid(realm) and "MAP_HALF" in realm:
		return maxf(FALLBACK_EXTENT,float(realm.get("MAP_HALF")))
	return FALLBACK_EXTENT

func _add_segment(a:Vector2,b:Vector2)->void:
	if a.distance_squared_to(b)<0.001:return
	var index:=segments.size()
	segments.append(Vector4(a.x,a.y,b.x,b.y))
	var lo:=_cell(Vector2(minf(a.x,b.x),minf(a.y,b.y)),SEG_CELL)
	var hi:=_cell(Vector2(maxf(a.x,b.x),maxf(a.y,b.y)),SEG_CELL)
	for x in range(lo.x,hi.x+1):
		for y in range(lo.y,hi.y+1):
			var cell:=Vector2i(x,y)
			if not segment_cells.has(cell):segment_cells[cell]=[]
			segment_cells[cell].append(index)

func _sample(arr:PackedVector2Array,step:float)->PackedVector2Array:
	# Arc-length sampling retains endpoints and sharp bends, avoiding an
	# accidental vertex explosion on kilometre-long detailed road strips.
	var result:=PackedVector2Array([arr[0]])
	var leftover:=0.0
	for i in range(arr.size()-1):
		var a:=arr[i]
		var b:=arr[i+1]
		var distance:=a.distance_to(b)
		if distance<0.001:continue
		var dir:Vector2=(b-a)/distance
		var d:float=step-leftover
		while d<distance:
			result.append(a+dir*d)
			d+=step
		leftover=fmod(leftover+distance,step)
		if i+2<arr.size() and dir.dot((arr[i+2]-b).normalized())<0.87 and result[-1].distance_to(b)>1.0:
			result.append(b)
			leftover=0.0
	if result[-1].distance_to(arr[-1])>0.05:result.append(arr[-1])
	return result

func _make_graph(realm:Node)->void:
	roads.clear()
	overview_roads.clear()
	node_cells.clear()
	segment_cells.clear()
	segments.clear()
	graph.clear()
	pins.clear()
	cached_path.clear()
	path_start=Vector2(INF,INF)
	path_goal=Vector2(INF,INF)
	path_connected=false
	is_pocket_map=is_instance_valid(realm) and realm.has_method("map_center_world")
	realm_center=realm.map_center_world() if is_pocket_map else Vector2.ZERO
	extent=_get_extent(realm)
	range_min=realm_center.y-extent
	range_max=realm_center.y+extent
	if not is_instance_valid(realm):return
	var source:Array=[]
	if realm.has_method("map_paths"):source=realm.map_paths()
	if source.is_empty() and realm.has_method("path_x"):
		var line:=PackedVector2Array()
		for z in range(84,-208,-2):line.append(Vector2(realm.path_x(float(z)),float(z)))
		source.append(line)
	if realm.has_method("get_map_pins"):pins=realm.get_map_pins()
	# The exact Fiend story encounter is on the real bridge centerline.
	# The Warden and Plague Weaver share one arena and are shown as one POI.
	if realm.has_method("path_x") and not is_pocket_map:
		pins.append({"name":"Valley Fiend · Story Boss","x":realm.path_x(-68.0),"z":-68.0,"poi":"boss"})
	# Mob regions are anchored to an actual spawn chosen from the realm, never
	# a guessed coordinate. Full mobile atlas exposes them in the encounter list.
	if realm.has_method("exploration_spawn_points"):
		for region in ["outer forest","deep forest","cave"]:
			var pts:Array=realm.exploration_spawn_points(region)
			if not pts.is_empty():
				var p:Vector3=pts[0]
				pins.append({"name":region.capitalize()+" Hostiles","x":p.x,"z":p.z,"poi":"monster"})
	if realm.has_method("wilderness_camps"):
		for camp in realm.wilderness_camps():
			var p:Vector3=camp.position
			pins.append({"name":str(camp.name)+" · Lv. "+str(camp.get("tier",1)),"x":p.x,"z":p.z,"poi":"camp"})
	# Infer larger authored bounds if a transitional realm predates the extent API.
	for raw in source:
		for v in PackedVector2Array(raw):extent=maxf(extent,maxf(absf(v.x-realm_center.x),absf(v.y-realm_center.y)))
	for pin in pins:
		extent=maxf(extent,maxf(absf(float(pin.get("x",0))-realm_center.x),absf(float(pin.get("z",0))-realm_center.y)))
	range_min=realm_center.y-extent
	range_max=realm_center.y+extent
	var next_id:=0
	var owners:Dictionary={}
	var long_owners:Dictionary={}
	# Physically railed castle descent is only open at its two endpoints.
	# A nearby parallel road node must not create a shortcut through rails.
	var guarded_nodes:Dictionary={}
	var bypass_start:=Vector2.INF;var bypass_end:=Vector2.INF
	if realm.has_method("castle_bypass_route"):
		var bypass:Array=realm.castle_bypass_route()
		if bypass.size()>2:
			bypass_start=Vector2(bypass[0].x,bypass[0].z)
			bypass_end=Vector2(bypass[-1].x,bypass[-1].z)
	var road_id:=0
	for raw in source:
		var arr:=PackedVector2Array(raw)
		if arr.size()<2:continue
		roads.append(arr)
		overview_roads.append(_sample(arr,maxf(9.0,extent/110.0)))
		for i in range(arr.size()-1):
			# Index all true original road segments, not a schematic suggestion.
			_add_segment(arr[i],arr[i+1])
		var guarded_road:bool=bypass_start.is_finite() and ((arr[0].distance_to(bypass_start)<.15 and arr[-1].distance_to(bypass_end)<.15) or (arr[0].distance_to(bypass_end)<.15 and arr[-1].distance_to(bypass_start)<.15))
		var long_road:=extent>1000 and arr[0].distance_to(arr[-1])>400.0
		long_owners[road_id]=long_road
		var sampled:=_sample(arr,10.0 if long_road else 4.0)
		var previous:=-1
		for v in sampled:
			var key:=_cell(v,NODE_CELL)
			var guarded_interruption:bool=guarded_road and minf(v.distance_to(bypass_start),v.distance_to(bypass_end))>.9
			var near_ids:Array[int]=[]
			var id:=-1
			for ox in [-1,0,1]:
				for oy in [-1,0,1]:
					for other in node_cells.get(key+Vector2i(ox,oy),[]):
						var d:float=graph.get_point_position(other).distance_to(v)
						var owner:int=owners.get(other,-1)
						if owner!=road_id and (guarded_interruption or bool(guarded_nodes.get(other,false))):continue
						var join:float=8.0 if long_road or bool(long_owners.get(owner,false)) else 5.0
						if d<1.2:id=other
						elif d<=join and owner!=road_id:near_ids.append(other)
			if id<0:
				id=next_id
				next_id+=1
				graph.add_point(id,v)
				owners[id]=road_id
				if guarded_interruption:guarded_nodes[id]=true
				if not node_cells.has(key):node_cells[key]=[]
				node_cells[key].append(id)
			if previous>=0 and previous!=id and not graph.are_points_connected(previous,id):graph.connect_points(previous,id)
			for other in near_ids:
				if other!=id and not graph.are_points_connected(other,id):graph.connect_points(id,other)
			previous=id
		road_id+=1
	route.clear()
	if not roads.is_empty():route=roads[0]

func _closest(pt:Vector2)->int:
	# Near the road, inspect a tiny local bucket; off-road fall back to exact
	# native nearest search only when no nearby bucket provides a candidate.
	var key:=_cell(pt,NODE_CELL)
	var best:=-1
	var distance:=INF
	for radius in range(0,4):
		for x in range(-radius,radius+1):
			for y in range(-radius,radius+1):
				if radius>0 and abs(x)!=radius and abs(y)!=radius:continue
				for id in node_cells.get(key+Vector2i(x,y),[]):
					var d:=graph.get_point_position(id).distance_squared_to(pt)
					if d<distance:distance=d;best=id
		if best>=0 and distance<pow(float(radius)*NODE_CELL,2.0):return best
	return graph.get_closest_point(pt)

func set_route(hero:Vector3,goal:Vector3,realm:Node)->void:
	player_world=hero
	goal_world=goal
	if map_realm!=realm or roads.is_empty():
		map_realm=realm
		_make_graph(realm)
	var a:=Vector2(hero.x,hero.z)
	var b:=Vector2(goal.x,goal.z)
	active_route.clear()
	if a.distance_to(b)<0.6:
		path_connected=true
		route_distance=a.distance_to(b)
		queue_redraw()
		return
	# Compute only on material movement or destination change. Heading and
	# sub-metre movement still update the arrow and first visible segment.
	var threshold:=8.0 if extent>1000 else 3.0
	if not path_start.is_finite() or path_start.distance_to(a)>=threshold or path_goal.distance_to(b)>1.0:
		path_start=a
		path_goal=b
		cached_path.clear()
		if graph.get_point_count()>0:
			var start:=_closest(a)
			var finish:=_closest(b)
			if start>=0 and finish>=0:cached_path=graph.get_point_path(start,finish)
		path_connected=not cached_path.is_empty()
		cached_distance=0.0
		for i in range(cached_path.size()-1):cached_distance+=cached_path[i].distance_to(cached_path[i+1])
	active_route.append(a)
	route_distance=a.distance_to(b)
	if path_connected:
		# On a long route retain only current forward nodes, and do not draw an
		# invented cross-country line if road components are disconnected.
		var begin:=0
		while begin+1<mini(4,cached_path.size()) and cached_path[begin+1].distance_squared_to(a)<cached_path[begin].distance_squared_to(a):begin+=1
		var skipped:=0.0
		for i in range(begin):skipped+=cached_path[i].distance_to(cached_path[i+1])
		route_distance=a.distance_to(cached_path[begin])+cached_distance-skipped+cached_path[-1].distance_to(b)
		for i in range(begin,cached_path.size()):active_route.append(cached_path[i])
		active_route.append(b)
	queue_redraw()

func mirror_network(other:Control)->void:
	# Share arrays and AStar object by reference. Never rebuild the expensive
	# graph or recalculate a long path separately for the second viewport.
	if map_realm!=other.map_realm or roads.is_empty():
		if map_realm!=other.map_realm:
			view_manually_controlled=false
			view_span=0.0
			hostile_positions.clear()
			hostile_labels.clear()
		map_realm=other.map_realm
		extent=other.extent
		realm_center=other.realm_center
		is_pocket_map=other.is_pocket_map
		range_min=other.range_min
		range_max=other.range_max
		graph=other.graph
		node_cells=other.node_cells
		segment_cells=other.segment_cells
		segments=other.segments
		pins=other.pins
		roads=other.roads
		overview_roads=other.overview_roads
		route=other.route
	player_world=other.player_world
	goal_world=other.goal_world
	active_route=other.active_route
	cached_path=other.cached_path
	path_connected=other.path_connected
	route_distance=other.route_distance
	queue_redraw()

func _zoom()->float:
	if compact:return minf(size.x,size.y)/112.0
	return _atlas_rect().size.x/_map_span()
func _origin()->Vector2:
	if compact:return Vector2(player_world.x,player_world.z)
	if view_manually_controlled:return view_origin
	if atlas_page==2:return _clamped_origin(Vector2(player_world.x,player_world.z),_map_span())
	return realm_center
func project(p:Vector2)->Vector2:
	return _map_center()+(p-_origin())*_zoom()
func road_point(z:float)->Vector3:
	z=clampf(z,range_min,range_max)
	var x:float=map_realm.path_x(z) if is_instance_valid(map_realm) and map_realm.has_method("path_x") else 0.0
	var y:float=map_realm.height_at(x,z) if is_instance_valid(map_realm) and map_realm.has_method("height_at") else 0.0
	return Vector3(x,y,z)
func waypoint_at(p:Vector2)->Vector3:
	return waypoint_at_world(_unproject(p))

func waypoint_at_world(world_point:Vector2)->Vector3:
	var pt:=world_point.clamp(realm_center-Vector2.ONE*extent,realm_center+Vector2.ONE*extent)
	# GPS is a road destination. Snap a global tap to a real road node rather
	# than pretending large forest/mountain areas are navigable shortcuts.
	if graph.get_point_count()>0:
		var id:=_closest(pt)
		if id>=0:pt=graph.get_point_position(id)
	var target:=Vector3(pt.x,0,pt.y)
	if is_instance_valid(map_realm) and map_realm.has_method("height_at"):target.y=map_realm.height_at(target.x,target.z)
	return target
func _point_for_pin(pin:Dictionary)->Vector3:
	var x:=float(pin.get("x",0))
	var z:=float(pin.get("z",0))
	var y:float=map_realm.height_at(x,z) if is_instance_valid(map_realm) and map_realm.has_method("height_at") else 0.0
	var exact:=Vector3(x,y,z)
	# Lair/arena footprints supply actual entry or encounter anchors. Snap to
	# the closest legal road only if the authored anchor is not walkable.
	if is_instance_valid(map_realm) and map_realm.has_method("legal_position") and not map_realm.legal_position(exact):
		return waypoint_at_world(Vector2(x,z))
	return exact

func select_pin(pin:Dictionary)->void:
	selected_pin_name=str(pin.get("name",""))
	var point:=_point_for_pin(pin)
	destination_selected.emit(point,_pin_label(pin))
	world_point_selected.emit(point)
	queue_redraw()

func _tap_at(p:Vector2)->void:
	for i in range(tab_hit_regions.size()):
		if tab_hit_regions[i].has_point(p):
			_switch_page(i);return
	var side:=_sidebar_rect()
	if Rect2(Vector2(side.position.x+side.size.x-63.0,side.position.y),Vector2(60,20)).has_point(p):
		sidebar_scroll=0 if sidebar_scroll>0 else maxi(0,_encounter_pins().size()-8)
		queue_redraw();return
	if _inside(p) and _map_span()<=2000.0:
		var closest_enemy:=-1
		var distance_squared:=49.0
		for i in range(hostile_positions.size()):
			var at:=project(hostile_positions[i])
			if not _atlas_rect().grow(-7.0).has_point(at):continue
			var d:=at.distance_squared_to(p)
			if d<=distance_squared:distance_squared=d;closest_enemy=i
		if closest_enemy>=0:
			var world_point:=hostile_positions[closest_enemy]
			select_pin({"name":hostile_labels[closest_enemy],"x":world_point.x,"z":world_point.y,"poi":"monster"})
			return
	for hit in pin_hit_regions:
		if Rect2(hit.rect).has_point(p):
			select_pin(hit.pin);return
	if not _inside(p):return
	selected_pin_name=""
	waypoint_selected.emit(waypoint_at(p))
	var wp:Vector2=_unproject(p).clamp(realm_center-Vector2.ONE*extent,realm_center+Vector2.ONE*extent)
	var y:float=map_realm.height_at(wp.x,wp.y) if is_instance_valid(map_realm) and map_realm.has_method("height_at") else 0.0
	world_point_selected.emit(Vector3(wp.x,y,wp.y))

func _pointer_press(index:int,p:Vector2)->void:
	if pointers.has(index):return
	if pointers.is_empty():
		gesture_cancelled=false
		scroll_anchor_y=p.y
	else:
		gesture_cancelled=true
	var zone:="map" if _inside(p) else ("sidebar" if _sidebar_rect().has_point(p) else "other")
	pointers[index]={"start":p,"last":p,"zone":zone}

func _map_pointer_ids()->Array[int]:
	var ids:Array[int]=[]
	for key in pointers:
		if pointers[key].zone=="map":ids.append(int(key))
	return ids

func _pointer_move(index:int,p:Vector2)->void:
	if not pointers.has(index):return
	var old:Vector2=pointers[index].last
	var start:Vector2=pointers[index].start
	var zone:String=pointers[index].zone
	var ids:=_map_pointer_ids()
	if pointers.size()>1:
		gesture_cancelled=true
		if ids.size()>=2 and index in ids.slice(0,2):
			var a:Vector2=pointers[ids[0]].last
			var b:Vector2=pointers[ids[1]].last
			var next_a:=p if index==ids[0] else a
			var next_b:=p if index==ids[1] else b
			var gap:=a.distance_to(b)
			var next_gap:=next_a.distance_to(next_b)
			if gap>5.0 and next_gap>5.0:
				_transform_view((a+b)*.5,(next_a+next_b)*.5,next_gap/gap)
		elif ids.size()==1:
			# A sidebar touch cannot turn an unrelated map finger into a tap.
			pass
	else:
		var already_dragging:=gesture_cancelled
		if start.distance_to(p)>TAP_SLOP:gesture_cancelled=true
		if gesture_cancelled and zone=="map":
			_transform_view(old if already_dragging else start,p)
		elif gesture_cancelled and zone=="sidebar":
			var steps:=int((scroll_anchor_y-p.y)/SCROLL_STEP)
			if steps!=0:
				sidebar_scroll=clampi(sidebar_scroll+steps,0,maxi(0,_encounter_pins().size()-8))
				scroll_anchor_y-=steps*SCROLL_STEP
				queue_redraw()
	pointers[index].last=p

func _pointer_release(index:int,p:Vector2,cancelled:bool=false)->void:
	if not pointers.has(index):return
	if p.distance_to(Vector2(pointers[index].start))>TAP_SLOP:gesture_cancelled=true
	var tap:=not cancelled and not gesture_cancelled and pointers.size()==1
	pointers.erase(index)
	if tap:_tap_at(p)
	if pointers.is_empty():gesture_cancelled=false
	else:
		# One remaining finger can keep panning, but cannot select on release.
		gesture_cancelled=true
		for key in pointers:scroll_anchor_y=Vector2(pointers[key].last).y

func _handle_touch(event:InputEvent,p:Vector2)->bool:
	if event is InputEventScreenTouch:
		if event.pressed:
			if not Rect2(Vector2.ZERO,size).has_point(p):return false
			_pointer_press(event.index,p)
			return true
		if pointers.has(event.index):
			_pointer_release(event.index,p,event.canceled)
			return true
	elif event is InputEventScreenDrag and pointers.has(event.index):
		_pointer_move(event.index,p)
		return true
	return false

func _input(event:InputEvent)->void:
	if compact or not is_visible_in_tree():return
	# Capture by finger index in viewport input (same pattern as joystick), so
	# dragging beyond the map frame still receives the corresponding release.
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		var p:Vector2=get_global_transform_with_canvas().affine_inverse()*event.position
		if _handle_touch(event,p):get_viewport().set_input_as_handled()

func _gui_input(event:InputEvent)->void:
	if compact or not is_visible_in_tree():return
	# Mobile sends both indexed touch and emulated mouse; process exactly one.
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if _handle_touch(event,event.position):accept_event()
		return
	if OS.has_feature("mobile") or event.device==InputEvent.DEVICE_ID_EMULATION:return
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			if _sidebar_rect().has_point(event.position):
				sidebar_scroll=clampi(sidebar_scroll+(1 if event.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1),0,maxi(0,_encounter_pins().size()-8))
				queue_redraw()
			elif _inside(event.position):
				_transform_view(event.position,event.position,1.25 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .8)
			accept_event();return
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed and pointers.is_empty():_pointer_press(MOUSE_POINTER,event.position)
			elif not event.pressed:_pointer_release(MOUSE_POINTER,event.position)
			accept_event();return
	elif event is InputEventMouseMotion and pointers.has(MOUSE_POINTER):
		_pointer_move(MOUSE_POINTER,event.position)
		accept_event()

func set_hostiles(enemies:Array)->void:
	# Spawned living enemies remain known on the world map when their 3D
	# render is culled at distance. Caller passes no enemies in peaceful mode.
	var next:=PackedVector2Array()
	var labels:=PackedStringArray()
	for enemy in enemies:
		if not is_instance_valid(enemy) or not enemy is Node3D:continue
		if bool(enemy.get("dead")):continue
		var p:Vector3=enemy.global_position
		if not p.is_finite():continue
		next.append(Vector2(p.x,p.z))
		var kind_value=enemy.get("kind")
		var kind: String = "Enemy" if kind_value==null else str(kind_value).replace("_"," ").capitalize()
		labels.append("Active "+kind)
	if next!=hostile_positions or labels!=hostile_labels:
		hostile_positions=next
		hostile_labels=labels
		if is_visible_in_tree():queue_redraw()

func _draw_hostiles()->void:
	if compact or _map_span()>2000.0:return
	# Current spawns are small red target dots, distinct from authored lair
	# and boss illustration pins (which also show unspawned distant sites).
	var seen:Dictionary={}
	for world_point in hostile_positions:
		var point:=project(world_point)
		if not _atlas_rect().grow(-7.0).has_point(point):continue
		var cell:=Vector2i(floori(point.x/7.0),floori(point.y/7.0))
		if seen.has(cell):continue
		seen[cell]=true
		draw_circle(point,4.2,Color("#17070a"))
		draw_circle(point,3.1,Color("#ff384f"))
		draw_circle(point,1.0,Color("#ffc6b5"))

func _inside(p:Vector2)->bool:
	return p.distance_to(size*.5)<minf(size.x,size.y)*.5-7 if compact else _atlas_rect().grow(-2.0).has_point(p)
func _clipped(a:Vector2,b:Vector2)->PackedVector2Array:
	# Clip line crossings at map boundaries, so a long route never disappears
	# simply because both endpoints are outside the minimap.
	if _inside(a) and _inside(b):return PackedVector2Array([a,b])
	var d:=b-a
	if d.length_squared()<0.00001:return PackedVector2Array()
	var lo:=0.0
	var hi:=1.0
	if compact:
		var q:=a-size*.5
		var r:=minf(size.x,size.y)*.5-7
		var aa:=d.dot(d)
		var bb:=2.0*q.dot(d)
		var cc:=q.dot(q)-r*r
		var disc:=bb*bb-4.0*aa*cc
		if disc<0:return PackedVector2Array()
		lo=maxf(lo,(-bb-sqrt(disc))/(2.0*aa))
		hi=minf(hi,(-bb+sqrt(disc))/(2.0*aa))
	else:
		var bounds:=_atlas_rect().grow(-2.0)
		for axis in range(2):
			if absf(d[axis])<0.000001:
				if a[axis]<bounds.position[axis] or a[axis]>bounds.end[axis]:return PackedVector2Array()
			else:
				var t1:float=(bounds.position[axis]-a[axis])/d[axis]
				var t2:float=(bounds.end[axis]-a[axis])/d[axis]
				lo=maxf(lo,minf(t1,t2))
				hi=minf(hi,maxf(t1,t2))
	if lo>hi:return PackedVector2Array()
	return PackedVector2Array([a+d*lo,a+d*hi])
func _draw_segment(a:Vector2,b:Vector2,col:Color,width:float)->void:
	var clipped:=_clipped(project(a),project(b))
	if clipped.size()==2:draw_line(clipped[0],clipped[1],col,width,true)
func trace(data:PackedVector2Array,col:Color,width:float)->void:
	for i in range(data.size()-1):_draw_segment(data[i],data[i+1],col,width)
func _nearby_roads()->void:
	var half:=(size if compact else _atlas_rect().size)*0.5/maxf(0.0001,_zoom())
	var low:=_cell(_origin()-half,SEG_CELL)
	var high:=_cell(_origin()+half,SEG_CELL)
	var seen:Dictionary={}
	for x in range(low.x,high.x+1):
		for y in range(low.y,high.y+1):
			for ix in segment_cells.get(Vector2i(x,y),[]):
				if seen.has(ix):continue
				seen[ix]=true
				var s:Vector4=segments[ix]
				_draw_segment(Vector2(s.x,s.y),Vector2(s.z,s.w),Color(gold,.55) if compact else Color("#b09b89"),2.1 if compact else 1.35)
func bounded(p:Vector2)->Vector2:
	if compact and not _inside(p):return size*.5+(p-size*.5).normalized()*(minf(size.x,size.y)*.5-10)
	var rect:=_atlas_rect().grow(-8.0)
	return p.clamp(rect.position,rect.end) if not compact else p
func mark(p:Vector2,col:Color,r:float)->void:
	p=bounded(p)
	draw_circle(p,r+2,Color(.01,.01,.025,.92))
	draw_circle(p,r,col)

func _color_for(kind:String)->Color:
	return {"royal":Color("#fbd891"),"city":Color("#e4dfce"),"village":Color("#dfd7b6"),"castle":Color("#c9c0fa"),"dragon":Color("#ffb169"),"frost":Color("#a3e8ff"),"boss":Color("#ff918f"),"monster":Color("#e1b785"),"camp":Color("#c99969"),"colossi":Color("#c9b5ff"),"shop":Color("#a4dbfa"),"forge":Color("#ed8a73"),"tavern":Color("#f6bf78"),"shrine":Color("#f0da95"),"riel":Color("#77e0a1"),"mountain":Color("#c3a6ff"),"graveyard":Color("#c7b7d0"),"portal":Color("#ff576a"),"lake":Color("#42d7a2")}.get(kind,gold)

func _icon_at(kind:String,at:Vector2,diameter:float)->void:
	if kind=="colossi":
		# Reuse the engraved keep icon to identify a real stone-warrior viewpoint.
		_icon_at("castle",at,diameter)
		return
	if kind=="lake":
		var r:=diameter*.33
		draw_circle(at,r+2,Color("#0c2624"))
		draw_circle(at,r,Color("#42b391"))
		for y in [-.4,.1,.55]:draw_line(at+Vector2(-r*.65,r*y),at+Vector2(r*.65,r*y),Color("#c1fbe5"),1.25,true)
		return
	if kind=="portal":
		var radius:=diameter*.41
		draw_circle(at,radius+2.0,Color("#1b0811"))
		draw_circle(at,radius,Color("#541222"))
		draw_arc(at,radius,0,TAU,24,Color("#ff7788"),2.0,true)
		draw_arc(at,radius*.57,0,TAU,20,Color("#ba284f"),1.5,true)
		return
	if kind=="graveyard":
		var r:=diameter*.33
		draw_circle(at,r+2.0,Color("#211921"))
		var col:=_color_for(kind)
		draw_line(at+Vector2(0,-r),at+Vector2(0,r),col,2.0,true)
		draw_line(at+Vector2(-r*.75,-r*.32),at+Vector2(r*.75,-r*.32),col,2.0,true)
		return
	if icons.has(kind) and is_instance_valid(icons[kind]):
		var r:=Rect2(at-Vector2.ONE*diameter*.5,Vector2.ONE*diameter)
		draw_texture_rect(icons[kind],r,false)
	else:
		mark(at,_color_for(kind),3.3 if compact else 3.6)

func _text(at:Vector2,txt:String,font_size:int,col:Color,serif:bool=true)->void:
	var f:Font=MAP_FONT if serif else ThemeDB.fallback_font
	draw_string_outline(f,at,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,3,Color("#07070b"))
	draw_string(f,at,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,col)

func _draw_atlas_back()->void:
	var panel:=Rect2(Vector2.ZERO,size)
	draw_rect(panel,Color("#0b070a"))
	if maps.has("blood"):draw_texture_rect(maps.blood,panel,false)
	draw_rect(panel,Color(0.035,0.018,0.025,.53))
	# Blood sea remains the outer map frame instead of falsely placing ocean
	# inside the playable 9.6km land area.
	draw_rect(Rect2(Vector2(2,2),size-Vector2(4,4)),Color("#b6915e"),false,1.5)
	draw_rect(Rect2(Vector2(5,5),size-Vector2(10,10)),Color("#3e292b"),false,1)
	var box:=_atlas_rect()
	draw_rect(box.grow(4.0),Color("#3b282c"))
	draw_rect(box,Color("#0f1011"))
	# The relief is cropped using the *same* world transform as roads and
	# pins. Never stretch a whole atlas behind moving overlay locations.
	var region:float=extent
	var atlas:Texture2D=null if is_pocket_map else maps.get("realm")
	var orig:=_origin()
	var half:=_map_span()*.5
	if not is_pocket_map and absf(orig.x)+half<=400.001 and absf(orig.y)+half<=400.001 and maps.has("heart"):
		region=400.0
		atlas=maps.get("heart")
	if is_instance_valid(atlas):
		var texsz:=atlas.get_size()
		var uv:Vector2=(orig-Vector2.ONE*half+Vector2.ONE*region)/(region*2.0)*texsz
		var uv_size:Vector2=Vector2.ONE*(half*2.0)/(region*2.0)*texsz
		var src:=Rect2(uv,uv_size)
		var crop:=src.intersection(Rect2(Vector2.ZERO,texsz))
		if crop.has_area():
			var dst:=Rect2(box.position+(crop.position-src.position)/src.size*box.size,crop.size/src.size*box.size)
			draw_texture_rect_region(atlas,dst,crop)
	if is_pocket_map:
		draw_rect(box,Color("#28191e"))
		for z in [22.0,-15.0]:
			var tl:=project(realm_center+Vector2(-extent,z-2.8))
			var br:=project(realm_center+Vector2(extent,z+2.8))
			var molten:=Rect2(tl,br-tl).intersection(box)
			if molten.has_area():draw_rect(molten,Color("#bd3b14"))
			for x in [-35.0,0.0,35.0]:
				var a:=project(realm_center+Vector2(x-5.,z-2.8))
				var b:=project(realm_center+Vector2(x+5.,z+2.8))
				var bridge:=Rect2(a,b-a).intersection(box)
				if bridge.has_area():draw_rect(bridge,Color("#6a4c50"))
		var arena_center:=project(realm_center+Vector2(0,-48))
		if box.grow(-12*_zoom()).has_point(arena_center):draw_arc(arena_center,11*_zoom(),0,TAU,32,Color("#b87961"),1.5,true)
	draw_rect(box,Color("#8e7872"),false,1)
	# Small cartographic tick marks and cardinal compass, no grid swallowing art.
	for i in range(1,8):
		var f:=float(i)/8.0
		for x in [box.position.x,box.end.x]:
			draw_line(Vector2(x,box.position.y+f*box.size.y),Vector2(x+(-3 if x==box.end.x else 3),box.position.y+f*box.size.y),Color("#a99e8d"),.8,true)
		for y in [box.position.y,box.end.y]:
			draw_line(Vector2(box.position.x+f*box.size.x,y),Vector2(box.position.x+f*box.size.x,y+(-3 if y==box.end.y else 3)),Color("#a99e8d"),.8,true)
	var center:=box.position+Vector2(26.0,29.0)
	draw_circle(center,17,Color(0.025,0.02,.025,.88))
	draw_arc(center,17,0,TAU,32,Color("#9c885c"),.7,true)
	for i in range(4):
		var angle:=float(i)*PI*.5
		var a:=Vector2(0,-15).rotated(angle)
		var l:=Vector2(-3,0).rotated(angle)
		var r:=Vector2(3,0).rotated(angle)
		draw_colored_polygon(PackedVector2Array([center,center+l,center+a]),Color("#e1d2ab") if i==0 else Color("#9b8b68"))
		draw_colored_polygon(PackedVector2Array([center,center+r,center+a]),Color("#695346"))
	_text(center+Vector2(-4,-21),"N",10,Color("#e5d3aa"))
	var page_titles:=["DEMON REALM","ASHEN WILDS","RETURN PATH"] if is_pocket_map else ["REALM ATLAS","CURSED HEART","LOCAL REGION"]
	tab_hit_regions.clear()
	var tw:=box.size.x/3.0
	for i in range(3):
		var rect:=Rect2(Vector2(box.position.x+tw*i,10.0),Vector2(tw-2,23))
		tab_hit_regions.append(rect)
		draw_rect(rect,Color("#4e282c") if atlas_page==i else Color("#190f17"))
		draw_rect(rect,Color("#e1b679") if atlas_page==i else Color("#6b4b43"),false,1)
		var txt:String=page_titles[i]
		var wide:=MAP_FONT.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,10).x
		_text(Vector2(rect.get_center().x-wide*.5,26.0),txt,10,Color("#f1d5ac"))
	# Scale label in a dark tablet so it stays visible above the embossed map.
	var span:=_map_span()
	var scale_text:="%.1f km VIEW"%(span/1000.0) if span>=1000.0 else "%d m VIEW"%roundi(span)
	draw_rect(Rect2(box.end-Vector2(90,19),Vector2(87,17)),Color(0.035,0.02,.03,.9))
	_text(box.end-Vector2(86,6),scale_text,10,Color("#e6cda7"))
	_text(Vector2(box.position.x,box.end.y+13.0),"DRAG  ·  PINCH / WHEEL  ·  TAP FOR GPS",10,Color("#e6cda7"),false)

func _sidebar_rect()->Rect2:
	var box:=_atlas_rect()
	return Rect2(Vector2(box.end.x+9,39.0),Vector2(size.x-box.end.x-20,size.y-51.0))

func _encounter_pins()->Array:
	var list:Array=[]
	if survival_map:
		for pin in survival_objectives:
			if int(pin.remaining)>0:list.append(pin)
		list.sort_custom(func(a,b):return Vector2(float(a.x)-player_world.x,float(a.z)-player_world.z).length_squared()<Vector2(float(b.x)-player_world.x,float(b.z)-player_world.z).length_squared())
		return list
	# Dragon lairs first, then narrative boss lairs and finally mob regions.
	for priority in [["portal"],["dragon","frost"],["colossi"],["boss"],["monster"]]:
		for pin in pins:
			if _pin_kind(pin) in priority:list.append(pin)
	return list

func _draw_sidebar()->void:
	var side:=_sidebar_rect()
	draw_rect(side,Color(.035,.018,.026,.90))
	draw_rect(side,Color("#745451"),false,1)
	_text(side.position+Vector2(9,15),("RECLAIM THE INFECTED" if survival_map else "HUNT THE DARK"),12,Color("#f0ca92"))
	var all:=_encounter_pins()
	var rows:=mini(8,all.size())
	if survival_map and rows==0:_text(side.position+Vector2(9,40),"ALL DISTRICTS RECLAIMED",11,Color("#a6e4bd"),false)
	var max_scroll:=maxi(0,all.size()-rows)
	sidebar_scroll=clampi(sidebar_scroll,0,max_scroll)
	if max_scroll>0:
		var scroll_btn:=Rect2(Vector2(side.end.x-61,side.position.y+1),Vector2(58,18))
		draw_rect(scroll_btn,Color("#40272b"))
		_text(scroll_btn.position+Vector2(5,13),"NEXT" if sidebar_scroll==0 else "TOP",10,Color("#d8bb99"),false)
	var top:=side.position.y+23.0
	var height:=minf(31.0,(side.size.y-91.0)/8.0)
	for k in range(rows):
		var i:=k+sidebar_scroll
		if i>=all.size():break
		var pin:Dictionary=all[i]
		var kind:=_pin_kind(pin)
		var name_:String=_pin_label(pin)
		var row:=Rect2(Vector2(side.position.x+3,top+height*k),Vector2(side.size.x-6,height-1))
		draw_rect(row,Color("#503136") if selected_pin_name==str(pin.get("name","")) else (Color("#20151c") if k%2==0 else Color("#18111a")))
		_icon_at(kind,row.position+Vector2(18,height*.5),height+2)
		# Name, type, & progression level when the authoritative pin specifies it.
		_text(row.position+Vector2(37,13),name_,12,_color_for(kind))
		var subtitle:="REALM GATE · GPS" if kind=="portal" else ("DRAGON CAVE" if kind in ["dragon","frost"] else ("BOSS ENCOUNTER" if kind=="boss" else "HOSTILE REGION"))
		subtitle={"Dread Citadel":"PALE REGENT · STORY BOSS","Warden / Weaver":"PLAGUE WEAVER'S RUIN","Mirror Mask":"KAELEN · STORY BOSS","Witch Citadel":"VESPERA · STORY BOSS","Valley Fiend":"HELIAC BRIDGE · STORY BOSS"}.get(name_,subtitle)
		if kind=="colossi":subtitle="DUEL VIEWPOINT · GPS"
		if pin.get("survival_objective",false):subtitle="%d / %d REMAINING · GPS"%[int(pin.remaining),int(pin.total)]
		if "Lv." in str(pin.get("name","")):subtitle+=" · "+str(pin.name).split("·")[-1].strip_edges()
		_text(row.position+Vector2(37,height-5),subtitle,9,Color("#b4a4a4"),false)
		pin_hit_regions.append({"rect":row,"pin":pin})
	var legend_y:=side.end.y-61.0
	draw_line(Vector2(side.position.x+7,legend_y),Vector2(side.end.x-7,legend_y),Color("#67504c"),1)
	var legend_pos:=Vector2(side.position.x+11,legend_y+12)
	draw_line(legend_pos,legend_pos+Vector2(18,0),Color("#c5ad92"),1.5,true)
	_text(legend_pos+Vector2(24,4),"ROAD",9,Color("#d4bfb1"),false)
	draw_line(legend_pos+Vector2(78,0),legend_pos+Vector2(98,0),Color("#ffdc48"),2.5,true)
	_text(legend_pos+Vector2(104,4),"GPS",9,Color("#e6c36e"),false)
	_icon_at("city",legend_pos+Vector2(9,19),23)
	_text(legend_pos+Vector2(24,23),"CITY",9,Color("#d4bfb1"),false)
	_icon_at("village",legend_pos+Vector2(86,19),23)
	_text(legend_pos+Vector2(104,23),"VILLAGE",9,Color("#d4bfb1"),false)
	_icon_at("castle",legend_pos+Vector2(9,39),23)
	_text(legend_pos+Vector2(24,43),"KEEP",9,Color("#d4bfb1"),false)
	draw_circle(legend_pos+Vector2(85,39),4,Color("#bcf7ff"))
	_text(legend_pos+Vector2(104,43),"YOU",9,Color("#bcf7ff"),false)
	draw_circle(legend_pos+Vector2(160,39),3,Color("#ff384f"))
	_text(legend_pos+Vector2(168,43),"FOE",9,Color("#ff7687"),false)

func _draw_projected_line(line:PackedVector2Array,outline:Color,fill:Color,outline_width:float,fill_width:float)->void:
	# Draw contiguous visible runs with a tight clipping box. One long road
	# cannot bleed across the new pannable map frame into its legend.
	var run:=PackedVector2Array()
	for i in range(line.size()-1):
		var clipped:=_clipped(project(line[i]),project(line[i+1]))
		if clipped.size()!=2:
			_draw_line_run(run,outline,fill,outline_width,fill_width)
			run.clear()
			continue
		if not run.is_empty() and run[-1].distance_squared_to(clipped[0])>0.01:
			_draw_line_run(run,outline,fill,outline_width,fill_width)
			run.clear()
		if run.is_empty():run.append(clipped[0])
		run.append(clipped[1])
	_draw_line_run(run,outline,fill,outline_width,fill_width)

func _draw_line_run(run:PackedVector2Array,outline:Color,fill:Color,outline_width:float,fill_width:float)->void:
	if run.size()>1:
		draw_polyline(run,outline,outline_width,true)
		draw_polyline(run,fill,fill_width,true)

func _draw_road_atlas()->void:
	if _map_span()>1200.0:
		for line in overview_roads:
			_draw_projected_line(line,Color("#08070a"),Color("#c0a994"),2.5,1.1)
	else:
		# Native spatial index clips detailed paths rather than drawing the
		# entire realm whenever one finger moves a few pixels.
		_nearby_roads()

func _draw_map_pins()->void:
	var labels:Array[Rect2]=[]
	var visible:Array[Dictionary]=[]
	# Prioritize settlements, actual bosses, and keep. Tiny camp tracks are
	# retained as symbols but do not swallow all geographical labels.
	var display:=_display_pins()
	for priority in [["royal","city","village","castle","portal"],["dragon","frost","boss","colossi"],["monster","mountain","graveyard","lake"],["camp"],["tavern","forge","shop","shrine","riel","sign",""]]:
		for pin in display:
			var kind:=_pin_kind(pin)
			if not kind in priority:continue
			var w:=Vector2(float(pin.get("x",0)),float(pin.get("z",0)))
			var at:=project(w)
			if not _inside(at):continue
			if not compact and _map_span()>2000.0 and not pin.get("survival_objective",false):
				if _map_span()>extent*1.5 and absf(w.x)<420.0 and absf(w.y)<420.0 and not kind in ["village","portal","lake","colossi"]:continue
				if not kind in ["royal","city","village","camp","castle","boss","dragon","frost","monster","portal","lake","colossi"]:continue
			if not compact and _map_span()>500.0 and not kind in ["royal","city","village","castle","dragon","frost","boss","mountain","monster","camp","graveyard","portal","lake","colossi"]:continue
			var dia:=11.0 if compact else 27.0
			if not compact and kind in ["camp","graveyard"]:dia=13.0 if _map_span()>2000.0 else 19.0
			if kind in ["tavern","forge","shop","shrine","riel","sign",""]:dia=9.0 if compact else 16.0
			visible.append({"pin":pin,"kind":kind,"at":at,"dia":dia})
	var marker_boxes:Array[Rect2]=[]
	for v in visible:
		var anchor:Vector2=v.at
		var at:Vector2=anchor
		var dia:float=v.dia
		var kind:String=v.kind
		# Actual geographically anchored dot with offset pictogram when
		# two locations (Ironhollow/Royal Palace) are only metres apart.
		# This is especially important in the compact heartland.
		if not compact:
			var candidates:Array[Vector2]=[anchor]
			for spread in [14.0,24.0,34.0]:
				for delta in [Vector2(-1,-1),Vector2(1,1),Vector2(1,-1),Vector2(-1,1),Vector2(0,-1),Vector2(0,1),Vector2(1,0),Vector2(-1,0)]:
					candidates.append(anchor+delta.normalized()*spread)
			var area:=_atlas_rect().grow(-3.0)
			for candidate in candidates:
				var trial:=Rect2(candidate-Vector2.ONE*dia*.44,Vector2.ONE*dia*.88)
				if not area.encloses(trial):continue
				var occupied:=false
				for old in marker_boxes:
					if old.intersects(trial):occupied=true;break
				if occupied:continue
				at=candidate;break
			if at.distance_squared_to(anchor)>3.0:
				draw_line(anchor,at,Color(_color_for(kind),.9),1.0,true)
				draw_circle(anchor,2.0,_color_for(kind))
			v.at=at
		if str(v.pin.get("name",""))==selected_pin_name:
			draw_circle(at,dia*.54,Color(.97,.66,.19,.28))
			draw_arc(at,dia*.54,0,TAU,30,Color("#ffd66f"),1.2,true)
		_icon_at(kind,at,dia)
		var hit_area:=Rect2(at-Vector2.ONE*dia*.46,Vector2.ONE*dia*.92)
		marker_boxes.append(hit_area)
		if not compact:pin_hit_regions.append({"rect":hit_area,"pin":v.pin})
	if compact:return
	var bounds:=_atlas_rect().grow(-5.0)
	# Label priority and leader lines retain geographical accuracy; no label
	# overlaps another label or an icon. The hunt index handles dense POIs.
	for v in visible:
		var kind:String=v.kind
		if kind=="camp" and _map_span()>500.0:continue
		if _map_span()>2000.0 and kind=="monster":continue
		var name_:String=_pin_label(v.pin)
		if name_.is_empty():continue
		var at:Vector2=v.at
		var fs:=12 if kind in ["village","city","royal","castle","dragon","frost","boss","portal","colossi"] else 10
		var tw:float=MAP_FONT.get_string_size(name_,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		var chosen:=Rect2()
		var dia:float=v.dia*.46
		# Labels on white terrain have black ink tablets and colored type.
		var candidates:Array[Vector2]=[at+Vector2(-tw*.5,-dia-9),at+Vector2(-tw*.5,dia+14)]
		for dy in [2.0,-13.0,17.0,-28.0,33.0,-43.0,49.0,-59.0,65.0]:
			candidates.append(at+Vector2(dia+4,dy));candidates.append(at+Vector2(-tw-dia-4,dy))
		if kind in ["royal","city","village","castle"]:
			# The royal palace deserves its own label even beside Ironhollow.
			for spread in [54.0,77.0,101.0]:
				for delta in [Vector2(0,-1),Vector2(0,1),Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1),Vector2(-1,0),Vector2(1,0)]:
					candidates.append(at+delta*spread-Vector2(tw*.5,0))
		for pos in candidates:
			var rr:=Rect2(pos-Vector2(3,fs),Vector2(tw+6,fs+5))
			if not bounds.encloses(rr):continue
			var collision:=false
			for q in labels:
				if q.intersects(rr):collision=true;break
			if collision:continue
			for q in marker_boxes:
				if q.intersects(rr):collision=true;break
			if collision:continue
			chosen=rr
			labels.append(rr)
			var leader:=at.clamp(rr.position,rr.end)
			draw_line(at,leader,Color(_color_for(kind),.68),.9,true)
			draw_rect(rr,Color(0.025,0.017,0.028,.87))
			_text(pos,name_,fs,_color_for(kind))
			pin_hit_regions.append({"rect":rr,"pin":v.pin,"label":true})
			break

func _draw()->void:
	var c:=size*.5
	var r:float=minf(size.x,size.y)*.5-2
	pin_hit_regions.clear()
	if compact:
		draw_circle(c,r,Color(.012,.012,.035,.88))
		draw_arc(c,r,0,TAU,64,Color(gold,.88),1.6,true)
		draw_arc(c,r*.53,0,TAU,48,Color(gold,.15),1,true)
		draw_string(ThemeDB.fallback_font,Vector2(c.x-6,15),"N",HORIZONTAL_ALIGNMENT_CENTER,12,10,gold)
		_nearby_roads()
	else:
		_draw_atlas_back()
		_draw_road_atlas()
		if _map_span()>2000.0 and extent>1000.0:
			var region_anchor:=project(Vector2(-400,-400));var region_br:=project(Vector2(400,400))
			var heart_box:=Rect2(region_anchor,region_br-region_anchor).intersection(_atlas_rect())
			if heart_box.has_area():
				draw_rect(heart_box,Color(.88,.46,.29,.11))
				draw_rect(heart_box,Color("#cd9971"),false,1.25)
	if path_connected:
		if not compact and _map_span()>1200.0:
			if active_route.size()>1:
				var sampled:=_sample(active_route,maxf(9.0,_map_span()/270.0))
				_draw_projected_line(sampled,Color("#2b1708"),Color("#ffdb40"),4.0,2.5)
		else:
			var walked:=0.0
			for i in range(active_route.size()-1):
				_draw_segment(active_route[i],active_route[i+1],Color("#ffe14f"),2.4 if compact else 2.9)
				walked+=active_route[i].distance_to(active_route[i+1])
				if compact and walked>540.0:break
	_draw_map_pins()
	_draw_hostiles()
	if goal_world.distance_to(player_world)>.6:mark(project(Vector2(goal_world.x,goal_world.z)),Color("#fff044"),4.3)
	var player:=bounded(project(Vector2(player_world.x,player_world.z)))
	mark(player,Color("#b4faff"),4.4)
	var tip:=Vector2(0,-10).rotated(-heading)
	draw_colored_polygon(PackedVector2Array([player+tip,player+Vector2(-4,5).rotated(-heading),player+Vector2(4,5).rotated(-heading)]),Color("#edfaff"))
	if not compact:_draw_sidebar()
