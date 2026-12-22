extends Control
## Map coordinates are world-space X/Z. Full map can show the entire 6.2 km
## kingdom or a local region, and waypoint taps snap to the actual road.
signal waypoint_selected(position:Vector3)
const WORLD_MIN:float=-6200.0
const WORLD_MAX:float=20.0
const ORIGINAL_MIN:float=-215.0
const ORIGINAL_PINS:=[["IV · OBSIDIAN CITADEL",-197.0],["III · STORM ASCENT",-164.0],["INNER CAVE · LEVEL 4",-145.0],["CAVE ENTRANCE · LEVEL 3",-121.0],["DEEP FOREST · LEVEL 2",-101.0],["OUTER FOREST · LEVEL 1",-85.0],["II · WATCHING STONE",-64.0],["I · THORNWICK · SAFE",2.0]]
const REGION_PINS:=[["KINGDOM ROAD · CASTLE EXIT",-230.0],["EMBERMERE · SAFE",-950.0],["MOONWILLOW · SAFE",-2200.0],["GLOAMREACH · SAFE",-3550.0],["IRONHOLLOW · SAFE",-4875.0],["WITCH CITADEL",-6000.0]]
var compact:=true
var overview:=false
var player_world:=Vector3.ZERO
var goal_world:=Vector3(0,0,-42)
var route:PackedVector2Array
var active_route:PackedVector2Array
var map_realm:Node
var heading:=0.0:
	set(value):
		if absf(heading-value)>0.01:
			heading=value
			queue_redraw()
var range_min:=ORIGINAL_MIN
var range_max:=WORLD_MAX
var nav_anchor:=INF
var gold:=Color("#e4be70")
var ink:=Color("#181831")
func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE if compact else Control.MOUSE_FILTER_STOP
func set_overview(value:bool) -> void:
	overview=value
	nav_anchor=INF
	set_route(player_world,goal_world,map_realm)
func set_route(hero:Vector3,goal:Vector3,realm:Node) -> void:
	player_world=hero
	goal_world=goal
	var region_changed:bool=map_realm!=realm or route.is_empty()
	map_realm=realm
	var old_min:=range_min
	var old_max:=range_max
	if compact:
		range_min=maxf(WORLD_MIN,hero.z-40)
		range_max=minf(WORLD_MAX,hero.z+40)
	elif overview:
		range_min=WORLD_MIN
		range_max=WORLD_MAX
	elif hero.z>=ORIGINAL_MIN:
		range_min=ORIGINAL_MIN
		range_max=WORLD_MAX
	else:
		# Zoomed local corridor moves in stable 250m bands, so the map
		# doesn't swim with every player step.
		var center:float=roundf(hero.z/250.0)*250.0
		range_min=maxf(WORLD_MIN,center-300.0)
		range_max=minf(WORLD_MAX,center+300.0)
	if region_changed or absf(old_min-range_min)>5.0 or absf(old_max-range_max)>5.0 or (compact and absf(nav_anchor-hero.z)>8.0):
		route.clear()
		nav_anchor=hero.z
		var steps:int=clampi(ceili((range_max-range_min)/(24.0 if overview else 2.0)),1,280)
		if is_instance_valid(realm):
			for i in range(steps+1):
				var z:float=lerpf(range_min,range_max,float(i)/steps)
				route.append(Vector2(float(realm.path_x(z)),z))
	active_route.clear()
	var lower:=maxf(minf(hero.z,goal.z),range_min)
	var upper:=minf(maxf(hero.z,goal.z),range_max)
	var start:=upper if goal.z<hero.z else lower
	var finish:=lower if goal.z<hero.z else upper
	if lower<=upper:
		if hero.z>=range_min and hero.z<=range_max:active_route.append(Vector2(hero.x,hero.z))
		var steps:int=clampi(ceili(absf(finish-start)/(24.0 if overview else 2.0)),1,280)
		if is_instance_valid(realm):
			for i in range(steps+1):
				var z:float=lerpf(start,finish,float(i)/steps)
				active_route.append(Vector2(float(realm.path_x(z)),z))
		if goal.z>=range_min and goal.z<=range_max:active_route.append(Vector2(goal.x,goal.z))
	queue_redraw()
