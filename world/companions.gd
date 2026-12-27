extends Node3D
## Allied party, using actual imported skeletons and non-player-blocking
## CharacterBody capsules. Follows the player's recorded ground trail.
const Actor=preload("res://combat/actor.gd")
const SkinBatch=preload("res://world/skinned_surface_batches_v103.gd")
const ROSTER:Array[Dictionary]=[
	{"name":"Aldric","model":"companion_aldric","role":"blade","range":2.2,"damage":12.0},
	{"name":"Seren","model":"companion_seren","role":"bow","range":10.0,"damage":7.0},
	{"name":"Riel · Priestess","model":"companion_riel","role":"healer","range":8.0,"damage":0.0},
	{"name":"Bram","model":"companion_bram","role":"blade","range":2.0,"damage":11.0}
]
const MAX_MEMBERS:=4
# The three OTHER original player classes can adventure alongside the selected
# hero without replacing the existing named story companions.
const HERO_ROSTER:Array[Dictionary]=[
 {"name":"Knight · Vanguard","class":"swordsman","model":"player_v22/hero_rigged","role":"blade","range":2.2,"damage":17.0},
 {"name":"Mage · Sorcerer","class":"mage","model":"player_v22/mage","role":"magic","range":17.0,"damage":12.0},
 {"name":"Elf · Ranger","class":"elf","model":"player_v22/elf","role":"bow","range":19.0,"damage":11.0},
 {"name":"Dwarf · Guardian","class":"dwarf","model":"player_v22/dwarf","role":"blade","range":2.4,"damage":19.0}
]
var hero_party:=false
var selected_roster:Array[Dictionary]=[]
var game:Node3D
var members:Array[Dictionary]=[]
var trail:Array[Vector3]=[]
var requested_count:=0
var room:=""
var last_sample:=Vector3.ZERO
var camp_fire:Node3D

func configure(owner:Node3D)->void:
	game=owner
	set_physics_process(false)

func active_count()->int:
	return members.size()

func dismiss()->void:
	for m in members:
		_leave_camp(m)
		m.body.queue_free()
	members.clear()
	trail.clear()
	requested_count=0
	hero_party=false
	selected_roster.clear()

func summon(max_members:int, heroes:bool=false)->int:
	if not is_instance_valid(game) or not is_instance_valid(game.player_body):return 0
	if hero_party!=heroes and not members.is_empty():dismiss()
	hero_party=heroes
	selected_roster.clear()
	if heroes:
		for info in HERO_ROSTER:
			if str(info["class"])!=str(game.current_class):selected_roster.append(info)
	else:
		for info in ROSTER:selected_roster.append(info)
	requested_count=clampi(max_members,0,selected_roster.size())
	while members.size()>requested_count:
		members.pop_back().body.queue_free()
	var p:Vector3=game.player_body.global_position
	if trail.is_empty():
		trail.append(p)
		last_sample=p
	room=game.interior_kind
	while members.size()<requested_count:
		var i:=members.size()
		var spot:=_spawn_spot(p,i)
		if spot==Vector3.INF:break
		_create_member(i,spot)
	return active_count()

func _spawn_spot(p:Vector3,i:int)->Vector3:
	var yaw:float=game.hero.rotation.y
	var side:float=-1.0 if i%2==0 else 1.0
	var first_radius:float=(5.0+float(i/2)*3.1) if game.riding else (2.3+float(i/2)*1.45)
	for radius in [first_radius,maxf(first_radius+1.5,3.8),maxf(first_radius+2.5,5.2),maxf(first_radius+3.5,6.2)]:
		for angle in [side*0.42,side*0.85,side*1.35,side*2.0,side*2.8,0.0]:
			var q:=p+(Vector3(0,0,radius)).rotated(Vector3.UP,yaw+angle)
			if not game._legal_position(q):continue
			q.y=game._floor_y(q)+0.06
			if absf(q.y-p.y)>1.7:continue
			var crowded:=false
			for m in members:
				if m.body.global_position.distance_to(q)<(3.8 if game.riding else 1.4):crowded=true
			if crowded or not _open_spawn(q):continue
			if not _line_clear(p+Vector3.UP*.8,q+Vector3.UP*.8):continue
			return q
	return Vector3.INF

