extends Node3D
## One bounded, genuine human-vs-demon skirmish outside the surface sanctuary.
## It is a special portal-unlocked invasion, never ordinary wilderness spawn.
## Player attacks use the same registered battle enemies and loot controller;
## allies only target demons and demons only target allies/player.
const Actor=preload("res://combat/actor.gd")
const MAIN_IDS:=[ "ash_imp","shadow_stalker","royal_demon_guard","abyssal_knight" ]
const GUARD_MODELS:=[ "royal_sentinel","royal_archer","royal_pikeman","royal_captain","royal_archer","royal_sentinel" ]
const TRIGGER_RADIUS:=47.0
const CULL_RADIUS:=78.0
const LEASH:=20.0
const GUARD_LIMIT:=4
const DEMON_LIMIT:=4
const RESERVATION_LIMIT:=GUARD_LIMIT+DEMON_LIMIT
var game:Node3D
var realm:Node3D
var battle:Node3D
var center:=Vector3.INF
var approach:=Vector3.INF
var phase:="idle"
var visited_demon:=false
var completed:=false
var cooldown:=0.0
var units:Array[Dictionary]=[]
var queue:Array[Dictionary]=[]
var arrows:Array[Dictionary]=[]
var stage_clock:=0.0
var encounter_clock:=0.0
var human_hits:=0
var demon_hits:=0
var player_hits:=0
var clear_count:=0
var arrow_mesh:Mesh
var arrow_mat:StandardMaterial3D
var ember_mesh:Mesh
var ember_mat:StandardMaterial3D
var marker:Label3D
var max_live_units:=0

func configure(owner:Node3D)->void:
	game=owner;realm=game.realm;battle=game.battle
	center=_find_site()
	if center==Vector3.INF:return
	var pin:={"name":"Demon Invasion · Crown Defense","x":center.x,"z":center.z,"poi":"monster"}
	var duplicate:=false
	for p in realm.map_pins:
		if str(p.name)==pin.name:duplicate=true;break
	if not duplicate:realm.map_pins.append(pin)
	# The atlas already routes along authored roads then to the exact pin.
	# Do not manufacture a fake straight road across unknown terrain.
	approach=_walkable_approach(center)
	marker=Label3D.new();marker.text="CROWN DEFENSE · DEMON INVASION"
	marker.font_size=34;marker.pixel_size=.012;marker.outline_size=7;marker.billboard=BaseMaterial3D.BILLBOARD_ENABLED;marker.modulate=Color(.98,.76,.31)
	add_child(marker);marker.position=center+Vector3.UP*3.2;marker.hide()
	var shaft:=CylinderMesh.new();shaft.height=.72;shaft.top_radius=.006;shaft.bottom_radius=.016;shaft.radial_segments=5;shaft.rings=1;arrow_mesh=shaft
	arrow_mat=StandardMaterial3D.new();arrow_mat.albedo_color=Color(.82,.71,.48);arrow_mat.roughness=.87
	var orb:=SphereMesh.new();orb.radius=.12;orb.height=.24;orb.radial_segments=7;orb.rings=4;ember_mesh=orb
	ember_mat=StandardMaterial3D.new();ember_mat.albedo_color=Color(1,.23,.055);ember_mat.emission_enabled=true;ember_mat.emission=Color(1,.25,.035);ember_mat.emission_energy_multiplier=1.15

func unlocked()->bool:
	if not is_instance_valid(game):return false
	return visited_demon or (bool(game.campaign.beacon) and bool(game.campaign.warden))

func active()->bool:return phase in ["mobilizing","active"]

# Contract for the shared battle budget. Call update_event BEFORE the
# standard AI refresh. Pending slots reserve future staged rigs so a
# newly spawned unit cannot overshoot the single global 10-AI frame cap.
func reserved_ai_slots()->int:
	if not active():return 0
	var count:=queue.size() if phase=="mobilizing" else 0
	for row in units:
		if is_instance_valid(row.actor) and not row.actor.dead:count+=1
	return mini(RESERVATION_LIMIT,count)
func active_demon_ids()->Array[int]:
	var result:Array[int]=[]
	if not active():return result
	for row in units:
		if row.team==1 and is_instance_valid(row.actor) and not row.actor.dead:
			result.append(row.actor.get_instance_id())
	return result
func active_demon_actors()->Array[Node3D]:
	var result:Array[Node3D]=[]
	if not active():return result
	for row in units:
		if row.team==1 and is_instance_valid(row.actor) and not row.actor.dead:result.append(row.actor)
	return result

