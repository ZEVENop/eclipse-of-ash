extends Node3D
const Actor=preload("res://combat/actor.gd")
var enemies:Array[Node3D]=[]
var spawned_bosses:Dictionary={}
var shots:Array[Dictionary]=[]
var effects:Array[Dictionary]=[]
var coins:=0
var health:=100.0
var stamina:=100.0
var mana:=100.0
var max_mana:=100.0
var flasks:=3
var weapon_level:=0
var armor_level:=0
var skills_unlocked:=false
var skill_cd:Array[float]=[0.0,0.0,0.0]
const SKILL_MAX:Array[float]=[4.0,5.0,7.0]
var damage_labels:Array[Dictionary]=[]
var cool:=0.0
var guard:=false
var invulnerability:=0.0
var shake:=0.0
var hitstop:=0.0
var feedback:=""
var feedback_time:=0.0
var realm
var sound
var campaign
var hero:Node3D
var arc_timer:=0.0
var aim_direction:=Vector3.ZERO
func setup(w,s,c,h) -> void:
	realm=w
	sound=s
	campaign=c
	hero=h
	# Thornwick (z > -43) is a protected, enemy-free town.
	for z in [-81.0,-85.0,-89.0]:
		spawn("scout",realm.path_x(z)+1.0,z,38.0,0.75)
	for z in [-94.0,-99.0]:
		spawn("warrior",realm.path_x(z)-1.0,z,65.0,0.94)
	spawn("shaman",realm.path_x(-104)+1.0,-104,65,0.91)
	# Preserve the bridge Heliac miniboss at the edge of the valley.
	for z in [-116.0,-123.0]:
		spawn("undead",realm.path_x(z)+0.7,z,88.0,1.08)
	spawn("elite",realm.path_x(-136)-0.6,-136,122,1.28)
	spawn("necromancer",realm.path_x(-148),-148,126,1.15)
	# Witch Citadel has only flying witches / warlocks, not armored knights.
	for z in [-5952.0,-5970.0,-6010.0,-6040.0]:
		spawn("witch" if int(absf(z))%4==0 else "warlock",realm.path_x(z)+1.3,z,140,1.0)
func _spawn_boss_once(kind:String,z:float,hp:float,s:float,defeated:bool=false)->void:
	if defeated or spawned_bosses.has(kind):return
	spawned_bosses[kind]=true
	spawn(kind,realm.path_x(z),z,hp,s)

func sync_encounters()->void:
	if campaign.chill:return
	if campaign.tavernkeeper and campaign.riel and campaign.scouts>=3 and campaign.warriors>=2:
		_spawn_boss_once("fiend",-68,120,0.42,campaign.fiend)
	# Castle stays explorable at all times; bosses arrive only with the matching objective.
	if campaign.beacon and campaign.mission_step()>=4:
		_spawn_boss_once("warden",-183,190,1.8,campaign.warden)
		_spawn_boss_once("regent",-197,260,1.4,campaign.regent)
	if campaign.beacon:
		_spawn_boss_once("marrow",-1810,290,1.35)
		_spawn_boss_once("kaelen",-4130,330,1.4)
		_spawn_boss_once("vespera",-6080,360,1.5)