func project(p:Vector2) -> Vector2:
	if compact:
		return size*0.5+Vector2(p.x-player_world.x,p.y-player_world.z)*2.7
	var x_scale:float=1.65 if overview else (4.4 if range_min==ORIGINAL_MIN else 2.8)
	var x_base:float=size.x*0.40 if overview else size.x*0.47
	return Vector2(x_base+p.x*x_scale,35+inverse_lerp(range_min,range_max,p.y)*(size.y-65.0))
func road_point(z:float) -> Vector3:
	z=clampf(z,WORLD_MIN,10.0)
	var x:float=float(map_realm.path_x(z)) if is_instance_valid(map_realm) else 0.0
	var y:float=float(map_realm.road_y(z)) if is_instance_valid(map_realm) and map_realm.has_method("road_y") else 0.0
	return Vector3(x,y,z)
func waypoint_at(p:Vector2) -> Vector3:
	var z:float=lerpf(range_min,range_max,clampf((p.y-35.0)/maxf(1,size.y-65.0),0,1))
	var point:=road_point(z)
	if is_instance_valid(map_realm) and map_realm.has_method("legal_position") and not map_realm.legal_position(point):
		for distance in range(1,9):
			for direction in [-1.0,1.0]:
				var candidate:=road_point(z+float(distance)*float(direction))
				if map_realm.legal_position(candidate):return candidate
	return point

func _gui_input(event:InputEvent) -> void:
	if compact or not is_visible_in_tree():return
	if (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT):
		if _inside(event.position):
			waypoint_selected.emit(waypoint_at(event.position))
			accept_event()
func _inside(p:Vector2) -> bool:
	return p.distance_to(size*0.5)<minf(size.x,size.y)*0.5-7 if compact else Rect2(Vector2(20,20),size-Vector2(40,40)).has_point(p)
func trace(data:PackedVector2Array,col:Color,width:float) -> void:
	for i in range(data.size()-1):
		var a:=project(data[i])
		var b:=project(data[i+1])
		if _inside(a) and _inside(b):draw_line(a,b,col,width,true)
func bounded(p:Vector2) -> Vector2:
	if compact and not _inside(p):
		return size*0.5+(p-size*0.5).normalized()*(minf(size.x,size.y)*0.5-10)
	return Vector2(clampf(p.x,24,size.x-24),clampf(p.y,24,size.y-24)) if not compact else p
func mark(p:Vector2,col:Color,r:float) -> void:
	p=bounded(p)
	draw_circle(p,r+2,Color(0.01,0.01,0.025,0.92))
	draw_circle(p,r,col)
func pins() -> Array:
	if overview:
		# The original detailed pins remain on the local view, while the
		# kingdom overview groups the starting area to avoid unreadable overlap.
		var result:Array=[["THORNWICK · SAFE",2.0]]
		result.append_array(REGION_PINS.slice(1))
		if is_instance_valid(map_realm) and map_realm.has_method("get_map_pins"):
			for pin in map_realm.get_map_pins():
				var z:float=float(pin.get("z",0))
				if z<-300.0:
					var found:=false
					for old in result:
						if absf(float(old[1])-z)<25.0:found=true
					if not found:result.append([str(pin.get("name","Landmark")).to_upper(),z])
		return result
	var result:Array=ORIGINAL_PINS.duplicate(true)
	result.append_array(REGION_PINS)
	if is_instance_valid(map_realm) and map_realm.has_method("get_map_pins"):
		for pin in map_realm.get_map_pins():
			var z:float=float(pin.get("z",0))
			var found:=false
			for old in result:
				if absf(float(old[1])-z)<15.0:found=true
			if not found:result.append([str(pin.get("name","Landmark")).to_upper(),z])
	return result
