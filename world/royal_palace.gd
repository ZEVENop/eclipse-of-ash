extends "res://world/fortress_builder.gd"
const Presentation=preload("res://world/npc_presentation_v22.gd")
const Actor=preload("res://combat/actor.gd")
const RoyalHorseArt=preload("res://world/royal_cavalry_art.gd")
const RoyalArchery=preload("res://world/royal_archery_drill.gd")
const RoyalHall=preload("res://world/royal_hall_art.gd")
const CENTER:=Vector2(-2910,-60)
const ROAD:=Vector2(-2935,-60)
var npcs:Array[Node3D]=[]
var built:=false
var trainees:Array[Dictionary]=[]
var cavalry:Array[Dictionary]=[]
var training_ready:=false
var training_visible:=false
var training_spawn_clock:=0.0
var training_clock:=0.0
var training_strikes:=0
var archery_drill_shots:=0
var defense_strikes:=0
var defense_scan_clock:=0.0
var threats:Array[Node3D]=[]
var cavalry_saddle:Animation
var formation:MultiMeshInstance3D
var raid_wait:=32.0
var raid_done:=false
const FOOT_MODELS:=["royal_sentinel","royal_captain","royal_pikeman","royal_sentinel","royal_archer","royal_pikeman","royal_captain","royal_sentinel"]

func build(owner:Node3D)->void:
	if built:return
	built=true
	initialize(owner,CENTER,ROAD,true)
	RoyalHall.setup(self)
	RoyalHall.paving(self,0,0,36,45)
	gate(18.0,1.12)
	for s in [-1.0,1.0]:
		curtain(Vector2(s*6.5,18),Vector2(s*19,18))
		curtain(Vector2(s*19,18),Vector2(s*19,-20))
		tower(s*19,18,1.1)
		tower(s*19,-20,1.18)
	curtain(Vector2(-19,-20),Vector2(19,-20))
	# Interior actual hall: separate central royal gate with open lancet,
	# nave walls and exterior pitched metal roof. Floor is terrain-supported.
	gate(5.0,1.02)
	title_sign("ROYAL PALACE",Vector3(0,9.5,19.35))
	title_sign("HALL OF THE CROWN",Vector3(0,8.7,6.5))
	for s in [-1.0,1.0]:
		box(Vector3(s*8.0,4.1,-6),Vector3(.9,8.2,22),"wall",true)
		for zz in [-14.5,-8.5,-2.5,3]:
			RoyalHall.window(self,s,zz)
		for zz in [-13,-6,1]:
			cylinder(Vector3(s*5.5,.18,zz),.7,.82,.36,"trim")
			cylinder(Vector3(s*5.5,3.3,zz),.44,.50,6.1,"wall",12)
			cylinder(Vector3(s*5.5,6.35,zz),.76,.52,.35,"trim")
			collider(Vector3(s*5.5,3.3,zz),Vector3(1.05,6.6,1.05))
			lamp(Vector3(s*6.7,0,zz+1.9),true)
			if s<0.:RoyalHall.rib(self,zz)
		RoyalHall.banner(self,Vector3(s*7.4,5.1,-12),2.1,3.2,true)
		box(Vector3(s*7.32,6.7,-12),Vector3(.18,.16,2.4),"gold")
		box(Vector3(s*4.5,0.07,-6),Vector3(.12,.025,20),"gold")
		box(Vector3(s*5.0,4.5,11.5),Vector3(.12,3.6,2.0),"cloth",false,Vector3(0,PI*.5,0))
	box(Vector3(0,4.1,-17),Vector3(16.0,8.2,.85),"wall",true)
	box(Vector3(0,8.5,-6),Vector3(16.7,.55,22.5),"roof",true)
	for s in [-1.0,1.0]:
		box(Vector3(s*4.1,10.0,-6),Vector3(9.25,.4,22.8),"roof",false,Vector3(0,0,-s*.36))
		tower(s*10.1,-16.2,.92)
		# Crown towers rise far above the playable hall, without blocking it.
		cylinder(Vector3(s*4.2,15.0,-9.0),1.45,1.80,8.7,"wall",12)
		cylinder(Vector3(s*4.2,24.5,-9.0),.025,1.8,10.5,"roof",12)
		box(Vector3(s*4.2,15.5,-7.40),Vector3(.64,3.1,.1),"glass")
	RoyalHall.carpet(self)
	RoyalHall.seal(self,-10.5,3.1)
	# Actual throne, but king stands just ahead for reachable dialogue.
	RoyalHall.throne(self)
	for s in [-1.0,1.0]:
		lamp(Vector3(s*3.2,0,-14.5),true)
		lamp(Vector3(s*4.1,0,13),true)
		RoyalHall.banner(self,Vector3(s*2.7,5.5,-16.48),1.,3.1,false)
	_build_training_grounds()
	_build_formation()
	finish()
	# Micro detail receives shadows but does not cast separate shadow
	# submissions. Substantial timber, dummy padding and all old masonry
	# retain their existing physical silhouettes and shadow casting.
	for obj in complex_root.get_children():
		if not obj is MeshInstance3D or not obj.mesh:continue
		var material:Material=obj.mesh.surface_get_material(0)
		if material in [mats.training_earth,mats.training_rope,mats.training_banner,mats.training_target]:
			obj.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_npc("King Aurelian","royal_king",king_point(),0,1.03)
	var guard_index:=0
	for p in guard_points():
		guard_index+=1
		var titles:=["Royal Sentinel","Royal Archer","Royal Pikeman","Royal Captain"]
		var models:=["royal_sentinel","royal_archer","royal_pikeman","royal_captain"]
		_npc(titles[guard_index-1],models[guard_index-1],p,0,.98)

