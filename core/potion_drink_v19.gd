extends Node3D
## Lightweight on-character drink presentation; consumption/healing remains
## entirely owned by LootEconomy. Animation does not award a second heal.
const DURATION := 2.05
const DRINK_IDS := ["health_potion","ale","mead"]
var game:Node3D
var bottle:Node3D
var fpp_bottle:Node3D
var actor:Node3D
var skeleton:Skeleton3D
var initial_right:=Vector3.ZERO
var initial_left:=Vector3.ZERO
var elapsed:=0.0
var active:=false
var uncorked:=false
var reached_mouth:=false
var last_item:=""
var last_bone_targets:Dictionary={}
var last_pose_weight:=0.0
var overrides:Array[int]=[]
var saved_fpp_weapon_visibility:=false
var right_grip_local:=Transform3D.IDENTITY
var left_grip_local:=Transform3D.IDENTITY
var hidden_gear:Dictionary={}
var last_grip_error:=0.0
var finger_rotations:Dictionary={}
const GRIP_HEIGHT:=.058
const GearGeometry=preload("res://combat/weapon_geometry_v22.gd")

func configure(owner:Node3D)->void:
	game=owner
	name="PotionDrinkPresentation"
	process_priority=90
	set_process(false)

static func _material(color:Color,metal:=0.0,rough:=.45,emit:=false)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=color;m.metallic=metal;m.roughness=rough
	if emit:m.emission_enabled=true;m.emission=color;m.emission_energy_multiplier=.13
	return m

static func _part(parent:Node3D,mesh:Mesh,mat:Material,p:Vector3,scale_=Vector3.ONE,name_:String="")->MeshInstance3D:
	var node:=MeshInstance3D.new()
	node.name=name_ if not name_.is_empty() else "BottlePart"
	node.mesh=mesh;node.material_override=mat;node.position=p;node.scale=scale_
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

# Original mobile handblown glass profile in compact real physical units.
# Smooth radial normals and a true separate fill surface, no screen refraction.
static func _bottle_lathe(profile:Array[Vector2],segments:int=16)->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(profile.size()-1):
		var a:Vector2=profile[i];var b:Vector2=profile[i+1]
		for k in range(segments):
			var u:float=float(k)/segments;var v:float=float(k+1)/segments
			var vs:Array[Vector3]=[Vector3(cos(u*TAU)*a.x,a.y,sin(u*TAU)*a.x),Vector3(cos(v*TAU)*a.x,a.y,sin(v*TAU)*a.x),Vector3(cos(v*TAU)*b.x,b.y,sin(v*TAU)*b.x),Vector3(cos(u*TAU)*b.x,b.y,sin(u*TAU)*b.x)]
			for j in [0,2,1,0,3,2]:
				st.set_uv(Vector2(u if j==0 or j==3 else v,vs[j].y*5.+.5));st.add_vertex(vs[j])
	st.set_smooth_group(0);st.generate_normals();st.index()
	return st.commit()

