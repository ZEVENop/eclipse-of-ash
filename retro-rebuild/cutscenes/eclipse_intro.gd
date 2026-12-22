extends Node3D
const Actor=preload("res://combat/actor.gd")
var t:=0.0
var stage:=0
var done:=false
var camera:Camera3D
var realm
var sound
var ui
var cast:Array[Node3D]=[]
var commander:Node3D
var hero:Node3D
var shadow:Node3D
var cue_clock:=0
func prepare(cam,w,s,hud) -> void:
	camera=cam
	realm=w
	sound=s
	ui=hud
	# All actors rendered in engine, no third-party footage.
	commander=actor("res://assets/actors/fallen_falcon.glb",Vector3(0,0.9,-11),2.4)
	hero=actor("res://assets/actors/hero_rigged.glb",Vector3(0,0.2,0),1.0)
	shadow=actor("res://assets/actors/guardian.glb",Vector3(2.5,0.3,-0.5),2.0)
	for i in range(5):
		var fallen:=actor("res://assets/actors/hero_rigged.glb",Vector3((i-2)*2.7,0.35,-6-i%2*3),0.92)
		fallen.rotation.z=PI/2
		fallen.rotation.y=i*0.4
	commander.rotation.y=PI
	shadow.rotation.y=PI/2
	hero.rotation.y=0
	realm.storm_light.light_energy=0
	sound.cue("heartbeat",Vector3.ZERO,2)
func actor(path:String,p:Vector3,scale_factor:float) -> Node3D:
	var a:=Actor.new()
	add_child(a)
	a.configure(path,"cutscene",100,p,scale_factor)
	cast.append(a)
	return a
func update_intro(dt:float) -> bool:
	t+=dt
	if done or t>=75:
		finish()
		return true
	var new_stage:=0 if t<15 else (1 if t<35 else (2 if t<60 else 3))
	if stage!=new_stage:
		stage=new_stage
		sound.cue("bell" if stage==3 else ("cannon" if stage==2 else "thunder"),camera.position,-4)
	for a in cast:
		a.visible=(stage==1 or stage==2)
	commander.visible=stage==1
	hero.visible=stage>=2
	shadow.visible=stage==2
	realm.storm_light.light_energy=0
	if stage==0:
		var u:=smoothstep(0.0,1.0,t/15)
		camera.position=Vector3(-5+u*4,4+u*5,8-u*4)
		camera.look_at(Vector3(-12,16,-50))
		ui.cinematic("THE FALLEN SKY","Under the Watching Sun, he swore our blades would carve a kingdom.",t)
	elif stage==1:
		var u:=smoothstep(0.0,1.0,(t-15)/20)
		camera.position=Vector3(5-u*9,2.0+u*1.8,3-u*2)
		camera.look_at(Vector3(0,2.6,-10.5))
		commander.rotation.y=PI+sin(t*0.7)*0.3
		realm.storm_light.light_energy=pow(maxf(0.0,sin(t*2)),42)*2.2
		ui.cinematic("THE SACRIFICE","To wear a crown of night, he offered every soul who bled beside him.",t)
	elif stage==2:
		var k:=int((t-35)/4.5)%3
		camera.position=[Vector3(-2,1.1,3.6),Vector3(3.2,1.8,2.8),Vector3(0.8,0.7,3.2)][k]
		camera.look_at(Vector3(0.5,0.8,0.0))
		hero.rotation.z=-0.55
		hero.position.y=0.1
		hero.attack=sin(t*2)*0.35+0.6
		hero.anim(dt,false)
		shadow.rotation.z=-0.23
		realm.storm_light.light_energy=pow(maxf(0.0,sin(t*2.6)),60)*2.0
		if int(t/3.0)>cue_clock:
			cue_clock=int(t/3.0)
			sound.cue("sword",hero.position)
		ui.cinematic("THE IRON SEVERANCE","They took his brotherhood. They took his arm. They left him his rage.",t)
	else:
		var u:=smoothstep(0.0,1.0,(t-60)/15)
		hero.rotation.z=0
		hero.position=Vector3(0,0.25,1)
		hero.rotation.y=0
		hero.attack=0
		camera.position=Vector3(2.0+u*2.7,2.3+u*2.3,5.0+u*4.0)
		camera.look_at(Vector3(0,2.55,-8))
		ui.cinematic("ECLIPSE BLADE","Rise, Ironbound. The forgotten kingdom still dreams.",t)
	return false
func skip() -> void:done=true
func finish() -> void:
	realm.storm_light.light_energy=0
	queue_free()