func king_point()->Vector3:return grounded(0,-13.0)
func guard_points()->Array[Vector3]:
	return [grounded(-4.65,22.5),grounded(4.65,22.5),grounded(-3.95,1.0),grounded(3.95,1.0)]
func walk_route()->Array[Vector3]:
	return [grounded(0,25.0),grounded(0,21.0),grounded(0,18.0),grounded(0,11.0),grounded(0,5.0),grounded(0,-4.0),grounded(0,-11.4)]
func safe_zone(p:Vector3)->bool:
	var q:Vector3=(p-anchor).rotated(Vector3.UP,-facing)
	return absf(q.x)<19 and q.z>-20 and q.z<24 and absf(q.y)<10
func map_pins()->Array:
	# Route destination is the physical approaches to the royal gates, not a
	# roof or the center of a walled building.
	var gate_approach:=grounded(0,25.0)
	var yard:=grounded(-13.0,29.0)
	return [{"name":"Royal Palace · King Aurelian","x":gate_approach.x,"z":gate_approach.z,"poi":"royal"},{"name":"Royal Army Training Grounds","x":yard.x,"z":yard.z,"poi":"royal"}]
func interact(p:Vector3)->String:
	if p.distance_to(king_point())<3.0:return "KING AURELIAN: Welcome, Struggler. You may rest within these walls. Protect our three cities from the Eclipse."
	for g in guard_points():
		if p.distance_to(g)<2.4:return "ROYAL GUARD: The crown's peace holds here. The gates are open."
	for record in trainees:
		if is_instance_valid(record.actor) and p.distance_to(record.actor.position)<2.6:return "ROYAL RECRUIT: We drill every day, but steel is for the monsters beyond these walls."
	return ""

func _npc(title:String,path:String,p:Vector3,yaw:float,s:float)->void:
	var actor:=Actor.new();add_child(actor)
	var role:String="aurelian" if path=="royal_king" else ""
	actor.configure(Presentation.model(role) if not role.is_empty() else "res://assets/actors/"+path+".glb","royal",100,p,s)
	if not role.is_empty():Presentation.configure(actor,role,s)
	else:actor.set_meta("npc_portrait_height",1.88*s)
	actor.rotation.y=facing+PI+yaw
	Presentation.make_label(actor,title,float(actor.get_meta("npc_portrait_height",1.9)),Color(.96,.81,.47))
	npcs.append(actor)

func _process(dt:float)->void:
	super._process(dt)
	var c:=get_viewport().get_camera_3d()
	var game:=get_parent()
	var survival:Variant=game.get("survival") if game.has_method("start_game") else null
	var campaign:Variant=game.get("campaign") if game.has_method("start_game") else null
	var survival_active:bool=(is_instance_valid(survival) and bool(survival.active)) or (campaign!=null and bool(campaign.survival))
	if is_instance_valid(formation):formation.visible=not survival_active and is_instance_valid(c) and c.global_position.distance_squared_to(anchor)<65.0*65.0
	var nearest_actor:Node3D
	var near_distance:float=4.6
	var viewer:Vector3=game.hero.position if game.has_method("start_game") and is_instance_valid(game.hero) else Vector3.INF
	for n in npcs:
		var d:float=n.global_position.distance_to(viewer)
		if d<near_distance:near_distance=d;nearest_actor=n
	for n in npcs:
		n.visible=not survival_active and is_instance_valid(c) and n.global_position.distance_squared_to(c.global_position)<90.0*90.0
		if n.rig and is_instance_valid(n.rig.player):n.rig.player.active=n.visible
		if n.visible:Presentation.idle(n,dt)
		Presentation.label_update(n,viewer,n==nearest_actor and not survival_active and (not game.has_method("start_game") or not game.ui.overlay_open()))
	if survival_active or not is_instance_valid(c) or c.global_position.distance_to(anchor)>110.0:
		if training_visible:_set_training_visible(false)
		return
	if not training_visible:_set_training_visible(true)
	training_spawn_clock+=dt
	if not training_ready and training_spawn_clock>.14:
		training_spawn_clock=0.0;_spawn_training_member()
	training_clock+=dt
	var battle:Node3D=game.get("battle") if game.has_method("start_game") else null
	defense_scan_clock+=dt
	if defense_scan_clock>=.35:
		defense_scan_clock=0.0;_scan_threats(battle)
	if training_ready and not raid_done and is_instance_valid(battle) and not battle.campaign.chill and not battle._safe(battle.hero.position) and battle.hero.position.distance_to(anchor)<42.0:
		raid_wait-=dt
		if raid_wait<=0.0:
			raid_done=true
			for side in [-1.0,1.0]:
				var raid_point:=grounded(side*11.5,29.0)
				if realm.legal_position(raid_point):battle.spawn_at("scout",raid_point,52.0,.95)
	for i in range(trainees.size()):_update_trainee(trainees[i],i,dt,c.global_position)
	for i in range(cavalry.size()):_update_cavalry(cavalry[i],i,dt,c.global_position)

