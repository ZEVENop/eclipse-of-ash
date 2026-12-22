extends Node3D
const RigDriverScript=preload("res://combat/rig_driver.gd")
var rig
var last_attack:=0.0
var using_mount_pose:=false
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
		rig=RigDriverScript.new().bind(visual,"horse" if kind=="horse" else "humanoid")
		for label in ["Leg_R","Leg_L","Shin_R","Shin_L","Arm_R","Arm_L","Head","Torso","Sword","SheathedSword","Leg_Front_R","Leg_Front_L","Leg_Hind_R","Leg_Hind_L","Neck","Tail","EyeLeft","EyeRight"]:
			var n:=visual.find_child(label,true,false)
			if n is Node3D:
				pivots[label]=n
				base[label]=n.rotation
		_update_weapon_visibility(false)
func anim(t:float, moving:bool, speed:float=1.0, mounted:bool=false, ground_speed:float=-1.0) -> void:
	if not visual:return
	_update_weapon_visibility(mounted)
	if rig and rig.is_skeletal():
		if mounted and kind=="hero":
			if rig.has_method("mounted_pose"):rig.mounted_pose(maxf(0,ground_speed))
			elif rig.has("mount"):rig.play_state("mount",0.0,0.2,true)
		elif attack>0 and last_attack<=0:
			rig.trigger("attack")
		else:
			if using_mount_pose: rig.release_action()
			rig.locomotion((ground_speed if ground_speed>=0 else (2.0*speed if moving else 0.0)),1.85,5.5)
		using_mount_pose=mounted
		last_attack=attack
		attack=maxf(0,attack-t*2.0)
		poise=maxf(0,poise-t)
		return
	phase+=t*(10 if moving else 1.8)*speed
	var stride:=sin(phase)*(0.5 if moving else 0.025)
	for k in pivots.keys():
		var n:Node3D=pivots[k]
		n.rotation=base[k]
		match k:
			"Leg_R":
				n.rotation.x+=stride if not mounted else -0.75
				if mounted:n.rotation.z+=0.47
			"Leg_L":
				n.rotation.x-=stride if not mounted else -0.75
				if mounted:n.rotation.z-=0.47
			"Shin_R","Shin_L":
				if mounted:n.rotation.x+=1.1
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

func trigger_anim(state:String)->void:
	if rig and rig.is_skeletal():rig.trigger(state)
func has_skeleton()->bool:
	return rig!=null and rig.is_skeletal()


func _update_weapon_visibility(mounted:bool)->void:
	if not pivots.has("SheathedSword") or not pivots.has("Sword"):return
	var drawn:Node3D=pivots["Sword"]
	var stowed:Node3D=pivots["SheathedSword"]
	var attack_active:bool=attack>0.0 or (rig!=null and rig.is_skeletal() and rig.action_locked and rig.current_state in ["attack","heavy"])
	stowed.visible=mounted or not attack_active or sword_sheathed
	drawn.visible=not stowed.visible
