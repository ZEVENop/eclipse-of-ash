class_name GPSRouteHelper
extends RefCounted
## GTA/RDR2-style glowing yellow mission GPS route line for both
## Minimap (circular, player-centered, rotating) and Full World Map.

const ROUTE_COLOR := Color(1.0, 0.85, 0.15, 0.96)
const ROUTE_OUTLINE := Color(0.10, 0.08, 0.02, 0.72)

## Draw a yellow route line from minimap center (player) to quest icon,
## smoothly curved and clamped cleanly inside the circular minimap rim.
static func draw_minimap_route(canvas: CanvasItem, center: Vector2,
		target: Vector2, radius_px: float, line_width: float = 4.0) -> void:
	var delta := target - center
	if delta.length() < 10.0:
		return
	var end_pt := target
	if delta.length() > radius_px - 6.0:
		end_pt = center + delta.normalized() * (radius_px - 6.0)
	var perp := Vector2(-delta.y, delta.x).normalized()
	var mid_pt := center.lerp(end_pt, 0.5) + perp * minf(delta.length() * 0.12, 14.0)
	var pts := PackedVector2Array()
	var steps := 10
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var a := center.lerp(mid_pt, t)
		var b := mid_pt.lerp(end_pt, t)
		pts.append(a.lerp(b, t))
	canvas.draw_polyline(pts, ROUTE_OUTLINE, line_width + 2.5, true)
	canvas.draw_polyline(pts, ROUTE_COLOR, line_width, true)
	canvas.draw_circle(end_pt, 4.5, ROUTE_OUTLINE)
	canvas.draw_circle(end_pt, 3.0, ROUTE_COLOR)

## Draw a yellow route line between player & active quest marker on the World Map.
static func draw_worldmap_route(canvas: CanvasItem, player_pt: Vector2,
		quest_pt: Vector2, line_width: float = 4.0) -> void:
	var delta := quest_pt - player_pt
	if delta.length() < 8.0:
		return
	var perp := Vector2(-delta.y, delta.x).normalized()
	var mid1 := player_pt.lerp(quest_pt, 0.33) + perp * clampf(delta.length() * 0.08, -28.0, 28.0)
	var mid2 := player_pt.lerp(quest_pt, 0.66) - perp * clampf(delta.length() * 0.06, -24.0, 24.0)
	var pts := PackedVector2Array([player_pt, mid1, mid2, quest_pt])
	canvas.draw_polyline(pts, ROUTE_OUTLINE, line_width + 3.0, true)
	canvas.draw_polyline(pts, ROUTE_COLOR, line_width, true)
	canvas.draw_circle(quest_pt, 7.0, ROUTE_OUTLINE)
	canvas.draw_circle(quest_pt, 4.8, ROUTE_COLOR)
