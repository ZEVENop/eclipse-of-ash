extends Node3D
var visual:Node3D
var kind:="hero"
var health:float=100.0
var max_health:float=100.0
var base_y:=0.0
var home:=Vector3.ZERO
var cooldown:=1.0
var attack:=0.0
var poise:=0.0
var dead:=false
var facing:=0.0
var pivots:Dictionary={}
var base:Dictionary={}
var phase:=0.0
var sword_sheathed:=false
func configure(model_path:String, type:String, hp:float, p:Vector3, s:float=1.0) -> void:
	kind=type
	health=hp
	max_health=hp
	position=p
	home=p
	base_y=p.y
	if ResourceLoader.exists(model_path):
		var packed:PackedScene=load(model_path)
		visual=packed.instantiate()
		add_child(visual)
		visual.scale=Vector3.ONE*s
		for label in ["Leg_R","Leg_L","Arm_R","Arm_L","Head","Torso","Sword","Leg_Front_R","Leg_Front_L","Leg_Hind_R","Leg_Hind_L","Neck","Tail","EyeLeft","EyeRight"]:
			var n:=visual.find_child(label,true,false)
			if n is Node3D:
				pivots[label]=n
				base[label]=n.rotation
func anim(t:float, moving:bool, speed:float=1.0, mounted:bool=false) -> void:
	if not visual:return
	phase+=t*(10 if moving else 1.8)*speed
	var stride:=sin(phase)*(0.5 if moving else 0.025)
	for k in pivots.keys():
		var n:Node3D=pivots[k]
		n.rotation=base[k]
		match k:
			"Leg_R":n.rotation.x+=stride if not mounted else -0.45
			"Leg_L":n.rotation.x-=stride if not mounted else -0.45
			"Arm_R":
				n.rotation.x-=stride*0.38
				if attack>0:
					n.rotation.z+=sin((1.0-attack)*PI)*1.65-0.5
					n.rotation.x-=sin(attack*PI)*1.45
				elif sword_sheathed:n.rotation.x-=0.4
				else:n.rotation.x-=0.22
			"Arm_L":n.rotation.x+=stride*0.38
			"Leg_Front_R","Leg_Hind_L":n.rotation.x+=stride
			"Leg_Front_L","Leg_Hind_R":n.rotation.x-=stride
			"Neck":n.rotation.x+=sin(phase)*0.06
			"Tail":n.rotation.z+=sin(phase*0.6)*0.1
			"Sword":
				if sword_sheathed:n.rotation.z+=1.5
	visual.position.y=absf(sin(phase))*0.035 if moving else sin(phase)*0.012
	attack=maxf(0.0,attack-t*2.0)
	poise=maxf(0.0,poise-t)
func damage(n:float) -> bool:
	health=maxf(0.0,health-n)
	poise=0.2
	if health<=0:
		dead=true
		visible=false
	return dead