func save_state()->Dictionary:return {"visited":visited_demon,"completed":completed,"clears":clear_count}
func load_state(data:Dictionary)->void:
	visited_demon=bool(data.get("visited",false));completed=bool(data.get("completed",false));clear_count=int(data.get("clears",0))
	if completed:phase="cleared"

func _ground(x:float,z:float)->Vector3:return Vector3(x,realm.height_at(x,z),z)
func _valid(p:Vector3)->bool:
	return p.is_finite() and not battle._safe(p) and not battle._citadel_position(p) and not realm.is_lord_arena_pad(p.x,p.z) and realm.legal_position(p)

func _walkable_approach(p:Vector3)->Vector3:
	# Route anchor is nearest existing actual road point, only if the
	# off-road final approach passes a real dense terrain walkability scan.
	var q:=Vector2(p.x,p.z)
	var choices:Array[Dictionary]=[]
	for raw in realm.map_paths():
		var path:=PackedVector2Array(raw)
		for i in range(path.size()-1):
			var near:=Geometry2D.get_closest_point_to_segment(q,path[i],path[i+1])
			var d:=near.distance_squared_to(q)
			if d<3600.:choices.append({"point":near,"distance":d})
	choices.sort_custom(func(a,b):return a.distance<b.distance)
	for i in range(mini(16,choices.size())):
		var anchor:Vector2=choices[i].point
		var steps:int=maxi(1,ceili(anchor.distance_to(q)/.65))
		var prior:Vector3=_ground(anchor.x,anchor.y)
		var valid:bool=realm.legal_position(prior)
		for j in range(1,steps+1):
			if not valid:break
			var xy:=anchor.lerp(q,float(j)/steps)
			var next:=_ground(xy.x,xy.y)
			valid=realm.legal_position(next) and not realm.lake_water_contains(next.x,next.z) and absf(next.y-prior.y)<.58
			prior=next
		if valid:return _ground(anchor.x,anchor.y)
	return Vector3.INF

func _find_site()->Vector3:
	# Prefer a real broad roadside field near the portal, away from the
	# portal itself and existing lord arenas. Search terrain, never force
	# a guessed spot or alter the world collision to make one.
	var options:Array[Vector2]=[]
	for raw in realm.map_paths():
		var path:=PackedVector2Array(raw)
		for i in range(1,path.size()-1,5):
			var at:=path[i]
			if at.y>-235. or at.y<-355. or at.x<35. or at.x>210.:continue
			var tangent:Vector2=(path[i+1]-path[i-1]).normalized()
			var normal:=Vector2(-tangent.y,tangent.x)
			for side in [-1.,1.]:
				for offset in [10.,16.,23.]:
					options.append(at+normal*float(side)*float(offset))
	var candidates:Array[Dictionary]=[]
	var portal:Vector3=game.demon_realm.entry_world if is_instance_valid(game.demon_realm) else Vector3(102,0,-302)
	for option in options:
		var p:=_ground(option.x,option.y)
		if not _valid(p) or _horizontal(p,portal)<24.0 or realm.is_lord_arena_pad(p.x,p.z):continue
		var low:=p.y;var high:=p.y;var count:=0
		var can_spawn:=true
		for d in [Vector2(-7,-5.0),Vector2(-7,-1.5),Vector2(-7,1.5),Vector2(-7,5.0),Vector2(7,-5.0),Vector2(7,-1.5),Vector2(7,1.5),Vector2(7,5.0)]:
			var q:=_ground(option.x+d.x,option.y+d.y)
			if not _valid(q) or realm.is_lord_arena_pad(q.x,q.z):continue
			count+=1;low=minf(low,q.y);high=maxf(high,q.y)
			if absf(q.y-p.y)>2.5:can_spawn=false
		if count<8 or not can_spawn or high-low>4.0:continue
		var score:float=high-low+_horizontal(p,portal)*.025
		candidates.append({"p":p,"score":score})
	candidates.sort_custom(func(a,b):return a.score<b.score)
	for i in range(mini(25,candidates.size())):
		var p:Vector3=candidates[i].p
		if _walkable_approach(p).is_finite():return p
	return Vector3.INF

func _site_point(offset:Vector3)->Vector3:
	for jitter in [Vector3.ZERO,Vector3(1.3,0,0),Vector3(-1.3,0,0),Vector3(0,0,1.3),Vector3(0,0,-1.3)]:
		var p:=_ground(center.x+offset.x+jitter.x,center.z+offset.z+jitter.z)
		if _valid(p) and absf(p.y-center.y)<2.6:
			var occupied:=false
			for u in units:
				if is_instance_valid(u.actor) and u.actor.position.distance_to(p)<1.35:occupied=true
			if not occupied:return p
	return Vector3.INF