func spawn(kind:String,x:float,z:float,hp:float,s:float) -> void:
	var a:=Actor.new()
	add_child(a)
	var source:="res://assets/actors/enemy.glb"
	# External licensed GLBs can be dropped in at these explicit paths.
	var variants:Dictionary={"scout":"goblin_scout","warrior":"goblin_warrior","shaman":"shaman","undead":"undead","elite":"guardian","necromancer":"necromancer","regent":"fallen_falcon","warden":"hollow_sage","witch":"witch","warlock":"warlock","marrow":"necromancer","kaelen":"guardian","vespera":"witch"}
	var candidate:="res://assets/actors/"+str(variants.get(kind,"enemy"))+".glb"
	if ResourceLoader.exists(candidate):source=candidate
	if kind=="fiend":source="res://assets/cosmic/hybrid.glb"
	elif kind in ["warden","shaman","necromancer"] and source.ends_with("enemy.glb"):source="res://assets/actors/wizard.glb"
	var y:float=realm.road_y(z)+(2.45 if kind in ["fiend","witch","warlock","vespera"] else 0.0)
	a.configure(source,kind,hp,Vector3(x,y,z),s)
	a.cooldown=1.5
	var level:int={"scout":1,"warrior":2,"shaman":2,"undead":3,"elite":4,"necromancer":4,"fiend":5,"warden":5,"regent":5,"witch":5,"warlock":5,"marrow":5,"kaelen":5,"vespera":5}.get(kind,1)
	a.set_meta("level",level)
	var tag:=Label3D.new()
	tag.text="Lv.%d · %s" % [level,{"scout":"Goblin Scout","warrior":"Goblin Warrior","shaman":"Shaman","undead":"Dark Undead","elite":"Elite Guardian","necromancer":"Necromancer","fiend":"Umbral Heliac","warden":"Hollow Sage","regent":"Fallen Falcon","witch":"Flying Witch","warlock":"Flying Warlock","marrow":"Marrow, Plague Weaver","kaelen":"Kaelen, Mirror Mask","vespera":"Vespera, Rift Mistress"}.get(kind,kind)]
	tag.position.y=2.25*s if kind!="fiend" else 1.6
	tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	tag.pixel_size=0.004
	tag.font_size=38
	tag.modulate=Color(1,0.82,0.45)
	tag.outline_size=8
	tag.no_depth_test=false
	a.add_child(tag)
	enemies.append(a)
	if kind=="fiend" and a.visual:realm.animate_flame(a.visual)
func flash(p:Vector3,color:Color,s:float=0.2) -> void:
	var glow:=MeshInstance3D.new()
	var geom:=SphereMesh.new()
	geom.radius=s
	geom.height=s*2.0
	geom.radial_segments=8
	geom.rings=4
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=color
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled=true
	mat.emission=color
	glow.mesh=geom
	glow.material_override=mat
	add_child(glow)
	glow.position=p
	effects.append({"node":glow,"time":0.22,"size":s})
func launch(p:Vector3,d:Vector3,friendly:bool,power:float,kind:String) -> void:
	var ball:=MeshInstance3D.new()
	var m:=SphereMesh.new()
	m.radius=0.22 if kind!="bolt" else 0.08
	m.height=m.radius*2
	m.radial_segments=8
	m.rings=6
	if kind=="slash":
		var surf:=SurfaceTool.new()
		surf.begin(Mesh.PRIMITIVE_TRIANGLES)
		for idx in range(14):
			var a:float=-0.95+float(idx)/14.0*1.9
			var b:float=-0.95+float(idx+1)/14.0*1.9
			var va:=Vector3(sin(a)*0.92,0,-cos(a)*0.92)
			var vb:=Vector3(sin(b)*0.92,0,-cos(b)*0.92)
			var vc:=Vector3(sin(a)*1.12,0.02,-cos(a)*1.12)
			var vd:=Vector3(sin(b)*1.12,0.02,-cos(b)*1.12)
			for v in [va,vb,vc,vc,vb,vd]:surf.add_vertex(v)
		surf.generate_normals()
		ball.mesh=surf.commit()
	else:ball.mesh=m
	var material:=StandardMaterial3D.new()
	material.albedo_color=Color(0.12,1.0,0.58) if kind=="shadow_spell" else (Color(0.78,0.33,1.0) if kind in ["rune","slash"] else (Color(1.0,0.37,0.04) if not friendly else Color(0.45,0.86,1.0)))
	material.emission_enabled=true
	material.emission=material.albedo_color
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	ball.material_override=material
	add_child(ball)
	ball.position=p
	if kind=="slash":ball.rotation.y=atan2(-d.x,-d.z)
	shots.append({"node":ball,"velocity":d.normalized()*(8.0 if not friendly else 18.0),"friendly":friendly,"life":6.0,"damage":power,"kind":kind})