# Decorative training ground art uses the same physical locations and
# collision volumes as the original. All small props share the existing
# fortress material batches and never add lights or extra animated actors.
func _training_earth_paving(x:float,z:float,width:float,length:float)->void:
	# The original yard paving was back-facing from the camera. Keep the
	# exact terrain-following grid, correct the winding, and use compacted
	# earth from the existing licensed terrain collection.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(mats.training_earth)
	var nx:=ceili(width);var nz:=ceili(length)
	for i in range(nx):
		for j in range(nz):
			var x0:=x-width*.5+width*float(i)/nx;var x1:=x-width*.5+width*float(i+1)/nx
			var z0:=z-length*.5+length*float(j)/nz;var z1:=z-length*.5+length*float(j+1)/nz
			for v in [Vector2(x0,z0),Vector2(x1,z0),Vector2(x1,z1),Vector2(x0,z0),Vector2(x1,z1),Vector2(x0,z1)]:
				var world:=grounded(v.x,v.y)
				st.set_uv(v*.26);st.add_vertex(Vector3(v.x,world.y-anchor.y+.045,v.y))
	st.generate_normals();st.index()
	var m:=MeshInstance3D.new();m.name="CompactedTrainingEarth";m.mesh=st.commit();complex_root.add_child(m)

func _training_post(p:Vector3,dim:Vector3)->void:
	box(p,dim,"training_wood",true)
	var cap:=CylinderMesh.new();cap.radial_segments=4;cap.rings=1
	cap.bottom_radius=dim.x*.70;cap.top_radius=dim.x*.46;cap.height=.085
	_append(cap,"training_wood",Transform3D(Basis(Vector3.UP,PI*.25),p+Vector3.UP*(dim.y*.5+.042)))

func _training_lathe(p:Vector3,profile:Array[Vector2],mat:String,seg:int=14)->void:
	# Bent, tapering cloth-pad shape with actual rounded side normals.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(profile.size()-1):
		var a:Vector2=profile[i];var b:Vector2=profile[i+1]
		for j in range(seg):
			var u:=float(j)/float(seg);var v:=float(j+1)/float(seg)
			var vs:Array[Vector3]=[Vector3(cos(u*TAU)*a.x,a.y,sin(u*TAU)*a.x),Vector3(cos(v*TAU)*a.x,a.y,sin(v*TAU)*a.x),Vector3(cos(v*TAU)*b.x,b.y,sin(v*TAU)*b.x),Vector3(cos(u*TAU)*b.x,b.y,sin(u*TAU)*b.x)]
			for k in [0,1,2,0,2,3]:
				st.set_uv(Vector2(u if k==0 or k==3 else v,vs[k].y*.92));st.add_vertex(vs[k])
	st.set_smooth_group(0);st.generate_normals();st.index()
	_append(st.commit(),mat,Transform3D(Basis.IDENTITY,p))

func _training_rope_band(p:Vector3,r:float)->void:
	var rope:=TorusMesh.new();rope.inner_radius=r-.020;rope.outer_radius=r+.012;rope.rings=12;rope.ring_segments=4
	_append(rope,"training_rope",Transform3D(Basis.IDENTITY,p))

