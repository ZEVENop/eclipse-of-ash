extends Control
## World-space X/Z map. Coordinates and distances are never inferred from screen pixels.
var compact:=true
var player_world:=Vector3.ZERO
var goal_world:=Vector3(0,0,-42)
var route:PackedVector2Array
var active_route:PackedVector2Array
var map_realm:Node
var heading:=0.0
var gold:=Color("#e4be70")
var ink:=Color("#181831")
func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
func set_route(hero:Vector3,goal:Vector3,realm:Node) -> void:
	player_world=hero
	goal_world=goal
	if map_realm!=realm or route.is_empty():
		map_realm=realm
		route.clear()
		if is_instance_valid(realm):
			for z in range(-215,21,2):
				route.append(Vector2(float(realm.path_x(z)),float(z)))
	active_route.clear()
	active_route.append(Vector2(hero.x,hero.z))
	var steps:int=clampi(ceili(absf(goal.z-hero.z)/2),1,140)
	if is_instance_valid(realm):
		for i in range(1,steps):
			var z:float=lerpf(hero.z,goal.z,float(i)/steps)
			active_route.append(Vector2(float(realm.path_x(z)),z))
	active_route.append(Vector2(goal.x,goal.z))
	queue_redraw()
func project(p:Vector2) -> Vector2:
	if compact:
		return size*0.5+Vector2(p.x-player_world.x,p.y-player_world.z)*2.7
	return Vector2(size.x*0.5+(p.x+0.0)*4.4,35+(p.y+215.0)/235.0*(size.y-65.0))
func _inside(p:Vector2) -> bool:
	return p.distance_to(size*0.5)<minf(size.x,size.y)*0.5-7 if compact else Rect2(Vector2(20,20),size-Vector2(40,40)).has_point(p)
func trace(data:PackedVector2Array,col:Color,width:float) -> void:
	for i in range(data.size()-1):
		var a:=project(data[i])
		var b:=project(data[i+1])
		if _inside(a) and _inside(b):draw_line(a,b,col,width,true)
func mark(p:Vector2,col:Color,r:float) -> void:
	if compact and not _inside(p):
		p=size*0.5+(p-size*0.5).normalized()*(minf(size.x,size.y)*0.5-10)
	draw_circle(p,r+2,Color(0.01,0.01,0.025,0.92))
	draw_circle(p,r,col)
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
		var zones:=[["IV · OBSIDIAN CITADEL",-197],["III · STORM ASCENT",-164],["INNER CAVE · LEVEL 4",-145],["CAVE ENTRANCE · LEVEL 3",-121],["DEEP FOREST · LEVEL 2",-101],["OUTER FOREST · LEVEL 1",-85],["II · WATCHING STONE",-64],["I · THORNWICK · SAFE",2]]
		for zone in zones:
			var z:float=float(zone[1])
			var x:float=float(map_realm.path_x(z)) if is_instance_valid(map_realm) else 0.0
			var p:=project(Vector2(x,z))
			draw_circle(p,16,Color(gold,0.1))
			draw_circle(p,2,gold)
			draw_string(ThemeDB.fallback_font,p+Vector2(28,3),str(zone[0]),HORIZONTAL_ALIGNMENT_LEFT,220,12,Color("#c9b98b"))
	trace(route,Color(gold,0.31),3.0 if compact else 4.0)
	trace(active_route,Color("#ffef4f"),3.2 if compact else 4.2)
	var goal:=project(Vector2(goal_world.x,goal_world.z))
	mark(goal,Color("#fff044"),4.3 if compact else 5.0)
	var player:=project(Vector2(player_world.x,player_world.z))
	mark(player,Color("#b4faff"),4.4)
	var tip:=Vector2(0,-10).rotated(-heading)
	draw_colored_polygon(PackedVector2Array([player+tip,player+Vector2(-4,5).rotated(-heading),player+Vector2(4,5).rotated(-heading)]),Color("#edfaff"))