func hurt(n:float) -> void:
	if invulnerability>0 or campaign.chill or hero.position.z>-43.0:return
	health=maxf(0,health-n*(0.2 if guard else 1.0)*pow(0.92,armor_level))
	sound.cue("parry" if guard else "heartbeat",hero.position)
	shake=0.4
	feedback="Guarded" if guard else "Hit"
	feedback_time=0.65
	invulnerability=0.24
func damage_enemy(a:Node3D,n:float) -> void:
	if a.dead or campaign.chill:return
	n*=1.0+weapon_level*0.12
	_damage_number(a.position+Vector3.UP*1.8,n)
	flash(a.position+Vector3.UP*1.0,Color(1.0,0.55,0.22),0.16)
	for i in range(4):
		var angle:=i*TAU/4.0+randf()*0.2
		flash(a.position+Vector3(cos(angle)*0.48,1.05+i*.07,sin(angle)*0.48),Color(1,0.76,0.22),0.045)
	shake=0.22
	hitstop=0.045
	if a.damage(n):
		coins+=60 if int(a.get_meta("level",1))==5 else 10*int(a.get_meta("level",1))
		campaign.defeat(a.kind)
		sound.cue("coin",a.position)
		feedback="Ash reclaimed · Level %s" % a.get_meta("level",1)
		feedback_time=1.0
func nearest(max_distance:float=20.0) -> Node3D:
	if campaign.chill:return null
	var picked:Node3D
	var md:=max_distance
	for a in enemies:
		if a.dead:continue
		var d:float=hero.position.distance_to(a.position)
		if d<md:
			picked=a
			md=d
	return picked
func strike(action:String) -> void:
	if cool>0 or campaign.chill or health<=0 or hero.position.z>-43.0:return
	var p:Vector3=hero.position+Vector3.UP*0.98
	var facing:Vector3=-hero.transform.basis.z
	var cost:float=16 if action=="strike" else (32 if action=="heavy" else (7 if action=="bolt" else 28))
	if stamina<cost:return
	stamina-=cost
	hero.sword_sheathed=false
	if action=="strike" or action=="heavy":
		cool=0.95 if action=="heavy" else 0.55
		hero.attack=1.0
		hero.trigger_anim("heavy" if action=="heavy" else "attack")
		arc_timer=0.23
		sound.cue("sword",p)
		for a in enemies:
			if a.dead:continue
			var delta:Vector3=a.position-hero.position
			var flat:=Vector3(delta.x,0,delta.z)
			if flat.length()<3.3 and (flat.normalized().dot(facing)>-0.2 or flat.length()<1.4):
				damage_enemy(a,68 if action=="heavy" else 38)
		parry()
	else:
		cool=0.3 if action=="bolt" else 1.2
		var e:=nearest(18)
		var d:=facing
		if aim_direction.length()>0.1:
			d=aim_direction.normalized()
			aim_direction=Vector3.ZERO
		elif e:d=(e.position+Vector3.UP*(0.0 if e.kind=="fiend" else 1.0)-p).normalized()
		launch(p+d*0.8,d,true,22 if action=="bolt" else 80,action)
		sound.cue("parry" if action=="bolt" else "cannon",p)
		flash(p+d*0.8,Color(1,0.56,0.14),0.28 if action=="cannon" else 0.1)