func _notify(text_:String)->void:
	game.message=text_;game.message_timer=3.8

func update_event(dt:float)->void:
	if not is_instance_valid(game) or not is_instance_valid(battle) or center==Vector3.INF:return
	if battle.demon_active:
		visited_demon=true
		if active() or not units.is_empty():_cleanup()
		if not completed:phase="idle"
		return
	if battle.survival_mode or bool(game.campaign.survival) or game.campaign.chill:
		if not units.is_empty() or not queue.is_empty():_cleanup()
		phase="cleared" if completed else "idle"
		return
	if not unlocked():return
	var viewer:Vector3=game.hero.position
	var distance:=Vector2(viewer.x-center.x,viewer.z-center.z).length()
	if phase=="cleared":
		# Brief victory animation in the same field, then retire the defenders.
		if not units.is_empty():
			cooldown-=dt
			if cooldown<=0.0 or distance>CULL_RADIUS:_cleanup()
			else:
				for u in units:
					if is_instance_valid(u.actor) and not u.actor.dead and u.team==0:u.actor.anim(dt,false)
		return
	if phase=="cooldown":
		cooldown=maxf(0.0,cooldown-dt)
		if cooldown<=0.0 and distance>TRIGGER_RADIUS+6.0:phase="idle"
		return
	if active() and (distance>CULL_RADIUS or battle._safe(viewer) or not game.interior_kind.is_empty()):
		_cleanup();phase="cooldown";cooldown=16.0;return
	if phase=="idle":
		if distance<TRIGGER_RADIUS and not battle._safe(viewer) and str(game.mode)=="play" and game.interior_kind.is_empty():
			_start()
		return
	if phase=="mobilizing":
		stage_clock+=dt
		# Construct one rig per staggered budget. At <=9 active actors the
		# skirmish remains far cheaper than an unbounded crowd simulation.
		if stage_clock>=.16:
			stage_clock=0.0
			if not queue.is_empty():_spawn_unit(queue.pop_front())
			if queue.is_empty():
				var friendly:=0;var hostile:=0
				for u in units:
					if u.team==0:friendly+=1
					else:hostile+=1
				if friendly>=2 and hostile>=2:phase="active";_notify("DEMON RAID · Stand with the Crown's defenders!")
				else:_cleanup();phase="cooldown";cooldown=12.0
		return
	if phase!="active":return
	encounter_clock+=dt
	var humans:=0;var demons:=0
	for u in units:
		var a:Node3D=u.actor
		if not is_instance_valid(a) or a.dead:continue
		if u.team==0:humans+=1
		else:demons+=1
		_tick_unit(u,dt,viewer)
	_update_arrows(dt)
	if demons==0:
		completed=true;clear_count+=1;phase="cleared";cooldown=7.0
		if is_instance_valid(marker):marker.text="DEMON RAID REPELLED"
		_notify("VICTORY · The Crown's defenders repelled the demon raid.")
	elif humans==0 and not bool(get_meta("defenders_fallen",false)):
		set_meta("defenders_fallen",true);_notify("DEFENDERS FALLEN · Defeat the surviving invaders!")
	# A stalled encounter never ties up the rest of the world forever.
	if encounter_clock>150.0:
		_cleanup();phase="cooldown";cooldown=20.0

func _start()->void:
	phase="mobilizing";stage_clock=.18;encounter_clock=0.0
	set_meta("defenders_fallen",false);units.clear();queue.clear()
	var guards:=GUARD_LIMIT
	var demons:=DEMON_LIMIT
	for i in range(maxi(guards,demons)):
		if i<guards:queue.append({"team":0,"i":i,"model":GUARD_MODELS[i]})
		if i<demons:queue.append({"team":1,"i":i,"id":MAIN_IDS[i]})
	if is_instance_valid(marker):marker.text="CROWN DEFENSE · DEMON INVASION";marker.show()
	_notify("WARNING · Demons approach the Crown's rear frontier.")