static func make_bottle(id:String)->Node3D:
	# Shared authentic hand/icon bottle with liquid, clear glass, threaded
	# lip and separate cork. Original size and attachment coordinates.
	var n:=Node3D.new()
	n.name="PotionBottle"
	var red:=id=="health_potion"
	var honey:=id=="mead"
	var tint:=Color(.34,.035,.065) if red else (Color(.42,.25,.045) if honey else Color(.23,.075,.026))
	var edge:=_material(Color("#a68654"),.56,.44)
	var liquid_mat:=_material(tint,0.,.23)
	liquid_mat.emission_enabled=true;liquid_mat.emission=tint;liquid_mat.emission_energy_multiplier=.07
	var glass_mat:=_material(Color(.61,.70,.73,.29),0.,.12)
	glass_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.metallic_specular=.6
	var corkmat:=_material(Color("#c79a67"),0,.92)
	var radius:float=.060 if red else .049
	var ylow:float=-.077 if red else -.084
	var upper:float=.035 if red else .046
	var body_profile:Array[Vector2]=[Vector2(.0001,ylow),Vector2(radius*.61,ylow),Vector2(radius*.92,ylow+.013),Vector2(radius,ylow+.04),Vector2(radius*.98,-.007),Vector2(radius*.83,upper-.011),Vector2(.025,upper),Vector2(.021,.073),Vector2(.026,.082),Vector2(.026,.087),Vector2(.018,.087),Vector2(.018,.075)]
	var liquid_profile:Array[Vector2]=[Vector2(.0001,ylow+.005),Vector2(radius*.54,ylow+.005),Vector2(radius*.83,ylow+.016),Vector2(radius*.90,ylow+.04),Vector2(radius*.89,-.007),Vector2(radius*.77,.016 if red else .025),Vector2(.0001,.016 if red else .025)]
	_part(n,_bottle_lathe(liquid_profile),liquid_mat,Vector3.ZERO,Vector3.ONE,"Liquid")
	_part(n,_bottle_lathe(body_profile),glass_mat,Vector3.ZERO,Vector3.ONE,"Glass")
	for y in [.043,.085]:
		var ring:=CylinderMesh.new();ring.top_radius=.026;ring.bottom_radius=.026;ring.height=.006;ring.radial_segments=16
		_part(n,ring,edge,Vector3(0,y,0))
	var cork:=CylinderMesh.new()
	cork.top_radius=.022;cork.bottom_radius=.017;cork.height=.025;cork.radial_segments=12
	_part(n,cork,corkmat,Vector3(0,.101,0),Vector3.ONE,"Cork")
	# Recessed medallion and engraved cross on healing bottle, honey glyph on mead.
	var seal:=SphereMesh.new();seal.radius=.029;seal.height=.058;seal.radial_segments=12;seal.rings=6
	var sealp:=Vector3(0,-.014,radius*.92)
	_part(n,seal,edge,sealp,Vector3(1,1,.25),"Label")
	var markmat:=_material(Color("#e8d5a6") if not red else Color("#ffe6d8"),.12,.67)
	var bar:=BoxMesh.new();bar.size=Vector3(.010,.034,.004)
	_part(n,bar,markmat,sealp+Vector3(0,0,.010))
	if red:
		var crossbar:=BoxMesh.new();crossbar.size=Vector3(.034,.010,.004)
		_part(n,crossbar,markmat,sealp+Vector3(0,0,.010))
	elif honey:
		var small:=BoxMesh.new();small.size=Vector3(.025,.010,.004)
		_part(n,small,markmat,sealp+Vector3(0,.008,.010))
	return n

func play(id:String)->bool:
	if id not in DRINK_IDS or not is_instance_valid(game) or not is_instance_valid(game.hero):return false
	if active:_finish()
	actor=game.hero
	skeleton=actor.rig.skeleton if actor.rig!=null else null
	bottle=make_bottle(id);add_child(bottle);bottle.top_level=true
	fpp_bottle=make_bottle(id)
	game.camera.add_child(fpp_bottle)
	fpp_bottle.hide()
	elapsed=0;active=true;uncorked=false;reached_mouth=false;last_item=id;last_bone_targets.clear()
	if is_instance_valid(skeleton):
		initial_right=_bone_world("Wrist.R")
		initial_left=_bone_world("Wrist.L")
		right_grip_local=_grip_local("R","swordsman")
		finger_rotations=_drink_finger_rotations()
		left_grip_local=_grip_local("L","elf")
	else:
		initial_right=actor.global_position+actor.global_basis.x.normalized()*.25+Vector3.UP*.95
		initial_left=actor.global_position-actor.global_basis.x.normalized()*.25+Vector3.UP*.95
	if is_instance_valid(game.view_weapon):saved_fpp_weapon_visibility=game.view_weapon.visible
	hidden_gear.clear()
	for key in ["Sword","KnightHeaterShield","ArcaneStaff","KaelLongbow","KaelBowString","ArcherArrow","StoneforgeWarhammer"]:
		var equip:Node3D=actor.visual.find_child(key,true,false)
		if is_instance_valid(equip):hidden_gear[equip]=equip.visible;equip.hide()
	set_process(true)
	advance_drink(0.0)
	return true