func parry() -> bool:
	if campaign.chill or hero.position.z>-43.0: return false
	var p:=hero.position+Vector3.UP*1.05
	var facing:Vector3=-hero.transform.basis.z
	var returned:=false
	for shot in shots:
		var n:Node3D=shot.node
		if not shot.friendly and n.position.distance_to(p)<3.6:
			shot.friendly=true
			shot.kind="reflected"
			shot.damage=85
			var f:=nearest(30.0)
			for foe in enemies:
				if foe.kind=="fiend" and not foe.dead and foe.position.distance_to(n.position)<30:
					f=foe
					break
			var direction:=facing
			if f:direction=(f.position+Vector3.UP*(0.1 if f.kind=="fiend" else 0.9)-n.position).normalized()
			shot.velocity=direction*19
			sound.cue("parry",n.position,3)
			feedback="FIREBALL DEFLECTED"
			feedback_time=1.0
			hitstop=0.05
			shake=0.25
			flash(n.position,Color(1,0.8,0.3),0.45)
			returned=true
	return returned

func update(dt:float) -> void:
	sync_encounters()
	cool=maxf(0,cool-dt)
	arc_timer=maxf(0,arc_timer-dt)
	stamina=minf(100,stamina+18*dt)
	mana=minf(max_mana,mana+4.5*dt)
	for i in range(3):skill_cd[i]=maxf(0,skill_cd[i]-dt)
	for item in damage_labels:
		item.life-=dt
		item.node.position.y+=dt*0.75
		item.node.modulate.a=clampf(item.life/0.45,0,1)
		if item.life<=0:item.node.queue_free()
	damage_labels=damage_labels.filter(func(d):return d.life>0)
	shake=maxf(0,shake-dt*1.7)
	hitstop=maxf(0,hitstop-dt)
	feedback_time=maxf(0,feedback_time-dt)
	invulnerability=maxf(0,invulnerability-dt)
	if guard:parry()
	for a in enemies:
		if a.dead:continue
		if campaign.chill:
			a.visible=false
			continue
		var dist:float=a.position.distance_to(hero.position)
		if dist>32:
			a.visible=false
			continue
		a.visible=true
		a.cooldown-=dt
		if a.kind in ["fiend","witch","warlock","vespera"]:
			a.position.y=a.base_y+sin(Time.get_ticks_msec()*0.0017)*0.5
			a.rotation.y=atan2(hero.position.x-a.position.x,hero.position.z-a.position.z)
			if a.visual:
				var blink:float=1.0-0.95*pow(maxf(0.0,sin(Time.get_ticks_msec()*0.0007)),40)
				for en in ["EyeLeft","EyeRight"]:
					var eye=a.visual.find_child(en,true,false)
					if eye is Node3D:eye.scale.y=blink
			if dist<23 and a.cooldown<0 and not campaign.chill:
				a.cooldown=2.8
				var p:Vector3=a.position
				launch(p,(hero.position+Vector3.UP*1.1-p),false,20,"fire" if a.kind=="fiend" else "shadow_spell")
			continue
		var delta:Vector3=hero.position-a.position
		delta.y=0
		var moving:=false
		if a.kind in ["shaman","necromancer","marrow"] and dist<15.0:
			if a.cooldown<0.55 and a.cooldown>0.0:
				flash(a.position+Vector3.UP*1.35,Color(0.1,1,0.55),0.07)
			if a.cooldown<=0:
				a.cooldown=3.1
				a.trigger_anim("spell")
				var start:Vector3=a.position+Vector3.UP*1.25
				launch(start,hero.position+Vector3.UP*1.0-start,false,18,"shadow_spell")
				sound.cue("spell",start,-5)
			a.rotation.y=atan2(-delta.x,-delta.z)
			a.anim(dt,false)
			continue
		if dist<12 and dist>1.55 and a.poise<=0 and hero.position.z<-43.0:
			var direction:=delta.normalized()
			var proposed:Vector3=a.position+direction*dt*(1.65 if a.kind=="scout" else 1.3)
			if proposed.z < -43.0 and absf(proposed.z-a.home.z)<10.0 and realm.legal_position(proposed):a.position=proposed
			a.position.y=realm.height_at(a.position.x,a.position.z)
			a.rotation.y=atan2(-direction.x,-direction.z)
			moving=true
		if dist<2.15 and a.cooldown<=0 and not campaign.chill:
			a.attack=1.0
			a.cooldown=1.05 if a.kind=="scout" else 0.75
			hurt(7+int(a.get_meta("level",1))*3)
		a.anim(dt,moving,1.0,false,1.65 if moving else 0.0)
	for shot in shots:
		var n:Node3D=shot.node
		n.position+=shot.velocity*dt
		shot.life-=dt
		if shot.friendly:
			for a in enemies:
				if a.dead:continue
				var p:Vector3=a.position+Vector3.UP*(0.0 if a.kind in ["fiend","witch","warlock","vespera"] else 1.0)
				if n.position.distance_to(p)<1.45:
					damage_enemy(a,shot.damage)
					shot.life=0.0
					break
		elif campaign.chill or n.position.z>-43.0:
			shot.life=0.0
		elif n.position.distance_to(hero.position+Vector3.UP*1.0)<1.1:
			hurt(shot.damage)
			shot.life=0.0
		if n.position.y<realm.road_y(n.position.z)-0.15:shot.life=0.0
		if shot.life<=0:
			if shot.kind=="reflected" or shot.kind=="cannon":
				for a in enemies:
					if not a.dead and a.position.distance_to(n.position)<2.8:damage_enemy(a,22)
			flash(n.position,Color(1,0.32,0.06),0.3)
			sound.cue("cannon",n.position,-14.0)
			n.queue_free()
	shots=shots.filter(func(s):return s.life>0.0)
	for fx in effects:
		fx.time-=dt
		fx.node.scale=Vector3.ONE*(1.0+(0.22-fx.time)*3.0)
		if fx.time<=0:fx.node.queue_free()
	effects=effects.filter(func(f):return f.time>0.0)