func _spawn_unit(rec:Dictionary)->void:
	var team:int=rec.team;var i:int=rec.i
	# Different lines and a real closing distance; actors walk into contact.
	var offset:=Vector3(6.9 if team==0 else -7.0,0,(float(i)-1.5)*3.1)
	if team==0 and i in [1,4]:offset.x+=2.0
	var p:=_site_point(offset)
	if p==Vector3.INF:return
	var a:Node3D
	var role:="melee"
	var power:=17.0;var speed:=1.55;var reach:=2.3
	if team==0:
		a=Actor.new();add_child(a);a.name="CrownDefense_"+str(rec.model)+"_"+str(i)
		a.configure("res://assets/actors/"+str(rec.model)+".glb","royal_invasion",155.0,p,1.0)
		role="archer" if str(rec.model)=="royal_archer" else ("spear" if str(rec.model)=="royal_pikeman" else "melee")
		power=19.0 if role=="archer" else 22.0 if role=="spear" else 24.0
		reach=10.5 if role=="archer" else 3.2 if role=="spear" else 2.35
		var tag:=Label3D.new();tag.text="CROWN ARCHER" if role=="archer" else "CROWN KNIGHT";tag.font_size=29;tag.pixel_size=.0035;tag.outline_size=5;tag.position=Vector3.UP*2.15;tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED;tag.modulate=Color(.66,.87,1.0);a.add_child(tag)
		for m in a.visual.find_children("*","MeshInstance3D",true,false):m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		a=battle.spawn_invasion(str(rec.id),p)
		if not is_instance_valid(a):return
		var roster:Dictionary=a.get_meta("roster_record",{})
		role=str(roster.get("role","melee"));power=float(roster.get("atk",18.0))*.83;speed=minf(2.3,float(roster.get("speed",1.5)))
		reach=7.5 if role=="fire" else (3.2 if role=="spear" else 2.35)
		a.set_meta("invasion_actor",true)
		a.set_meta("ai_suspended",false)
		for m in a.visual.find_children("*","MeshInstance3D",true,false) if is_instance_valid(a.visual) else []:m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Facing across the line: Godot imported humanoids face local -Z.
	a.rotation.y=PI*.5 if team==0 else -PI*.5
	a.show();if_valid_rig(a,true)
	units.append({"actor":a,"team":team,"home":p,"role":role,"power":power,"speed":speed,"reach":reach,"cool":.24+float(i)*.12,"windup":-1.0,"target":null,"retarget":0.0})
	max_live_units=maxi(max_live_units,units.size())

func if_valid_rig(a:Node3D,on:bool)->void:
	if a.rig and is_instance_valid(a.rig.player):a.rig.player.active=on