# Reuse the same existing authored right-hand sword-idle curl as the
# original close-grip mesh, with the animation's native joint lengths.
func _drink_finger_rotations()->Dictionary:
	var clip:Animation
	for candidate in actor.rig.available:
		if str(candidate).to_lower().replace("|","_").ends_with("idle_sword"):
			clip=actor.rig.player.get_animation(candidate);break
	if not clip:return {}
	var rotations:Dictionary={}
	for t in range(clip.get_track_count()):
		if clip.track_get_type(t)!=Animation.TYPE_ROTATION_3D:continue
		var n:String=str(clip.track_get_path(t)).get_slice(":",1)
		if not n.ends_with(".R") or not (n.begins_with("Index") or n.begins_with("Middle") or n.begins_with("Ring") or n.begins_with("Pinky") or n.begins_with("Thumb")):continue
		var idx:int=skeleton.find_bone(n)
		if idx>=0:rotations[idx]=clip.rotation_track_interpolate(t,.10)
	return rotations

func _close_drink_hand(weight:float)->void:
	if finger_rotations.is_empty():return
	var targets:Dictionary={}
	for i in range(skeleton.get_bone_count()):
		if not finger_rotations.has(i):continue
		var local:Transform3D=skeleton.get_bone_pose(i)
		var q:Quaternion=local.basis.orthonormalized().get_rotation_quaternion()
		local.basis=Basis(q.slerp(finger_rotations[i],weight)).scaled(local.basis.get_scale())
		var parent:int=skeleton.get_bone_parent(i)
		var transform:Transform3D=(targets[parent] if targets.has(parent) else skeleton.get_bone_global_pose(parent))*local
		targets[i]=transform
		_override_pose(i,transform,1.0)
	skeleton.force_update_all_bone_transforms()

func _grip_local(side:String,kind:String)->Transform3D:
	var idx:=skeleton.find_bone("Wrist."+side)
	if idx<0:return Transform3D.IDENTITY
	var rest_wrist:Transform3D=actor.global_transform.affine_inverse()*skeleton.global_transform*skeleton.get_bone_global_rest(idx)
	return rest_wrist.affine_inverse()*GearGeometry.frame(actor,kind)

func _wrist_transform(side:String)->Transform3D:
	var idx:=skeleton.find_bone("Wrist."+side)
	return skeleton.global_transform*skeleton.get_bone_global_pose(idx) if idx>=0 else actor.global_transform

func _rotate_wrist(side:String,target:Transform3D,weight:float)->void:
	var idx:=skeleton.find_bone("Wrist."+side)
	if idx<0:return
	var pose:Transform3D=skeleton.get_bone_global_pose(idx)
	var local_target:Transform3D=skeleton.global_transform.affine_inverse()*target
	var a:Quaternion=pose.basis.orthonormalized().get_rotation_quaternion()
	var b:Quaternion=local_target.basis.orthonormalized().get_rotation_quaternion()
	pose.basis=Basis(a.slerp(b,weight)).scaled(pose.basis.get_scale())
	_override_pose(idx,pose,1.0)
	skeleton.force_update_all_bone_transforms()

func _bone_world(bone_name:String)->Vector3:
	if not is_instance_valid(skeleton):return Vector3.ZERO
	var i:=skeleton.find_bone(bone_name)
	if i<0:return actor.global_position+Vector3.UP
	return skeleton.global_transform*skeleton.get_bone_global_pose(i).origin

func _clear_pose()->void:
	if is_instance_valid(skeleton):
		for i in overrides:skeleton.set_bone_global_pose_override(i,Transform3D.IDENTITY,0.0,false)
		skeleton.force_update_all_bone_transforms()
	overrides.clear()

func _override_pose(i:int,pose:Transform3D,weight:float)->void:
	if i<0:return
	skeleton.set_bone_global_pose_override(i,pose,weight,true)
	overrides.append(i)

func _align_bone(pose:Transform3D,from:Vector3,to:Vector3)->Basis:
	if from.length_squared()<.000001 or to.length_squared()<.000001:return pose.basis
	return Basis(Quaternion(from.normalized(),to.normalized()))*pose.basis