func _training_dummy(x:float,z:float)->void:
	var p:=Vector3(x,grounded(x,z).y-anchor.y,z)
	# Original dummy and post at the exact existing position and height.
	# Human-sized stuffed torso tapers at waist/shoulders with wrapped
	# straw sleeves, an oval head and two visible binding cords.
	cylinder(p+Vector3.UP*.97,.09,.13,1.94,"training_wood",10)
	_training_lathe(p,[Vector2(.001,.99),Vector2(.18,.99),Vector2(.25,1.055),Vector2(.265,1.18),Vector2(.32,1.38),Vector2(.315,1.52),Vector2(.23,1.62),Vector2(.12,1.66),Vector2(.001,1.66)],"training_sand",12)
	_training_lathe(p,[Vector2(.001,1.64),Vector2(.115,1.64),Vector2(.17,1.71),Vector2(.183,1.80),Vector2(.163,1.91),Vector2(.09,1.985),Vector2(.001,1.985)],"training_sand",10)
	for side in [-1.,1.]:
		var sleeve:=CylinderMesh.new();sleeve.height=.25;sleeve.top_radius=.112;sleeve.bottom_radius=.135;sleeve.radial_segments=10;sleeve.rings=1
		_append(sleeve,"training_sand",Transform3D(Basis(Vector3.BACK,side*PI*.44),p+Vector3(side*.31,1.43,0.)))
	_training_rope_band(p+Vector3.UP*1.12,.253)
	_training_rope_band(p+Vector3.UP*1.54,.296)
	_training_rope_band(p+Vector3.UP*1.68,.143)

func _training_banner(p:Vector3)->void:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(5):
		for j in range(4):
			for v in [Vector2(i,j),Vector2(i+1,j),Vector2(i+1,j+1),Vector2(i,j),Vector2(i+1,j+1),Vector2(i,j+1)]:
				var u:float=float(v.x)/5.;var h:float=float(v.y)/4.
				var point:=Vector3((u-.5)*.81,(h-.5)*1.35+.12*(1.-h)*sin(u*PI),sin(u*TAU*1.5+h*.55)*.045)
				st.set_uv(Vector2(u,1.-h));st.add_vertex(point)
	st.generate_normals();st.index()
	_append(st.commit(),"training_banner",Transform3D(Basis.IDENTITY,p))

func _practice_gear(p:Vector3,rot:Vector3,spear:bool=false)->void:
	# Decorative wood practice implements, not three anonymous gold bars.
	# Both silhouettes keep the original rack position and footprint.
	var t:=Transform3D(Basis.from_euler(rot),p)
	var blade:=CylinderMesh.new()
	blade.radial_segments=4;blade.rings=1
	if spear:
		blade.top_radius=.028;blade.bottom_radius=.032;blade.height=1.18
		_append(blade,"training_wood",t*Transform3D(Basis.IDENTITY,Vector3(0,-.025,0)))
		var tip:=SphereMesh.new();tip.radial_segments=8;tip.rings=4;tip.radius=.045;tip.height=.15
		_append(tip,"training_rope",t*Transform3D(Basis.IDENTITY,Vector3(0,.58,0)))
	else:
		blade.top_radius=.012;blade.bottom_radius=.074;blade.height=.79
		_append(blade,"training_wood",t*Transform3D(Basis.from_scale(Vector3(1.,1.,.36)),Vector3(0,.205,0)))
		var guard_mesh:=BoxMesh.new();guard_mesh.size=Vector3(.31,.05,.055)
		_append(guard_mesh,"training_wood",t*Transform3D(Basis.IDENTITY,Vector3(0,-.20,0)))
		var handle:=CylinderMesh.new();handle.top_radius=.035;handle.bottom_radius=.037;handle.radial_segments=8;handle.rings=1;handle.height=.32
		_append(handle,"training_rope",t*Transform3D(Basis.IDENTITY,Vector3(0,-.385,0)))
		var pommel:=SphereMesh.new();pommel.radius=.045;pommel.height=.08;pommel.radial_segments=8;pommel.rings=4
		_append(pommel,"training_wood",t*Transform3D(Basis.IDENTITY,Vector3(0,-.58,0)))

func _archery_target(x:float,z:float)->void:
	var p:=Vector3(x,grounded(x,z).y-anchor.y,z)
	# One actual straw-bale practice target on a braced timber stand;
	# unobtrusive at rear of infantry yard, not in an entrance or drill lane.
	for side in [-1.,1.]:
		beam(p+Vector3(side*.55,0.,.35),p+Vector3(side*.40,1.75,0.),.105,.105,"training_wood")
		beam(p+Vector3(side*.55,0.,-.27),p+Vector3(side*.40,1.0,0.),.09,.09,"training_wood")
	beam(p+Vector3(-.56,.82,0),p+Vector3(.56,.82,0),.085,.09,"training_wood")
	var disk:=CylinderMesh.new();disk.top_radius=.65;disk.bottom_radius=.65;disk.height=.17;disk.radial_segments=20;disk.rings=1
	_append(disk,"training_sand",Transform3D(Basis(Vector3.RIGHT,PI*.5),p+Vector3.UP*1.36))
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(20):
		var a:=TAU*float(i)/20.;var b:=TAU*float(i+1)/20.
		for v in [Vector2.ZERO,Vector2(cos(a),sin(a)),Vector2(cos(b),sin(b))]:
			st.set_normal(Vector3(0,0,-1));st.set_uv(Vector2(.5+.5*v.x,.5-.5*v.y));st.add_vertex(Vector3(v.x*.645,v.y*.645,0))
	st.index()
	_append(st.commit(),"training_target",Transform3D(Basis.IDENTITY,p+Vector3(0,1.36,-.088)))