func _open_spawn(p:Vector3)->bool:
	var s:=CapsuleShape3D.new()
	s.radius=.29;s.height=1.65
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=s;query.transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*.86)
	query.collision_mask=1
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func _create_member(i:int,p:Vector3)->void:
	var body:=CharacterBody3D.new()
	var info:Dictionary=selected_roster[i]
	body.name="Companion_%s"%info.name
	body.collision_layer=0
	body.collision_mask=1
	body.floor_snap_length=.40
	body.floor_max_angle=deg_to_rad(53.0)
	body.floor_stop_on_slope=true
	add_child(body)
	body.global_position=p
	var capsule:=CapsuleShape3D.new();capsule.radius=.28;capsule.height=1.65
	var collision:=CollisionShape3D.new();collision.shape=capsule;collision.position.y=.825;body.add_child(collision)
	var actor:=Actor.new()
	body.add_child(actor)
	actor.configure("res://assets/actors/%s.glb"%info.model,"companion",100.0,Vector3.ZERO)
	actor.rotation.y=game.hero.rotation.y
	if hero_party and info.role in ["bow","magic"]:
		actor.ranged_motion=preload("res://combat/ranged_motion_v22.gd").new()
		if not actor.ranged_motion.setup(actor,str(info["class"])):actor.ranged_motion=null
	var label:=Label3D.new()
	label.text=info.name;label.font_size=32;label.pixel_size=.0034
	label.position=Vector3(0,2.2,0)
	label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	label.modulate=Color(.7,.89,1.0,.93);label.outline_size=6
	actor.add_child(label)
	members.append({"body":body,"actor":actor,"data":info,"cooldown":0.0,"windup":0.0,"target":null,"stalled":0.0,"horse":null,"capsule":capsule,"mounted":false,"combat_hold":0.0,"label":label,"seated":false,"seat":Vector3.INF,"camp_hidden":[],"cast_elapsed":-1.0,"cast_released":false})

func _set_mounted(m:Dictionary,on:bool)->void:
	if bool(m.mounted)==on:return
	var actor:Node3D=m.actor
	var body:CharacterBody3D=m.body
	if on:
		if not is_instance_valid(m.horse):
			var horse:=Actor.new()
			body.add_child(horse)
			horse.configure("res://assets/actors/horse_rigged.glb","horse",100,Vector3.ZERO,1.0)
			m.horse=horse
			# Exact tack batching on allied mounts only; preserve the original live
			# rider, collision capsule, joints, animated gait and physical reins.
			m["horse_tack_batches"]=SkinBatch.prepare(horse.visual,["RiderSaddle","IronChamfron","RiderReins"])
		m.horse.rotation.y=actor.rotation.y
		m.horse.show()
		m.capsule.radius=.44
		actor.position.y={"companion_aldric":.79,"companion_seren":.79,"companion_riel":.83,"companion_bram":1.01}.get(m.data.model,.80)
		if actor.rig and actor.rig.has("mount"):actor.rig.mounted_pose()
		m.windup=0.0;m.target=null
		_cancel_cast(m)
	else:
		if is_instance_valid(m.horse):m.horse.hide()
		m.capsule.radius=.28
		actor.position.y=0.0
		if actor.rig:actor.rig.release_action()
		actor.using_mount_pose=true
	m.mounted=on

func set_mount_tack_batching(enabled:bool)->void:
	for m in members:
		if is_instance_valid(m.horse):SkinBatch.set_enabled(m.get("horse_tack_batches",[]),enabled)