func _horizontal(a:Vector3,b:Vector3)->float:return Vector2(a.x-b.x,a.z-b.z).length()
func _line_clear(from:Vector3,to:Vector3)->bool:
	var ray:=PhysicsRayQueryParameters3D.create(from+Vector3.UP*.65,to+Vector3.UP*.65,1)
	if is_instance_valid(game.player_body):ray.exclude=[game.player_body.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _target(u:Dictionary,viewer:Vector3)->Node3D:
	var a:Node3D=u.actor;var best:Node3D;var dist:=INF
	for other in units:
		var t:Node3D=other.actor
		if other.team==u.team or not is_instance_valid(t) or t.dead:continue
		var d:=_horizontal(a.position,t.position)
		if d<dist:best=t;dist=d
	if u.team==1 and not battle._safe(viewer) and _horizontal(viewer,center)<LEASH and battle.health>0.0:
		var d:=_horizontal(a.position,viewer)
		# An army fights its soldiers first, but the player can engage directly.
		if d<11.0 and (best==null or d<dist*.74):best=game.hero
	return best

func _target_alive(t:Node3D)->bool:
	if not is_instance_valid(t):return false
	if t==game.hero:return battle.health>0.0 and not battle._safe(t.position)
	return not bool(t.dead) and _valid(t.position)

func _move(a:Node3D,desired:Vector3,dt:float,speed:float)->bool:
	var d:=desired-a.position;d.y=0.0
	if d.length()<.1:return false
	var direction:=d.normalized()
	for angle in [0.0,.48,-.48,.95,-.95]:
		var proposed:=a.position+direction.rotated(Vector3.UP,angle)*minf(d.length(),dt*speed)
		proposed.y=realm.height_at(proposed.x,proposed.z)
		if _horizontal(proposed,center)>LEASH or not _valid(proposed) or absf(proposed.y-a.position.y)>.55:continue
		if not _line_clear(a.position,proposed):continue
		a.position=proposed
		return true
	return false

func _face(a:Node3D,to:Vector3,dt:float)->void:
	var d:=to-a.position;d.y=0
	if d.length()>.06:a.rotation.y=lerp_angle(a.rotation.y,atan2(-d.x,-d.z),1.0-exp(-dt*9.0))

func _tick_unit(u:Dictionary,dt:float,viewer:Vector3)->void:
	var a:Node3D=u.actor
	var seen:=_horizontal(a.position,viewer)<CULL_RADIUS
	a.visible=seen;if_valid_rig(a,seen)
	if not seen:return
	u.cool=maxf(0.0,float(u.cool)-dt)
	u.retarget=maxf(0.0,float(u.retarget)-dt)
	var target:Node3D=u.target
	if float(u.windup)>=0.0:
		u.windup=float(u.windup)-dt
		a.set_meta("windup",u.windup)
		if float(u.windup)<=0.0:
			u.windup=-1.0;a.set_meta("windup",-1.0)
			if _target_alive(target) and _horizontal(a.position,target.position)<float(u.reach)+.85 and _line_clear(a.position,target.position):
				if u.role in ["archer","fire"]:_projectile(u,target)
				else:_damage(u,target)
			u.cool=1.55 if u.team==0 else 1.82
		a.anim(dt,false)
		if u.team==1:battle._animate_roster(a,dt,false)
		return
	if u.retarget<=0.0 or not _target_alive(target):
		target=_target(u,viewer);u.target=target;u.retarget=.28
	if not _target_alive(target):
		a.anim(dt,false);return
	_face(a,target.position,dt)
	var d:=_horizontal(a.position,target.position)
	var reach:float=u.reach
	var moving:=false
	if d>reach*.82:
		var toward:=target.position
		# Small opposing shoulder lanes reduce stacked combat silhouettes.
		var sep:=Vector3.ZERO
		for other in units:
			if other==u or other.team!=u.team or not is_instance_valid(other.actor) or other.actor.dead:continue
			var q:Vector3=a.position-other.actor.position;q.y=0
			if q.length()>.03 and q.length()<1.1:sep+=q.normalized()*(1.1-q.length())
		toward+=sep*.45
		moving=_move(a,toward,dt,float(u.speed))
	elif d<reach and u.cool<=0.0 and _line_clear(a.position,target.position):
		u.windup=.34 if u.role=="archer" else (.45 if u.role=="fire" else .27)
		a.set_meta("windup",u.windup)
		a.trigger_anim("ranged" if u.role=="archer" else ("spell" if u.role=="fire" else "attack"))
		a.attack=1.0
	a.anim(dt,moving,1.0,false,float(u.speed) if moving else 0.0)
	if u.team==1:battle._animate_roster(a,dt,moving)

func _damage(u:Dictionary,target:Node3D)->void:
	if not _target_alive(target):return
	if u.team==0:
		# No player reward for somebody else's kill. Actual strike depletes
		# the registered demon's HP; player strikes still use Battle loot.
		if not bool(target.get_meta("invasion_actor",false)):return
		target.damage(float(u.power));human_hits+=1
		if not target.dead:target.trigger_anim("hit")
		battle.sound.cue("parry",target.position,-15.0)
	else:
		if target==game.hero:
			battle.hurt(float(u.power));player_hits+=1
		else:
			target.damage(float(u.power));demon_hits+=1
			if not target.dead:target.trigger_anim("hit")
			battle.sound.cue("sword",target.position,-15.0)

func _projectile(u:Dictionary,target:Node3D)->void:
	if arrows.size()>=4:return
	var p:=MeshInstance3D.new();p.mesh=arrow_mesh if u.role=="archer" else ember_mesh
	p.material_override=arrow_mat if u.role=="archer" else ember_mat
	p.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(p);p.position=u.actor.position+Vector3.UP*1.20
	arrows.append({"node":p,"shooter":u,"target":target,"life":2.0})
	battle.sound.cue("parry" if u.role=="archer" else "spell",p.position,-13.0)

func _update_arrows(dt:float)->void:
	for rec in arrows:
		rec.life=float(rec.life)-dt
		var target:Node3D=rec.target;var node:Node3D=rec.node
		if not is_instance_valid(node) or not _target_alive(target):rec.life=0.0
		else:
			var goal:=target.position+Vector3.UP*.83
			if not _line_clear(node.position,goal):rec.life=0.0
			else:
				var d:=goal-node.position
				if d.length()>.05:
					node.look_at(goal,Vector3.UP if absf(d.normalized().y)<.96 else Vector3.FORWARD)
					node.rotate_object_local(Vector3.RIGHT,PI*.5)
				node.position=node.position.move_toward(goal,dt*19.0)
				if node.position.distance_to(goal)<.36:_damage(rec.shooter,target);rec.life=0.0
		if float(rec.life)<=0.0 and is_instance_valid(node):node.queue_free()
	arrows=arrows.filter(func(rec):return float(rec.life)>0.0)

func _cleanup()->void:
	for rec in arrows:
		if is_instance_valid(rec.node):rec.node.queue_free()
	arrows.clear()
	for u in units:
		var a:Node3D=u.actor
		if not is_instance_valid(a):continue
		if u.team==1:battle.enemies.erase(a)
		a.queue_free()
	units.clear();queue.clear()
	if is_instance_valid(marker):marker.hide()