func _build_training_grounds()->void:
	_material("training_wood","res://assets/pbr/wood_planks_dirt_diff.jpg",Color(.72,.65,.57))
	mats.training_wood.uv1_scale=Vector3.ONE*1.0
	_material("training_earth","res://assets/pbr/forest_ground_04_diff.jpg",Color(.58,.53,.46))
	# Reuse original local PBR detail only on the same high/native-medium
	# profiles already used by the realm; mobile low/medium stays albedo.
	for key in ["training_earth","training_wood"]:
		var mat:StandardMaterial3D=mats[key]
		var path:String="forest_ground_04" if key=="training_earth" else "wood_planks_dirt"
		mat.normal_texture=load("res://assets/pbr/"+path+"_nor_gl.jpg")
		mat.normal_scale=.36 if key=="training_earth" else .28
		mat.normal_enabled=realm.quality=="high" or (realm.quality=="medium" and not realm.mobile_scene)
		realm.surface_amendments["royal_"+key]=mat
	_material("training_sand","res://assets/world/royal_training_straw_v1.png",Color(.80,.74,.65));mats.training_sand.uv1_triplanar=false
	_material("training_rope","",Color(.25,.18,.10))
	_material("training_banner","res://assets/world/royal_training_straw_v1.png",Color(.32,.45,.75));mats.training_banner.uv1_triplanar=false;mats.training_banner.cull_mode=BaseMaterial3D.CULL_DISABLED
	_material("training_target","res://assets/world/royal_training_target_v1.png",Color(.80,.76,.69));mats.training_target.uv1_triplanar=false
	for side in [-1.0,1.0]:
		var cx:float=side*23.0
		_training_earth_paving(cx,29.0,18.0,12.0)
		for x in [cx-9.0,cx+9.0]:
			for z in [23.0,27.0,31.0,35.0]:_training_post(Vector3(x,.65,z),Vector3(.19,1.3,.19))
			for z in [25.0,33.0]:
				for height in [.45,.95]:box(Vector3(x,height,z),Vector3(.12,.12,4.0),"training_wood",true)
		for z in [23.0,35.0]:
			for x in [cx-6.0,cx-3.0,cx+3.0,cx+6.0]:_training_post(Vector3(x,.65,z),Vector3(.18,1.3,.18))
			for x in [cx-6.0,cx+6.0]:
				for height in [.45,.95]:box(Vector3(x,height,z),Vector3(6.0,.12,.13),"training_wood",true)
		for x in [cx-7.8,cx+7.8]:
			cylinder(Vector3(x,1.95,23.7),.07,.09,3.9,"training_wood",8)
			_training_banner(Vector3(x+.42,2.9,23.65))
			box(Vector3(x+.42,3.64,23.65),Vector3(.95,.07,.075),"gold")
		var armory_x:float=cx+side*5.0
		for roof_side in [-1.,1.]:
			box(Vector3(armory_x,2.46,34.+roof_side*.62),Vector3(3.6,.14,1.38),"roof",false,Vector3(roof_side*.24,0,0))
		box(Vector3(armory_x,2.62,34.),Vector3(3.67,.12,.15),"training_wood")
		for x in [armory_x-1.55,armory_x+1.55]:
			for z in [33.0,35.0]:
				box(Vector3(x,1.15,z),Vector3(.18,2.3,.18),"training_wood",true)
				beam(Vector3(x,1.86,z),Vector3(x-signf(x-armory_x)*.40,2.27,z),.095,.095,"training_wood")
		box(Vector3(armory_x,.54,34.0),Vector3(3.0,.13,.78),"training_wood")
		for i in range(3):
			var x:float=armory_x-1.0+float(i)
			_practice_gear(Vector3(x,1.25,34.0),Vector3(.10,0,-.15 if i!=1 else .10),i==1)
	for x in [-31.2,-14.8,30.8]:_training_dummy(x,32.7)
	_archery_target(-17.1,34.0)
	for side in [-1.0,1.0]:
		var sx:float=side*23.0
		box(Vector3(sx,1.80,35.15),Vector3(4.0,.55,.12),"training_wood")
		for dx in [-1.9,1.9]:box(Vector3(sx+dx,.95,35.15),Vector3(.12,1.9,.12),"training_wood",true)
		var label:=Label3D.new();label.text="INFANTRY DRILLS" if side<0 else "CAVALRY DRILLS"
		label.font_size=32;label.pixel_size=.0055;label.modulate=Color(.98,.81,.46);label.outline_size=3
		complex_root.add_child(label);label.position=Vector3(sx,1.82,35.23)

