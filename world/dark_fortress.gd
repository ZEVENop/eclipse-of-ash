extends "res://world/fortress_builder.gd"
const CENTER:=Vector2(285,145)
const ROAD:=Vector2(310,145)
var built:=false

func build(owner:Node3D)->void:
	if built:return
	built=true
	initialize(owner,CENTER,ROAD,false)
	paving(0,0,37,45)
	gate(18.0,1.30)
	title_sign("THE DREAD CITADEL",Vector3(0,11.25,19.65))
	for side in [-1.0,1.0]:
		curtain(Vector2(side*7.5,18),Vector2(side*19,18),7.1)
		curtain(Vector2(side*19,18),Vector2(side*19,-19),7.1)
		tower(side*19,18,1.40);tower(side*19,-19,1.6)
		tower(side*14,-13,1.35)
		for z in [-13,0,12]:
			lamp(Vector3(side*12.5,0,z),false)
			box(Vector3(side*17.9,6.1,z),Vector3(.15,5.4,2.65),"cloth")
			box(Vector3(side*17.71,8.65,z),Vector3(.36,.19,3.0),"gold")
	curtain(Vector2(-19,-19),Vector2(19,-19),7.1)
	# Actual gothic arch separates outer forecourt from uncovered boss court.
	gate(7.0,1.18)
	title_sign("THRONE OF THE FALLEN FALCON",Vector3(0,10.5,8.5))
	for side in [-1.0,1.0]:
		curtain(Vector2(side*6.9,7),Vector2(side*19,7),4.25)
	# Open arena, no geometry or inaccessible raised surface in center.
	seal(-6,6.2)
	for side in [-1.0,1.0]:
		for zz in [-14,-6,0]:
			cylinder(Vector3(side*9.5,.20,zz),.88,.95,.4,"wall")
			cylinder(Vector3(side*9.5,3.7,zz),.55,.63,6.8,"wall",9)
			cylinder(Vector3(side*9.5,7.35,zz),.83,.46,.5,"trim")
			collider(Vector3(side*9.5,3.7,zz),Vector3(1.55,7.4,1.55))
			cylinder(Vector3(side*9.5,8.65,zz),.02,.62,2.0,"roof",8)
	# Giant crimson throne silhouette, solid yet well outside arena.
	box(Vector3(0,.30,-15.5),Vector3(6.2,.6,3.9),"trim",true)
	box(Vector3(0,1.15,-16.3),Vector3(2.7,1.1,1.9),"wall",true)
	box(Vector3(0,1.79,-16.3),Vector3(2.4,.17,1.7),"cloth")
	box(Vector3(0,3.45,-17.0),Vector3(3.1,3.5,.70),"wall",true)
	box(Vector3(0,3.26,-16.58),Vector3(2.5,2.7,.15),"cloth")
	for side in [-1.0,1.0]:
		cylinder(Vector3(side*1.53,3.0,-16.83),0.02,.30,5.7,"gold",8)
		lamp(Vector3(side*4.0,0,-14.1),false)
		arch(3.4,6.9,10.3,-17.4,"trim")
	finish()

func boss_point()->Vector3:return grounded(0,-6.0)
func walk_route()->Array[Vector3]:
	return [grounded(0,25.0),grounded(0,21.0),grounded(0,18.0),grounded(0,12.0),grounded(0,7.0),grounded(0,2.0),boss_point()]
func map_pins()->Array:return [{"name":"Dread Citadel • Fallen Falcon","x":CENTER.x,"z":CENTER.y,"poi":"boss"}]
func contains_point(p:Vector3)->bool:
	var q:Vector3=(p-anchor).rotated(Vector3.UP,-facing)
	return absf(q.x)<19 and q.z>-19 and q.z<18