## Two-segment arm solve in skeleton local coordinates. We preserve the
## imported skeletal rotation and lengths; only the arms participate.
func _aim_arm(side:String,target_world:Vector3,pole_world:Vector3,weight:float)->void:
	if not is_instance_valid(skeleton) or weight<=0.0:return
	var shoulder_i:=skeleton.find_bone("UpperArm."+side)
	var elbow_i:=skeleton.find_bone("LowerArm."+side)
	var wrist_i:=skeleton.find_bone("Wrist."+side)
	if shoulder_i<0 or elbow_i<0 or wrist_i<0:return
	var inv:=skeleton.global_transform.affine_inverse()
	var shoulder:=skeleton.get_bone_global_pose(shoulder_i)
	var elbow:=skeleton.get_bone_global_pose(elbow_i)
	var wrist:=skeleton.get_bone_global_pose(wrist_i)
	var start:=shoulder.origin
	var a:float=start.distance_to(elbow.origin)
	var b:float=elbow.origin.distance_to(wrist.origin)
	if a<.0001 or b<.0001:return
	var request:=inv*target_world-start
	if request.length_squared()<.0000001:return
	var axis:=request.normalized()
	var d:=clampf(request.length(),absf(a-b)+.0001,(a+b)*.995)
	var tangent:=inv*pole_world-start
	tangent=(tangent-axis*tangent.dot(axis)).normalized()
	if tangent.length_squared()<.001:tangent=axis.cross(Vector3.FORWARD).normalized()
	if tangent.length_squared()<.001:tangent=axis.cross(Vector3.UP).normalized()
	var along:float=(a*a+d*d-b*b)/(2.0*d)
	var height:=sqrt(maxf(0.0,a*a-along*along))
	var joint:=start+axis*along+tangent*height
	var end:=start+axis*d
	var upper:=Transform3D(_align_bone(shoulder,elbow.origin-start,joint-start),start)
	var lower:=Transform3D(_align_bone(elbow,wrist.origin-elbow.origin,end-joint),joint)
	var hand:=Transform3D(_align_bone(wrist,wrist.origin-elbow.origin,end-joint),end)
	_override_pose(shoulder_i,upper,weight)
	_override_pose(elbow_i,lower,weight)
	_override_pose(wrist_i,hand,weight)
	last_bone_targets[side]=skeleton.global_transform*end

func _smooth(a:float,b:float,t:float)->float:
	return smoothstep(a,b,t)

func _process(dt:float)->void:
	advance_drink(dt)

func advance_drink(dt:float)->void:
	if not active:return
	if not is_instance_valid(game) or game.mode!="play" or actor!=game.hero or not is_instance_valid(actor):_finish();return
	elapsed=minf(DURATION,elapsed+maxf(0.0,dt))
	var t:=elapsed
	_clear_pose()
	var up:=Vector3.UP
	var forward:=(-actor.global_basis.z).normalized()
	var right:=actor.global_basis.x.normalized()
	var head:=_bone_world("Head") if is_instance_valid(skeleton) else actor.global_position+up*1.6
	var shoulder:=_bone_world("UpperArm.R") if is_instance_valid(skeleton) else actor.global_position+up*1.35+right*.2
	var current_right:=_bone_world("Wrist.R") if is_instance_valid(skeleton) else initial_right
	var current_left:=_bone_world("Wrist.L") if is_instance_valid(skeleton) else initial_left
	var mouth:=head+forward*.11-up*.015
	var chest:=shoulder-right*.07+forward*.24-up*.25
	var raise:=_smooth(.02,.26,t)
	var drink:=_smooth(.68,1.03,t)*(1.0-_smooth(1.43,1.75,t))
	var weight:=raise*(1.0-_smooth(1.76,DURATION,t))
	var bottle_axis:=up.lerp((-forward*.85+up*.52).normalized(),drink).normalized()
	# First solve the actual wrist to the neck grip frame, not the center
	# of the bottle. The same authored class-hand reference is used by
	# the camera combat rig. This keeps the physical neck enclosed.
	var x:=right
	var z:=x.cross(bottle_axis).normalized()
	x=bottle_axis.cross(z).normalized()
	var b:=Basis(x,bottle_axis,z)
	var goal_grip:=Transform3D(b,chest.lerp(mouth-bottle_axis*(.087-GRIP_HEIGHT),drink))
	var goal_wrist:=goal_grip*right_grip_local.affine_inverse()
	var right_target:=current_right.lerp(goal_wrist.origin,weight)
	var cork_lift:=_smooth(.37,.65,t)
	var left_weight:=_smooth(.25,.39,t)*(1.0-_smooth(.69,.84,t))
	_aim_arm("R",right_target,shoulder+right*.36-forward*.05-up*.18,weight)
	if is_instance_valid(skeleton):
		skeleton.force_update_all_bone_transforms()
		_rotate_wrist("R",goal_wrist,weight)
		_close_drink_hand(weight)
		var grip_world:Transform3D=_wrist_transform("R")*right_grip_local
		var grip_basis:Basis=grip_world.basis.orthonormalized()
		bottle.global_transform=Transform3D(grip_basis,grip_world.origin-grip_basis.y*GRIP_HEIGHT)
		var cork_world:Vector3=bottle.to_global(Vector3(0,.101+cork_lift*.070,0))
		var left_pose:=Transform3D(grip_basis*Basis(Vector3.BACK,PI*.50),cork_world)
		var left_wrist:=left_pose*left_grip_local.affine_inverse()
		_aim_arm("L",current_left.lerp(left_wrist.origin,left_weight),head-right*.45+forward*.12-up*.27,left_weight)
		skeleton.force_update_all_bone_transforms()
		_rotate_wrist("L",left_wrist,left_weight)
		last_grip_error=bottle.to_global(Vector3(0.,GRIP_HEIGHT,0.)).distance_to(grip_world.origin)
	else:
		bottle.global_transform=Transform3D(b,right_target+forward*.025-b.y*GRIP_HEIGHT)
	for equip in hidden_gear:
		if is_instance_valid(equip):equip.hide()
	var cork:=bottle.get_node_or_null("Cork") as Node3D
	var local_cork:=Vector3(0,.101+cork_lift*.070,0)
	if is_instance_valid(cork):
		cork.position=local_cork
		cork.visible=t<.72
	uncorked=t>=.65
	if drink>.88:reached_mouth=true
	last_pose_weight=weight
	bottle.visible=not game.first_person and t<DURATION
	fpp_bottle.visible=game.first_person and t<DURATION
	if game.first_person:refresh_camera_drink()
	if t>=DURATION:_finish()