func _build_formation()->void:
	# One actual baked/decimated royal soldier in the guard pose, rendered
	# through twelve instances (no skeletons, AI, per-frame updates or shadows).
	var path:="res://assets/actors/royal_formation_lod.glb"
	if not ResourceLoader.exists(path):return
	var source:PackedScene=load(path)
	var model:=source.instantiate()
	var mesh_nodes:=model.find_children("*","MeshInstance3D",true,false)
	if model is MeshInstance3D:mesh_nodes.insert(0,model)
	if mesh_nodes.is_empty():model.free();return
	var source_mesh:=mesh_nodes[0] as MeshInstance3D
	var local:=source_mesh.transform;var up:=source_mesh.get_parent()
	while up is Node3D:
		local=up.transform*local
		if up==model:break
		up=up.get_parent()
	var mesh:Mesh=source_mesh.mesh
	formation=MultiMeshInstance3D.new();formation.name="RoyalGuardFormationLOD"
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.mesh=mesh;mm.instance_count=12
	formation.multimesh=mm;formation.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	complex_root.add_child(formation);formation.hide()
	var i:=0
	for side in [-1.0,1.0]:
		for row in range(2):
			for col in range(3):
				var x:float=side*(9.7+float(col)*1.55);var z:float=10.0+float(row)*3.25
				var y:float=grounded(x,z).y-anchor.y+.02
				mm.set_instance_transform(i,Transform3D(Basis(Vector3.UP,PI+side*.025),Vector3(x,y,z))*local)
				i+=1
	model.free()

func _spawn_training_member()->void:
	# Construct one rig at a time only when the Royal Palace is approaching.
	# No boot-time army and no far-world skeleton processing.
	if trainees.size()<FOOT_MODELS.size():
		var i:=trainees.size();var lane:=i/2
		var local_x:float=-28.0+float(lane%2)*10.0+(-.9 if i%2==0 else .9)
		var local_z:float=25.7+float(lane/2)*4.2
		# Dedicated clear practice lane aligned with the real board, ahead
		# of the remaining sparring pairs. Decorative arrows never cross them.
		if str(FOOT_MODELS[i])=="royal_archer":
			local_x=-17.1;local_z=30.7
		var at:=grounded(local_x,local_z)
		var n:=Actor.new();add_child(n);n.name="RoyalTrainee_%d"%i
		n.configure("res://assets/actors/"+str(FOOT_MODELS[i])+".glb","royal_training",100.0,at,.96)
		# Training weapons remain within this lane; no collision/damage on allies.
		for child in n.visual.find_children("*","GeometryInstance3D",true,false):child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var record:Dictionary={"actor":n,"home":at,"cool":0.4+float(i%2)*.9,"windup":-1.0,"target":null,"attacks":0}
		if str(FOOT_MODELS[i])=="royal_archer":
			var drill:=RoyalArchery.new()
			if drill.setup(n):record["archery"]=drill
		trainees.append(record)
	elif cavalry.size()<3:
		var i:=cavalry.size()
		var horse:=Actor.new();add_child(horse);horse.name="RoyalPatrolHorse_%d"%i
		var start:=grounded(23.0+float(i)*2.0,28.0)
		horse.configure("res://assets/actors/horse_rigged.glb","horse",100,start,.97)
		RoyalHorseArt.prepare(horse,i)
		var rider:=Actor.new();add_child(rider);rider.name="RoyalMountedSentinel_%d"%i
		var model:="royal_sentinel" if i%2==0 else "royal_captain"
		rider.configure("res://assets/actors/"+model+".glb","royal_cavalry",100,start+Vector3.UP*.78,.98)
		_install_cavalry_pose(rider)
		for obj in [rider,horse]:
			for child in obj.visual.find_children("*","GeometryInstance3D",true,false):child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cavalry.append({"horse":horse,"rider":rider,"phase":float(i)*TAU/3.0,"cool":0.0,"windup":-1.0,"target":null,"home":start})
	else:training_ready=true