func _draw() -> void:
	var c:=size*0.5
	var r:float=minf(size.x,size.y)*0.5-2
	if compact:
		draw_circle(c,r,Color(0.012,0.012,0.035,0.88))
		draw_arc(c,r,0,TAU,64,Color(gold,0.88),1.6,true)
		draw_arc(c,r-5,0,TAU,64,Color(gold,0.35),1,true)
		draw_arc(c,r*0.53,0,TAU,48,Color(gold,0.12),1,true)
		draw_line(c+Vector2(-r+8,0),c+Vector2(r-8,0),Color(gold,0.14),1,true)
		draw_line(c+Vector2(0,-r+8),c+Vector2(0,r-8),Color(gold,0.14),1,true)
		draw_string(ThemeDB.fallback_font,Vector2(c.x-6,15),"N",HORIZONTAL_ALIGNMENT_CENTER,12,10,gold)
	else:
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.014,0.014,0.038,0.96))
		draw_rect(Rect2(3,3,size.x-6,size.y-6),Color(gold,0.9),false,1.5)
		for y in range(25,int(size.y)-20,30):
			draw_line(Vector2(16,y),Vector2(size.x-16,y),Color(gold,0.10),1,true)
		for x in range(25,int(size.x)-20,30):
			draw_line(Vector2(x,16),Vector2(x,size.y-16),Color(gold,0.08),1,true)
		for zone in pins():
			var z:float=float(zone[1])
			if z<range_min or z>range_max:continue
			var x:float=float(map_realm.path_x(z)) if is_instance_valid(map_realm) else 0.0
			var p:=project(Vector2(x,z))
			draw_circle(p,10 if overview else 15,Color(gold,0.14))
			draw_circle(p,2.5,gold)
			draw_string(ThemeDB.fallback_font,p+Vector2(20,3),str(zone[0]),HORIZONTAL_ALIGNMENT_LEFT,280,11 if overview else 12,Color("#c9b98b"))
		draw_string(ThemeDB.fallback_font,Vector2(20,size.y-10),"6.2 km KINGDOM" if overview else "%d m LOCAL REGION" % roundi(range_max-range_min),HORIZONTAL_ALIGNMENT_LEFT,240,10,gold)
	trace(route,Color(gold,0.31),3.0 if compact else 4.0)
	trace(active_route,Color("#ffef4f"),3.2 if compact else 4.2)
	if not overview and is_instance_valid(map_realm) and map_realm.has_method("get_map_pins"):
		for pin in map_realm.get_map_pins():
			var type:String=str(pin.get("poi",""))
			var z:float=float(pin.get("z",0.0))
			if type.is_empty() or z<range_min or z>range_max:continue
			var x:float=float(pin.get("x",map_realm.path_x(z)))
			var at:=project(Vector2(x,z))
			if not _inside(at):continue
			var col:Color={"tavern":Color("#f2b962"),"riel":Color("#53efa0"),"shop":Color("#7ad4ff"),"forge":Color("#f1765a"),"shrine":Color("#f1e896"),"mountain":Color("#9f81ff")}.get(type,gold)
			draw_circle(at,3.6 if compact else 3.0,col)
			if not compact:
				draw_string(ThemeDB.fallback_font,at+Vector2(-102,3),str(pin.name),HORIZONTAL_ALIGNMENT_RIGHT,96,10,col)

	var goal:=project(Vector2(goal_world.x,goal_world.z))
	mark(goal,Color("#fff044"),4.3 if compact else 5.0)
	var player:=bounded(project(Vector2(player_world.x,player_world.z)))
	mark(player,Color("#b4faff"),4.4)
	var tip:=Vector2(0,-10).rotated(-heading)
	draw_colored_polygon(PackedVector2Array([player+tip,player+Vector2(-4,5).rotated(-heading),player+Vector2(4,5).rotated(-heading)]),Color("#edfaff"))