# Game camera physics calls this as well as animation processing. The
# regular weapon tick must not overwrite the neck grip between frames.
func refresh_camera_drink()->void:
	if not active or not game.first_person or not is_instance_valid(fpp_bottle):return
	var t:float=elapsed
	var weight:float=_smooth(.02,.26,t)*(1.0-_smooth(1.76,DURATION,t))
	var drink:float=_smooth(.68,1.03,t)*(1.0-_smooth(1.43,1.75,t))
	var cork_lift:float=_smooth(.37,.65,t)
	var left_weight:float=_smooth(.25,.39,t)*(1.0-_smooth(.69,.84,t))
	var local_cork:=Vector3(0,.101+cork_lift*.070,0)
	fpp_bottle.visible=true
	if is_instance_valid(bottle):bottle.hide()
	fpp_bottle.position=Vector3(.23*(1.0-drink)+.06,-.26+(weight*.1)+(drink*.10),-.5+drink*.075)
	fpp_bottle.rotation=Vector3(-drink*1.08,0,-drink*.27)
	var fp_cork:=fpp_bottle.get_node_or_null("Cork") as Node3D
	if is_instance_valid(fp_cork):fp_cork.position=local_cork;fp_cork.visible=t<.72
	if is_instance_valid(game.view_weapon):game.view_weapon.hide()
	if is_instance_valid(game.fpp_melee) and game.fpp_melee.has_method("drink_pose"):
		game.fpp_melee.drink_pose(fpp_bottle.transform,fpp_bottle.transform*local_cork,left_weight)

func _finish()->void:
	_clear_pose()
	for equip in hidden_gear:
		if is_instance_valid(equip):equip.visible=hidden_gear[equip]
	hidden_gear.clear();finger_rotations.clear()
	if is_instance_valid(bottle):bottle.queue_free()
	if is_instance_valid(fpp_bottle):fpp_bottle.queue_free()
	if is_instance_valid(game) and is_instance_valid(game.view_weapon) and saved_fpp_weapon_visibility and game.first_person:game.view_weapon.show()
	bottle=null;fpp_bottle=null;skeleton=null;actor=null
	active=false;last_pose_weight=0.0
	set_process(false)