func _install_cavalry_pose(rider:Node3D)->void:
	# The royal sentinel/captain and Aldric share the exact imported joint
	# hierarchy. Reuse only the existing authored mounted pose, not his model.
	if not is_instance_valid(cavalry_saddle):
		var packed:PackedScene=load("res://assets/actors/companion_aldric.glb")
		var donor:=packed.instantiate()
		var anims:=donor.find_children("*","AnimationPlayer",true,false)
		if not anims.is_empty():
			var player:AnimationPlayer=anims[0]
			for clip in player.get_animation_list():
				if str(clip).to_lower().contains("mounted_idle"):
					cavalry_saddle=player.get_animation(clip).duplicate(true);break
		donor.free()
	if is_instance_valid(cavalry_saddle) and rider.rig:
		var lib:=AnimationLibrary.new();lib.add_animation("saddle",cavalry_saddle)
		rider.rig.player.add_animation_library("royal_drill",lib)
		rider.rig.clips["mount"]=StringName("royal_drill/saddle")
		rider.rig._install_mounted_clips()
		rider.rig.play_state("mount",0.0,.12,true)

func _set_training_visible(on:bool)->void:
	training_visible=on
	for rec in trainees:
		_actor_visible(rec.actor,on)
		if not on and rec.has("archery"):rec.archery.cancel()
	for rec in cavalry:
		_actor_visible(rec.horse,on);_actor_visible(rec.rider,on)
func _actor_visible(a:Node3D,on:bool)->void:
	if a.visible!=on:a.visible=on
	if not on and a.rig and is_instance_valid(a.rig.player):a.rig.player.active=false

func _scan_threats(battle:Node3D)->void:
	threats.clear()
	if not is_instance_valid(battle) or battle.campaign.chill:return
	for e in battle.enemies:
		if is_instance_valid(e) and not e.dead and e.visible and e.position.distance_squared_to(anchor)<57.0*57.0:threats.append(e)

func _nearest_threat(at:Vector3,home:Vector3)->Node3D:
	var best:Node3D;var dist:=13.0
	for e in threats:
		if not is_instance_valid(e) or e.dead or e.position.distance_to(home)>16.0:continue
		var d:=at.distance_to(e.position)
		if d<dist:best=e;dist=d
	return best

func _update_trainee(rec:Dictionary,i:int,dt:float,viewer:Vector3)->void:
	var a:Node3D=rec.actor
	var ds:=a.position.distance_squared_to(viewer)
	_actor_visible(a,ds<85.0*85.0)
	if not a.visible:
		if rec.has("archery"):rec.archery.cancel()
		return
	# On LOW, far visible formations hold their last stance rather than running
	# every animation player on older mobile GPUs. Near drills remain animated.
	var animate:bool=ds<(33.0*33.0 if realm.quality=="low" else 55.0*55.0)
	if a.rig and is_instance_valid(a.rig.player):a.rig.player.active=animate
	if not animate:
		if rec.has("archery"):rec.archery.cancel()
		return
	var home:Vector3=rec.home
	var threat:=_nearest_threat(a.position,home)
	rec.cool=maxf(0.0,float(rec.cool)-dt)
	if float(rec.windup)>=0.0:
		rec.windup=float(rec.windup)-dt
		if float(rec.windup)<=0.0:
			var victim:Node3D=rec.target
			if is_instance_valid(victim) and not victim.dead and a.position.distance_to(victim.position)<2.9 and victim in threats:
				victim.damage(14.0);defense_strikes+=1
				if not victim.dead:victim.trigger_anim("hit")
			rec.windup=-1.0;rec.target=null
		return
	if is_instance_valid(threat):
		if rec.has("archery"):rec.archery.cancel()
		var delta:=threat.position-a.position;delta.y=0.0
		if delta.length()>.08:a.rotation.y=atan2(-delta.x,-delta.z)
		if delta.length()<2.35 and rec.cool<=0.0:
			a.trigger_anim("attack");rec.windup=.31;rec.target=threat;rec.cool=1.5
		elif delta.length()>2.0:
			var proposed:=a.position+delta.normalized()*dt*1.95
			proposed.y=realm.height_at(proposed.x,proposed.z)
			var ray:=PhysicsRayQueryParameters3D.create(a.position+Vector3.UP*.65,proposed+Vector3.UP*.65,1)
			if realm.legal_position(proposed) and get_world_3d().direct_space_state.intersect_ray(ray).is_empty():a.position=proposed;a.anim(dt,true,1.0,false,1.95)
		return
	if a.position.distance_to(home)>.25:
		if rec.has("archery"):rec.archery.cancel()
		var back:=home-a.position;back.y=0.0
		if back.length()>.06:a.rotation.y=atan2(-back.x,-back.z)
		a.position=a.position.move_toward(home,1.8*dt);a.anim(dt,true,1.0,false,1.8);return
	if rec.has("archery"):
		var target:Vector3=local_to_world(Vector3(-17.1,1.36,33.912))
		if rec.archery.tick(dt,target):
			rec.attacks=int(rec.attacks)+1;training_strikes+=1;archery_drill_shots+=1
		return
	var partner_index:=i+1 if i%2==0 else i-1
	if partner_index>=trainees.size():a.anim(dt,false);return
	var partner:Node3D=trainees[partner_index].actor
	# The archer now shoots the real board. Its former partner practices
	# the spear against the original straw dummy instead of striking air
	# toward the archer. Other three original live drill pairs unchanged.
	var towards:Vector3=(grounded(-31.2,32.7) if trainees[partner_index].has("archery") else partner.position)-a.position
	if towards.length()>.05:a.rotation.y=atan2(-towards.x,-towards.z)
	# True imported attack and guard clips alternate; no hit, no casualties.
	var beat:=fmod(training_clock+float(i/2)*.29,2.8)
	var attacking:=beat<1.4 if i%2==0 else beat>=1.4
	if attacking and rec.cool<=0.0:
		a.trigger_anim("attack");rec.cool=2.65;rec.attacks=int(rec.attacks)+1;training_strikes+=1
	elif not attacking and a.rig:a.rig.play_state("guard",0.0,.12)
	else:a.anim(dt,false)