func _damage_number(p:Vector3,value:float)->void:
	var l:=Label3D.new()
	l.text=str(roundi(value))
	l.font_size=46
	l.outline_size=8
	l.pixel_size=0.0038
	l.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate=Color(1,0.79,0.27)
	add_child(l)
	l.position=p
	damage_labels.append({"node":l,"life":0.8})

func heal_flask()->bool:
	if flasks<=0 or health>=100:return false
	flasks-=1
	health=minf(100,health+45)
	sound.cue("coin",hero.position,-8)
	return true

func skill(index:int)->bool:
	if index<0 or index>2 or not skills_unlocked or skill_cd[index]>0:return false
	var costs:=[22.0,25.0,32.0]
	if mana<costs[index]:return false
	mana-=costs[index]
	skill_cd[index]=SKILL_MAX[index]
	var pos:Vector3=hero.position+Vector3.UP*0.9
	var facing:Vector3=-hero.transform.basis.z
	hero.trigger_anim("spell")
	sound.cue("spell",pos)
	match index:
		0:
			# Three simultaneous energy orbs in a broad crescent, visible violet arcs.
			for a in [-0.34,0.0,0.34]:
				launch(pos+facing*0.8,facing.rotated(Vector3.UP,a),true,46,"slash")
			arc_timer=0.55
		1:
			invulnerability=0.75
			hitstop=0.05
			flash(pos,Color(0.27,0.12,0.6),0.24)
		2:
			for enemy in enemies:
				if enemy.dead:continue
				var delta:Vector3=enemy.position-hero.position
				if delta.length()<5.0 and not campaign.chill:
					damage_enemy(enemy,58)
					var drive:Vector3=enemy.position+delta.normalized()*1.8
					if realm.legal_position(drive):enemy.position=drive
			_ring(pos-Vector3.UP*0.68,Color(0.15,1,0.55))
			hitstop=0.05
	return true

func _ring(pos:Vector3,col:Color)->void:
	var m:=MeshInstance3D.new()
	var g:=TorusMesh.new()
	g.inner_radius=0.8
	g.outer_radius=1.0
	g.rings=24
	g.ring_segments=6
	m.mesh=g
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=col
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled=true
	mat.emission=col
	m.material_override=mat
	add_child(m)
	m.position=pos
	effects.append({"node":m,"time":0.22,"size":1})