func _line_clear(a:Vector3,b:Vector3)->bool:
	var q:=PhysicsRayQueryParameters3D.create(a,b,1)
	# Player capsule is the endpoint of healing/formation rays, not a wall.
	# Physical rocks, buildings and wagon hulls still occlude the ray.
	if is_instance_valid(game) and is_instance_valid(game.player_body):q.exclude=[game.player_body.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _trail_target(distance:float)->Vector3:
	if trail.size()==1:return trail[0]
	for i in range(trail.size()-1,0,-1):
		var a:=trail[i];var b:=trail[i-1];var length:=a.distance_to(b)
		if distance<length:return a.lerp(b,distance/maxf(.001,length))
		distance-=length
	return trail[0]

func _ground_distance(a:Vector3,b:Vector3)->float:
	return Vector2(a.x-b.x,a.z-b.z).length()

func _target_point(a:Node3D,p:Vector3)->Vector3:
	if game.battle._is_dragon(a):
		return game.battle._nearest_dragon_point(a,p+Vector3.UP*.9)
	return a.position+Vector3.UP*.8

func _target_distance(a:Node3D,p:Vector3)->float:
	var x:=_target_point(a,p)
	return x.distance_to(p+Vector3.UP*.8)

func _nearest(m:Dictionary,p:Vector3)->Node3D:
	if game.campaign.chill or game.battle._safe(p) or game.battle._safe(game.hero.position):return null
	var found:Node3D
	var best:=maxf(float(m.data.range)+3.5,12.5)
	var dragon_first:Node3D
	var dragon_distance:=INF
	for a in game.battle.enemies:
		if a.dead or not a.visible:continue
		if _target_distance(a,game.hero.position)>(26.0 if hero_party else 15.0):continue
		var target:=_target_point(a,p)
		var d:=target.distance_to(p+Vector3.UP*.8)
		if d<best and _line_clear(p+Vector3.UP*1.0,target):
			found=a;best=d
		if hero_party and game.battle._is_dragon(a) and d<maxf(float(m.data.range)+8.0,20.0) and d<dragon_distance and _line_clear(p+Vector3.UP*1.0,target):
			dragon_first=a;dragon_distance=d
	return dragon_first if is_instance_valid(dragon_first) else found

func _walk_dir(p:Vector3,t:Vector3,dt:float,speed:float)->Vector3:
	var d:=t-p;d.y=0
	if d.length()<.24:return Vector3.ZERO
	d=d.normalized()
	for a in [0.0,.48,-.48,1.0,-1.0,1.5,-1.5]:
		var v:=d.rotated(Vector3.UP,a)
		var test:=p+v*maxf(.55,dt*speed*2.0)
		if not game._legal_position(test):continue
		test.y=game._floor_y(test)
		if test.y<p.y-.72 or test.y>p.y+.68:continue
		if not _line_clear(p+Vector3.UP*.82,test+Vector3.UP*.82):continue
		return v
	return Vector3.ZERO

func _avoidance(m:Dictionary,current:Vector3,desired:Vector3,mounted:bool)->Dictionary:
	# Soft footprint steering uses the next half-second of motion, not a teleport.
	# Mounted bodies have longer swept footprints; slow in queues and steer away
	# from both horses and carts while reserving a safe gap behind the player.
	var flee:=Vector3.ZERO;var brake:=1.0
	var actors:Array=[]
	var radius:=3.1 if mounted else 1.12
	actors.append({"p":game.player_body.global_position,"v":game.player_body.velocity,"r":radius+(1.1 if mounted else .22)})
	for other in members:
		if other==m:continue
		var ob:CharacterBody3D=other.body
		actors.append({"p":ob.global_position,"v":ob.velocity,"r":radius})
	if is_instance_valid(game.travelers) and game.interior_kind.is_empty():
		for wagon in game.travelers.carts:
			for entity in [wagon.horse,wagon.wagon]:
				if is_instance_valid(entity):
					actors.append({"p":entity.global_position,"v":-entity.global_transform.basis.z*float(wagon.get("actual_speed",wagon.get("speed",0.0))),"r":3.25 if mounted else 1.65})
	for o in actors:
		var op:Vector3=o.p
		if absf(op.y-current.y)>2.0:continue
		var sep:=current-op;sep.y=0
		var dist:=sep.length()
		if dist<.02:
			sep=Vector3(1,0,0).rotated(Vector3.UP,float(members.find(m))*1.8)
			dist=.02
		var away:=sep.normalized();var limit:float=o.r
		if dist<limit+1.3:
			var intensity:=1.0-smoothstep(limit*.65,limit+1.3,dist)
			flee+=away*intensity*1.3
			var forward:float=desired.dot(-away)
			if forward>.35:brake=minf(brake,smoothstep(limit*.65,limit+1.1,dist))
		# Predict impending intersection when both are moving forward.
		var pv:Vector3=o.v;pv.y=0
		var next:=sep+(desired*(7.0 if mounted else 2.5)-pv)*.45
		if next.length()<limit*.83 and desired.dot(-away)>.2:
			brake=minf(brake,.35)
	return {"steer":flee,"brake":brake}

func update_party(dt:float)->void:
	if not is_instance_valid(game) or requested_count<=0:return
	var p:Vector3=game.player_body.global_position
	# Authored interior transitions move the player between separated rooms.
	# Reassemble allies at that actual room's doorway; never modify the player.
	if room!=game.interior_kind or p.distance_to(last_sample)>35.0:
		var count:=requested_count
		var previous_hero_party:=hero_party
		dismiss()
		summon(count,previous_hero_party)
		return
	if p.distance_to(last_sample)>.52:
		trail.append(p);last_sample=p
		if trail.size()>150:trail.pop_front()
	if members.size()<requested_count and Engine.get_physics_frames()%45==0:summon(requested_count,hero_party)
	if game.resting and is_instance_valid(game.rest_fire):
		camp_fire=game.rest_fire
		for m in members:_rest_member(m,dt)
		return
	if is_instance_valid(camp_fire):
		for m in members:_leave_camp(m)
		camp_fire=null
	for i in range(members.size()):
		var m:Dictionary=members[i]
		var body:CharacterBody3D=m.body
		var actor:Node3D=m.actor
		var current:=body.global_position
		var healer:bool=str(m.data.role)=="healer"
		var needs_heal:bool=healer and (game.battle.health<game.battle.max_health*.80 or game.battle.curse_time>0.0)
		var threat:Node3D=null if healer else _nearest(m,current)
		m.combat_hold=maxf(0.0,float(m.combat_hold)-dt)
		if is_instance_valid(threat) or needs_heal:m.combat_hold=3.0
		# Dismount to fight when the player's actual nearby hostile is acquired.
		# Retain a brief clear timer to avoid rapid mount/dismount oscillations.
		var mounted:bool=game.riding and float(m.combat_hold)<=0.0
		_set_mounted(m,mounted)
		var target_position:=_trail_target((5.5+float(i)*4.6) if mounted else (2.4+float(i)*1.35))
		var side_distance:=3.2+float(i/2)*.9 if mounted else 1.35+float(i/2)*.45
		var rear_distance:=5.5+float(i/2)*4.6 if mounted else 2.4+float(i/2)*1.5
		var desired:=p+Vector3((-1.0 if i%2==0 else 1.0)*side_distance,0,rear_distance).rotated(Vector3.UP,game.hero.rotation.y)
		# Keep the long mounted train on its established path even after the rider
		# stops. Only dismounted allies use the close two-column resting formation.
		if not mounted and game.player_body.velocity.length()<.5 and game._legal_position(desired) and _ground_distance(current,p)<11.0:
			desired.y=game._floor_y(desired)
			if absf(desired.y-p.y)<1.0 and _line_clear(current+Vector3.UP*.82,desired+Vector3.UP*.82):target_position=desired
		m.cooldown=maxf(0.0,float(m.cooldown)-dt)
		var enemy:Node3D=null if mounted else threat
		if game.campaign.chill or mounted:
			m.windup=0.0;m.target=null
			_cancel_cast(m)
			if game.campaign.chill:m.combat_hold=0.0
		if healer:
			# Priestess follows from rear, never swings a weapon or targets enemies.
			if needs_heal and not mounted and _ground_distance(current,p)<float(m.data.range) and m.cooldown<=0.0 and _line_clear(current+Vector3.UP,game.hero.position+Vector3.UP):
				actor.trigger_anim("spell")
				game.battle.priestess_restore(35.0,current)
				m.cooldown=5.0
				target_position=current
				_face(actor,p-current,dt)
		elif float(m.cast_elapsed)>=0.0:
			# Real authored bow draw / staff cast, with release at its visible key
			# and a physical projectile from the weapon/hand, then recovery.
			target_position=current
			var e:Node3D=m.target
			if not is_instance_valid(e) or e.dead or game.campaign.chill or mounted:
				_cancel_cast(m);m.target=null
			else:
				_face(actor,_target_point(e,current)-current,dt)
				m.cast_elapsed=float(m.cast_elapsed)+dt
				var motion:RefCounted=actor.ranged_motion
				if motion!=null:
					motion.seek(float(m.cast_elapsed),bool(m.cast_released))
					var release_time:=.46 if m.data.role=="bow" else .41
					if float(m.cast_elapsed)>=release_time and not bool(m.cast_released):
						m.cast_released=true
						var origin:Vector3=motion.origin()
						var point:=_target_point(e,origin-Vector3.UP*.8)
						if origin.distance_to(point)<=float(m.data.range)+2.0 and _line_clear(origin,point) and not game.battle._safe(game.hero.position):
							game.battle.launch(origin,point-origin,true,float(m.data.damage),"arrow" if m.data.role=="bow" else "magic",actor)
							actor.set_meta("party_casts",int(actor.get_meta("party_casts",0))+1)
							game.sound.cue("spell",origin,-12)
						motion.seek(float(m.cast_elapsed),true)
					if float(m.cast_elapsed)>=float(motion.length):
						_cancel_cast(m);m.target=null
				else:
					_cancel_cast(m);m.target=null
		elif float(m.windup)>0.0:
			m.windup=maxf(0.0,float(m.windup)-dt)
			var e:Node3D=m.target
			if is_instance_valid(e) and not e.dead and not game.campaign.chill:
				target_position=current
				_face(actor,_target_point(e,current)-current,dt)
				var hit_point:=_target_point(e,current)
				if float(m.windup)<=0 and _target_distance(e,current)<=float(m.data.range)+.9 and _line_clear(current+Vector3.UP,hit_point) and not game.battle._safe(game.hero.position):
					if m.data.role=="blade":
						var hp_before:float=e.health
						game.battle.damage_enemy(e,float(m.data.damage),current)
						if e.health<hp_before and game.battle._is_dragon(e):
							actor.set_meta("party_dragon_hits",int(actor.get_meta("party_dragon_hits",0))+1)
						game.sound.cue("parry",hit_point,-12)
					else:
						var origin:=current+Vector3.UP*1.25
						game.battle.launch(origin,hit_point-origin,true,float(m.data.damage),"arrow" if m.data.role=="bow" else "magic",actor)
						game.sound.cue("spell",origin,-12)
					m.target=null
		elif is_instance_valid(enemy) and _ground_distance(current,p)<(25.0 if hero_party else 18.0):
			if _target_distance(enemy,current)<=float(m.data.range) and m.cooldown<=0.0:
				target_position=current
				_face(actor,_target_point(enemy,current)-current,dt)
				m.target=enemy;m.cooldown=2.15+float(i)*.22
				if hero_party and actor.ranged_motion!=null and actor.ranged_motion.start():
					m.cast_elapsed=0.0;m.cast_released=false;m.windup=0.0
				else:
					m.windup=.34 if hero_party and m.data.role=="blade" else .29
					actor.trigger_anim("attack" if m.data.role=="blade" else ("ranged" if m.data.role=="bow" else "spell"))
			else:
				var enemy_pos:=_target_point(enemy,current)
				var spacing:=1.45 if m.data.role=="blade" else float(m.data.range)*.67
				var away:=current-enemy_pos;away.y=0
				if away.length()<.08:away=Vector3.BACK
				if m.data.role=="blade" or _target_distance(enemy,current)>float(m.data.range):
					target_position=enemy_pos+away.normalized()*spacing
					target_position.y=game._floor_y(target_position)
		var distance:=_ground_distance(target_position,current)
		var player_speed:=Vector2(game.player_body.velocity.x,game.player_body.velocity.z).length()
		var speed:=clampf(distance*1.8,0.0,6.3) if not mounted else clampf(player_speed+distance*1.3-.8,0.0,13.2)
		var dir:=_walk_dir(current,target_position,dt,speed) if distance>.38 else Vector3.ZERO
		var avoid:=_avoidance(m,current,dir,mounted)
		var steer:Vector3=dir+avoid.steer
		if steer.length()>.08:
			var candidate:=current+steer.normalized()*1.1
			candidate.y=game._floor_y(candidate)
			if game._legal_position(candidate) and absf(candidate.y-current.y)<.75 and _line_clear(current+Vector3.UP*.82,candidate+Vector3.UP*.82):
				dir=steer.normalized()
		if dir.length()>1.0:dir=dir.normalized()
		speed*=float(avoid.brake)
		if avoid.steer.length()>.5 and speed<.5:speed=1.2 if mounted else .65
		body.velocity.x=dir.x*speed
		body.velocity.z=dir.z*speed
		body.velocity.y=-.4 if body.is_on_floor() else body.velocity.y-20.0*dt
		body.move_and_slide()
		var actual:=_ground_distance(body.global_position,current)/maxf(.001,dt)
		if actual>.08:_face(actor,body.global_position-current,dt)
		if is_instance_valid(enemy) and distance<.38:_face(actor,_target_point(enemy,current)-current,dt)
		if mounted:
			var horse:Node3D=m.horse
			horse.rotation.y=actor.rotation.y
			horse.anim(dt,actual>.08,1.0,false,actual)
			if actor.rig and actor.rig.has("mount"):actor.rig.mounted_pose(actual)
		elif float(m.cast_elapsed)<0.0:actor.anim(dt,actual>.08,1.0,false,actual)
		# On steep drops followers stay on walkable ground; do not snap through obstacles.
		if body.global_position.y < game._floor_y(body.global_position)-8.0:
			body.queue_free();members.remove_at(i);break

func _cancel_cast(m:Dictionary)->void:
	if float(m.get("cast_elapsed",-1.0))>=0.0 and is_instance_valid(m.actor) and m.actor.ranged_motion!=null:m.actor.ranged_motion.finish()
	m.cast_elapsed=-1.0;m.cast_released=false

func _face(actor:Node3D,d:Vector3,dt:float)->void:
	if Vector2(d.x,d.z).length()>.05:
		actor.rotation.y=lerp_angle(actor.rotation.y,atan2(-d.x,-d.z),1.0-exp(-8.0*dt))

func _rest_member(m:Dictionary,dt:float)->void:
	# Follow an actual walking approach, then settle at one unique slot. While
	# the party is resting, combat and regular trail-following cannot wake them.
	_set_mounted(m,false)
	var body:CharacterBody3D=m.body
	var actor:Node3D=m.actor
	var current:=body.global_position
	m.target=null;m.windup=0.0;m.combat_hold=0.0
	_cancel_cast(m)
	if m.seat==Vector3.INF:
		m.seat=camp_fire.claim_seat(str(m.data.name),current)
		if m.seat==Vector3.INF:
			var angle:=TAU*float(members.find(m)+1)/5.0
			var x:=camp_fire.global_position+Vector3(cos(angle),0,sin(angle))*3.0
			x.y=game._floor_y(x)
			m.seat=x if game._legal_position(x) else current
	var seat:Vector3=m.seat
	if not bool(m.seated) and _ground_distance(current,seat)>.24:
		var target:=seat
		# Go around the fire, not through it. Approach from the outer tangent
		# whenever the direct contact ray is blocked by the real fire collider.
		if not _line_clear(current+Vector3.UP*.28,seat+Vector3.UP*.28):
			var center:Vector3=camp_fire.global_position
			var from:=Vector2(current.x-center.x,current.z-center.z)
			var to:=Vector2(seat.x-center.x,seat.z-center.z)
			var turn:=wrapf(to.angle()-from.angle(),-PI,PI)
			var next_angle:=from.angle()+clampf(turn,-.75,.75)
			target=center+Vector3(cos(next_angle),0,sin(next_angle))*maxf(2.6,minf(from.length(),3.0))
			target.y=game._floor_y(target)
		var speed:=clampf(_ground_distance(current,target)*2.1,1.0,3.4)
		var dir:=_walk_dir(current,target,dt,speed)
		body.velocity=Vector3(dir.x*speed,-.5 if body.is_on_floor() else body.velocity.y-20.0*dt,dir.z*speed)
		body.move_and_slide()
		var actual:=_ground_distance(body.global_position,current)/maxf(dt,.001)
		if actual>.05:_face(actor,body.global_position-current,dt)
		actor.anim(dt,actual>.05,1.0,false,actual)
		return
	if not bool(m.seated):
		body.global_position=seat+Vector3.UP*.035;body.velocity=Vector3.ZERO
		m.seated=true
		actor.rotation.y=atan2(-(camp_fire.global_position.x-seat.x),-(camp_fire.global_position.z-seat.z))
		actor.set_seated_wardrobe(true)
		for key in ["AldricArmingSword","BramWarAxe","SerenLongbow","ArcherArrow","RielHolyStaff","CompanionKiteShield"]:
			var item:Node=actor.visual.find_child(key,true,false)
			if item is Node3D and item.visible:
				item.hide();m.camp_hidden.append(item)
		if actor.rig:
			actor.rig.release_action();actor.rig.play_state("rest",0.0,.30,true)
	else:body.velocity=Vector3.ZERO

func _leave_camp(m:Dictionary)->void:
	if is_instance_valid(camp_fire):camp_fire.release_seat(str(m.data.name))
	if bool(m.get("seated",false)):
		var actor:Node3D=m.actor
		actor.set_seated_wardrobe(false)
		for item in m.camp_hidden:
			if is_instance_valid(item):item.show()
		m.camp_hidden.clear()
		if actor.rig:
			actor.rig.release_action();actor.rig.play_state("idle",0.0,.22,true)
	m.seated=false;m.seat=Vector3.INF