func _update_cavalry(rec:Dictionary,_i:int,dt:float,viewer:Vector3)->void:
	var horse:Node3D=rec.horse;var rider:Node3D=rec.rider
	RoyalHorseArt.update(horse,viewer,realm.quality)
	var visible_now:=horse.position.distance_squared_to(viewer)<85.0*85.0
	_actor_visible(horse,visible_now);_actor_visible(rider,visible_now)
	if not visible_now:return
	var animate:=horse.position.distance_squared_to(viewer)<(32.0*32.0 if realm.quality=="low" else 60.0*60.0)
	if not animate:
		if horse.rig:horse.rig.player.active=false
		if rider.rig:rider.rig.player.active=false
		return
	if horse.rig:horse.rig.player.active=true
	if rider.rig:rider.rig.player.active=true
	rec.cool=maxf(0.0,float(rec.cool)-dt)
	if float(rec.windup)>=0.0:
		rec.windup=float(rec.windup)-dt
		if float(rec.windup)<=0.0:
			var victim:Node3D=rec.target
			if is_instance_valid(victim) and not victim.dead and horse.position.distance_to(victim.position)<3.5 and victim in threats:
				victim.damage(18.0);defense_strikes+=1
				if not victim.dead:victim.trigger_anim("hit")
			rec.target=null;rec.windup=-1.0
		RoyalHorseArt.align_rider(horse,rider)
		RoyalHorseArt.update_reins(horse,rider,true)
		return
	var phase_:float=training_clock*.36+float(rec.phase)
	var x:=23.0+cos(phase_)*6.1;var z:=28.5+sin(phase_)*3.0
	var point:=grounded(x,z);var tangent:=Vector3(-sin(phase_)*6.1,0,cos(phase_)*3.0).rotated(Vector3.UP,facing)
	var threat:=_nearest_threat(horse.position,rec.home)
	if is_instance_valid(threat):
		var towards:=threat.position-horse.position;towards.y=0.0
		if towards.length()>.05:tangent=towards.normalized()
		if towards.length()<3.1:
			point=horse.position
			if rec.cool<=0.0 and rider.rig and rider.rig.has("mounted_attack"):
				rider.rig.trigger("mounted_attack",.10);rec.windup=.38;rec.target=threat;rec.cool=1.65
		else:
			var step:=horse.position+tangent*minf(dt*2.65,towards.length()-2.6)
			step.y=realm.height_at(step.x,step.z)
			var ray:=PhysicsRayQueryParameters3D.create(horse.position+Vector3.UP*.8,step+Vector3.UP*.8,1)
			if realm.legal_position(step) and get_world_3d().direct_space_state.intersect_ray(ray).is_empty():point=step
			else:point=horse.position
	else:
		# Following a fight, ease back to the nearest drill lane instead of
		# teleporting a cavalry unit to the moving formation marker.
		point=horse.position.move_toward(point,dt*3.3)
		point.y=realm.height_at(point.x,point.z)
	var speed:=horse.position.distance_to(point)/maxf(.001,dt)
	horse.position=point;horse.rotation.y=atan2(-tangent.x,-tangent.z)
	rider.position=point+Vector3.UP*.79;rider.rotation.y=horse.rotation.y
	horse.anim(dt,speed>.1,1.0,false,clampf(speed,0.0,3.1))
	if rider.rig and rider.rig.has("mount"):rider.rig.mounted_pose(clampf(speed,0.0,3.1))
	RoyalHorseArt.align_rider(horse,rider)
	RoyalHorseArt.update_reins(horse,rider,float(rec.windup)>=0.0)
