extends Node3D
## Two cursed monumental 60-metre sculpted warriors. Their original rigged models and
## galaxy mantles are restored for a brief non-player-hostile duel each 90
## in-game days, then both freeze at their exact original stone ledges.
const Actor=preload("res://combat/actor.gd")
const GALAXY=preload("res://assets/actors/galaxy_cloak.gd")
const COLOSSUS_GALAXY=preload("res://world/colossus_galaxy.gdshader")
const WINGS=preload("res://world/astral_wings.gd")
const HEAD=preload("res://world/colossus_head.gd")
const TRAVERSAL=preload("res://world/traversal_surfaces_v19.gd")
const FrozenRender=preload("res://world/frozen_colossus_render_v43.gd")
const PERIOD_DAYS:=90.0
const EVENT_SECONDS:=24.0
# World-facing fallback points, replaced by Realm's terrain anchors when provided.
const DEFAULT_LEDGES:Array[Vector2]=[Vector2(-34.0,-290.0),Vector2(52.0,-290.0)]
const TITLES:Array[String]=["CURSED DEMON KNIGHT","CURSED GALAXY MONSTER"]
var realm:Node3D
var colossi:Array[Dictionary]=[]
var origins:Array[Vector3]=[]
var stone_foot_support:Array[Dictionary]=[]
var frozen_colliders:Array[StaticBody3D]=[]
var bolts:Array[Dictionary]=[]
var lava_patches:Array[MeshInstance3D]=[]
var impacts:Array[Dictionary]=[]
var statue_mat:StandardMaterial3D
var lava_mat:ShaderMaterial
var energy_mats:Array[StandardMaterial3D]=[]
var statue_lights:Array[OmniLight3D]=[]
var day_count:=0.0
var next_duel_day:=PERIOD_DAYS
var first_duel_done:=false
var active:=false
var event_time:=0.0
var stage:=0
var blade_clashes:=0
var closest_blade_distance:=INF
var clash_cooldown:=0.0
var combat_separation:=INF
var event_count:=0
var punch_impacts:=0
var punch_contacts:Array[bool]=[false,false]
var punch_min_gap:=INF
var spell_impacts:=0
var live_scale:float=2.85
var event_origin_distance:=INF
var built:=false
var view_center:=Vector3.ZERO
var near_last:=false

func build(owner:Node3D)->void:
	if built:return
	built=true
	realm=owner
	statue_mat=StandardMaterial3D.new()
	statue_mat.resource_name="Cursed_Ancient_Basalt"
	statue_mat.albedo_color=Color(.62,.64,.70)
	statue_mat.roughness=.95
	statue_mat.metallic=.10
	statue_mat.emission_enabled=true
	statue_mat.emission=Color(.06,.075,.13)
	statue_mat.emission_energy_multiplier=.38
	if ResourceLoader.exists("res://assets/world/cliff_CliffRock.png"):
		statue_mat.albedo_texture=load("res://assets/world/cliff_CliffRock.png")
		statue_mat.uv1_triplanar=true
		statue_mat.uv1_world_triplanar=true
		statue_mat.uv1_scale=Vector3.ONE*.32
	for c in [Color(.32,.55,1.0),Color(.92,.15,.42)]:
		var m:=StandardMaterial3D.new();m.albedo_color=c
		m.emission_enabled=true;m.emission=c;m.emission_energy_multiplier=2.8
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		energy_mats.append(m)
	var ledges:Array=realm.cursed_colossi_ledges() if realm.has_method("cursed_colossi_ledges") else DEFAULT_LEDGES
	for i in range(2):
		var q:Vector2=Vector2(ledges[i])
		var terrain_y:float=realm.height_at(q.x,q.y)
		var level:float=maxf(terrain_y+1.0,realm.road_y(q.y)+2.10)
		var p:=Vector3(q.x,level,q.y)
		origins.append(p)
	view_center=(origins[0]+origins[1])*.5
	for i in range(2):
		_make_colossus(i)
	# The original models are huge, and their frozen guard stance extends
	# farther than the old 12.8m pinnacle cap. Measure their actual imported
	# skinned sole vertices, then shape a supportive rock top under both
	# feet. Actor roots, duel choreography and schedule stay unchanged.
	for i in range(2):
		var support:Dictionary=_measure_frozen_feet(i)
		var cap:=origins[i]
		cap.y=float(support.sole_y)-.020
		var radius:float=maxf(16.0,(float(support.sole_radius)+.65)/(.84*cos(PI/12.0)))
		support["cap_y"]=cap.y
		support["cap_radius"]=radius
		stone_foot_support.append(support)
		_make_pillar(cap,i,radius)
	_make_lava()
	_make_lore()
	set_process(false)

func _measure_frozen_feet(index:int)->Dictionary:
	var a:Node3D=colossi[index].actor
	var foot:MeshInstance3D=a.visual.find_child("King_Feet",true,false)
	if not is_instance_valid(foot) or not is_instance_valid(foot.skin):
		return {"sole_y":origins[index].y,"sole_radius":15.5,"left_y":origins[index].y,"right_y":origins[index].y,"measured":false}
	var sk:Skeleton3D=foot.get_node_or_null(foot.skeleton)
	if not is_instance_valid(sk):
		return {"sole_y":origins[index].y,"sole_radius":15.5,"left_y":origins[index].y,"right_y":origins[index].y,"measured":false}
	sk.force_update_all_bone_transforms()
	var skin:Skin=foot.skin
	var points:Array[Vector3]=[]
	var mins:Array[float]=[INF,INF]
	for surf in range(foot.mesh.get_surface_count()):
		var arrays:Array=foot.mesh.surface_get_arrays(surf)
		var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var bones:PackedInt32Array=arrays[Mesh.ARRAY_BONES]
		var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
		if verts.is_empty():continue
		var stride:int=bones.size()/verts.size()
		if stride<=0:continue
		for i in range(verts.size()):
			var pos:=Vector3.ZERO
			var total:=0.0
			for j in range(stride):
				var k:int=i*stride+j
				if weights[k]<=.00001:continue
				var bind:int=bones[k]
				var bone:int=skin.get_bind_bone(bind)
				if bone<0:bone=sk.find_bone(str(skin.get_bind_name(bind)))
				if bone<0:continue
				pos+=(sk.get_bone_global_pose(bone)*skin.get_bind_pose(bind)*verts[i])*weights[k]
				total+=weights[k]
			if total<.001:continue
			var world:Vector3=sk.global_transform*(pos/total)
			points.append(world)
			var side:int=0 if verts[i].x<0.0 else 1
			mins[side]=minf(mins[side],world.y)
	var sole:float=minf(mins[0],mins[1])
	if not is_finite(sole):sole=origins[index].y
	var radius:=0.0
	for p in points:
		if p.y<sole+.55:radius=maxf(radius,Vector2(p.x-origins[index].x,p.z-origins[index].z).length())
	return {"sole_y":sole,"sole_radius":radius,"left_y":mins[0],"right_y":mins[1],"measured":not points.is_empty()}

func _make_pillar(top:Vector3,index:int,cap_radius:float)->void:
	# A single basalt pinnacle rises from the cliff ravine. Its flared
	# bedrock crown fully supports the actual frozen soles, not a fake gap.
	var bottom:=top.y-46.0
	for off in [Vector2(-2.5,-2.5),Vector2(-2.5,2.5),Vector2(2.5,-2.5),Vector2(2.5,2.5)]:
		bottom=minf(bottom,realm.height_at(top.x+off.x,top.z+off.y)-3.5)
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n:=12
	var rings:Array[Vector3]=[]
	var rng:=RandomNumberGenerator.new();rng.seed=17621+index*17
	var widths:Array[float]=[maxf(22.2,cap_radius+3.6),maxf(20.8,cap_radius+2.4),cap_radius+.8,cap_radius*1.02,cap_radius*1.04,cap_radius]
	for k in range(widths.size()):
		var f:=float(k)/(widths.size()-1)
		var yy:=lerpf(bottom,top.y,f)
		for j in range(n):
			var a:=TAU*float(j)/n
			var r:=widths[k]*(.84+.22*rng.randf())
			rings.append(Vector3(top.x+r*cos(a)+sin(float(k)*1.7+index)*.21,yy+(rng.randf()-.5)*1.2*(1-f),top.z+r*sin(a)))
	for k in range(widths.size()-1):
		for j in range(n):
			var a:=rings[k*n+j];var b:=rings[k*n+(j+1)%n]
			var c:=rings[(k+1)*n+(j+1)%n];var d:=rings[(k+1)*n+j]
			for v in [a,b,c,a,c,d]:st.set_uv(Vector2(v.x+v.z,v.y)*.20);st.add_vertex(v)
	for j in range(n):
		for v in [top,rings[(widths.size()-1)*n+j],rings[(widths.size()-1)*n+(j+1)%n]]:st.set_uv(Vector2(v.x,v.z)*.24);st.add_vertex(v)
	st.generate_normals()
	var basalt:=statue_mat.duplicate() as StandardMaterial3D
	basalt.albedo_color=Color(.27,.30,.34)
	basalt.emission_enabled=false;basalt.metallic=.02;basalt.roughness=.98
	basalt.metallic_specular=.13
	basalt.cull_mode=BaseMaterial3D.CULL_DISABLED
	var rock:=MeshInstance3D.new();rock.mesh=st.commit();rock.material_override=basalt;rock.name="IsolatedBasaltStatuePinnacle_"+str(index+1)
	rock.set_meta("supported_sole_radius",stone_foot_support[index].sole_radius)
	rock.set_meta("minimum_cap_radius",cap_radius*.84*cos(PI/12.0))
	add_child(rock)
	# The actual rock silhouette is its solid and walkable collision surface.
	var physical:=StaticBody3D.new();physical.name="CursedPinnacleRock"+str(index+1)
	add_child(physical)
	var faces:=PackedVector3Array()
	TRAVERSAL.append_mesh_faces(faces,physical,rock)
	TRAVERSAL.set_faces_shape(physical,faces,"cursed_pinnacle")

func _make_colossus(index:int)->void:
	var a:=Actor.new()
	a.name="CursedDemonKnight" if index==0 else "CursedGalaxyMonster"
	add_child(a)
	var path:="res://assets/actors/demon_knight.glb" if index==0 else "res://assets/actors/monster.glb"
	# Natural original heights were 2.45m / 2.05m; use ~19.6m both.
	var factor:=8.0*live_scale if index==0 else 9.5*live_scale
	a.configure(path,"cursed_colossus",1000.0,origins[index],factor)
	var direction:Vector3=origins[1-index]-origins[index];direction.y=0;direction=direction.normalized()
	var rotation:=atan2(-direction.x,-direction.z)
	a.rotation.y=rotation
	# Original galaxy shader remains cached; stone is a whole-model material
	# override, not a replacement rig or texture-destroying edit.
	var mats:Array=[]
	for child in a.visual.find_children("*","MeshInstance3D",true,false):
		var m:=child as MeshInstance3D
		if not m.mesh:continue
		if true: # the curse paints the complete live figure, armor, blade and mantle
			var cloak:=ShaderMaterial.new();cloak.shader=COLOSSUS_GALAXY;cloak.set_shader_parameter("astral_atlas",load("res://assets/actors/astral_galaxy_atlas.png"))
			cloak.set_shader_parameter("tint",Color(.13,.08,.54) if index==0 else Color(.24,.018,.30))
			cloak.set_shader_parameter("hot_tint",Color(.25,.50,1.0) if index==0 else Color(.95,.085,.29))
			cloak.set_shader_parameter("metallic_mix",.14 if str(m.name).contains("GalaxyMantle") else .45)
			m.material_override=cloak
		mats.append({"node":m,"mat":m.material_override})
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var text:=Label3D.new()
	text.text=TITLES[index];text.position=Vector3(0,22.4*live_scale,0);text.font_size=44;text.pixel_size=.018
	text.modulate=Color(.71,.78,.91,.8);text.outline_size=5;text.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	text.no_depth_test=false
	a.add_child(text)
	var sword_node:Node3D=a.visual.find_child("Sword",true,false)
	var sword_rest:Transform3D=sword_node.transform if is_instance_valid(sword_node) else Transform3D.IDENTITY
	var head:=HEAD.new();a.add_child(head);head.build(a,mats[-1].mat,index==1)
	var wings:Node3D=null
	if index==0:
		wings=WINGS.new();a.add_child(wings);wings.build(19.6*live_scale,mats[-1].mat,mats[-1].mat)
	colossi.append({"head":head,"wings":wings,"actor":a,"materials":mats,"yaw":rotation,"dir":direction,"label":text,"stone":false,"sword_node":sword_node,"sword_rest":sword_rest})
	var lamp:=OmniLight3D.new();lamp.light_color=Color(.51,.64,1.0) if index==0 else Color(.84,.40,.91)
	lamp.light_energy=.95;lamp.omni_range=49.0;lamp.omni_attenuation=1.4;lamp.shadow_enabled=false
	add_child(lamp);lamp.position=origins[index]+Vector3(0,13.0*live_scale,8.0);statue_lights.append(lamp)
	var physical:=StaticBody3D.new();physical.name="FrozenColossusSurface"+str(index+1)
	add_child(physical)
	frozen_colliders.append(physical)
	_set_stone(index,true)

func _refresh_frozen_collision(index:int,stone:bool)->void:
	if index>=frozen_colliders.size():return
	var body:=frozen_colliders[index]
	if not stone:
		# The duel moves the original actors; old frozen surfaces must disappear.
		body.collision_layer=0
		return
	var data:Dictionary=colossi[index]
	var a:Node3D=data.actor
	var faces:=PackedVector3Array()
	# Skin bake against the exact guard animation pose, including sculpted
	# armor, head, held sword and rigid stone wings (no box around the statue).
	for node in a.find_children("*","MeshInstance3D",true,false):
		var mi:=node as MeshInstance3D
		if not mi.visible or mi.mesh==null:continue
		if mi.name in ["GalaxyMantle","ThickTatteredCloak","CampfireFoldedCloak"] and mi.mesh.get_surface_count()==0:continue
		TRAVERSAL.append_mesh_faces(faces,body,mi,true)
	if faces.is_empty():return
	if body.get_child_count()>0:
		var shape:=body.get_child(0) as CollisionShape3D
		(shape.shape as ConcavePolygonShape3D).set_faces(faces)
		TRAVERSAL.tag(body,"frozen_colossus")
	else:TRAVERSAL.set_faces_shape(body,faces,"frozen_colossus")
	body.set_meta("baked_triangle_count",faces.size()/3)

func _set_stone(index:int,stone:bool)->void:
	var c:Dictionary=colossi[index]
	var a:Node3D=c.actor
	# Restore exact live source pieces before changing the pose or baking collision.
	_restore_frozen_render(c)
	c.stone=stone
	for entry in c.materials:
		entry.node.material_override=statue_mat if stone else entry.mat
	if a.rig and a.rig.is_skeletal():
		a.rig.release_action()
		a.rig.play_state("guard" if a.rig.has("guard") else "idle",0.0,.08,true)
		if stone:
			a.rig.player.advance(0.18)
			a.rig.player.pause()
	if is_instance_valid(c.head):c.head.apply_stone(statue_mat,stone)
	if is_instance_valid(c.wings):
		if stone:c.wings.stone_skin(statue_mat)
		else:c.wings.live_skin()
	if stone:
		a.global_position=origins[index]
		a.rotation.y=c.yaw
		if is_instance_valid(c.sword_node):c.sword_node.transform=c.sword_rest
		c.label.text=TITLES[index]
		c.label.visible=false
	else:
		c.label.text="THE CURSE AWAKENS"
		c.label.visible=false
	_refresh_frozen_collision(index,stone)
	if stone:_bake_frozen_render(c)

func _restore_frozen_render(c:Dictionary)->void:
	if not c.has("frozen_render"):return
	var cached:Dictionary=c.frozen_render
	if is_instance_valid(cached.get("node")):cached.node.hide()
	for n in cached.get("sources",[]):
		if is_instance_valid(n):n.show()

func _bake_frozen_render(c:Dictionary)->void:
	var a:Node3D=c.actor
	var baked:Dictionary=FrozenRender.bake(a,statue_mat)
	if baked.is_empty():return
	var prior:Dictionary=c.get("frozen_render",{})
	var vis:MeshInstance3D=prior.get("node")
	if not is_instance_valid(vis):
		vis=MeshInstance3D.new();vis.name="FrozenBasaltRender43"
		vis.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vis.set_meta("frozen_render43",true);a.add_child(vis)
	vis.mesh=baked.mesh;vis.material_override=statue_mat
	vis.set_meta("original_surfaces",baked.original_surfaces)
	vis.set_meta("baked_triangles",baked.triangles)
	for m in baked.sources:m.hide()
	vis.show()
	baked["node"]=vis;c["frozen_render"]=baked

func state()->Dictionary:
	return {"days":day_count,"next_day":next_duel_day,"first_duel_done":first_duel_done,"active":active,"event_time":event_time,"cycles":event_count}

func save_state()->Dictionary:
	return {"days":day_count,"next_day":next_duel_day,"first_duel_done":first_duel_done,"cycles":event_count}

func load_state(data:Dictionary)->void:
	day_count=maxf(0,float(data.get("days",0.0)))
	next_duel_day=maxf(0,float(data.get("next_day",PERIOD_DAYS)))
	first_duel_done=bool(data.get("first_duel_done",false))
	event_count=maxi(0,int(data.get("cycles",0)))
	active=false
	event_time=0
	stage=0
	for i in range(colossi.size()):_set_stone(i,true)

func force_event()->void:
	if not built or active:return
	first_duel_done=true
	active=true
	event_time=0.0
	stage=0
	blade_clashes=0;closest_blade_distance=INF;clash_cooldown=0.0;combat_separation=INF
	punch_impacts=0;punch_contacts=[false,false];punch_min_gap=INF;spell_impacts=0;event_origin_distance=origins[0].distance_to(origins[1])
	event_count+=1
	next_duel_day=day_count+PERIOD_DAYS
	for i in range(2):
		_set_stone(i,false)
		_flash(origins[i]+Vector3.UP*10.6*live_scale,i,3.6)

func update(dt:float,camera:Vector3,day_clock:Node=null)->void:
	if not built:return
	var step:=maxf(0.0,dt)
	if is_instance_valid(day_clock):
		if day_clock.get("day_count")!=null:
			day_count=float(day_clock.day_count)+float(day_clock.get_hour())/24.0
		elif bool(day_clock.enabled):day_count+=step/maxf(12.0,float(day_clock.cycle_seconds))
	else:day_count+=step/360.0
	var close:=camera.distance_to(view_center)<125.0 and camera.z<-199.0 and camera.z>-370.0
	# The duel's 65m event trigger and 90-day schedule remain unchanged.
	# From the starting village the rear statues are hidden by distance and
	# castle geometry, so avoid sending their full silhouettes to a phone.
	var range_m:float=285.0 if is_instance_valid(realm) and realm.get("mobile_scene")==true and realm.get("quality")!="high" else 480.0
	visible=camera.distance_squared_to(view_center)<range_m*range_m
	for lamp in statue_lights:
		lamp.visible=camera.distance_to(lamp.global_position)<100.0
		lamp.light_energy=1.5 if active else .78
	if not active and ((close and not first_duel_done) or (first_duel_done and day_count>=next_duel_day)):force_event()
	near_last=close
	for c in colossi:
		if c.actor.rig and is_instance_valid(c.actor.rig.player):c.actor.rig.player.active=visible or active
	if active:
		event_time+=step
		_choreography(step)
	_update_effects(step)

func _choreography(dt:float)->void:
	# The statues stay behind the castle, then walk inward on separate rear
	# basalt ledges until their colossal greatswords can actually clash.
	# The newly accessible outside route skirts the duel bases, not the fight choreography.
	var times:=[.55,3.25,4.15,5.25,6.1,7.25,8.25,9.4,10.65,11.8,13.0,14.0,15.0,16.7,18.1,21.1,22.7]
	while stage<times.size() and event_time>=float(times[stage]):
		match stage:
			0:
				for c in colossi:c.actor.rig.release_action()
			1:_pose(0,"heavy");_pose(1,"guard")
			2:_pose(1,"hit")
			3:_pose(1,"heavy");_pose(0,"guard")
			4:_pose(0,"hit")
			5:_pose(0,"attack");_pose(1,"attack")
			6:_pose(0,"guard");_pose(1,"guard")
			7:_pose(0,"heavy");_pose(1,"heavy")
			8:_pose(0,"hit");_pose(1,"hit")
			9:_punch(0);_pose(1,"guard")
			10:pass
			11:_punch(1);_pose(0,"guard")
			12:pass
			13:_pose(0,"spell");_cast(0);_pose(1,"spell")
			14:_cast(1);_pose(0,"guard")
			15:
				for c in colossi:c.actor.rig.release_action()
			16:
				for i in range(2):_flash(origins[i]+Vector3.UP*10.0*live_scale,i,3.5)
		stage+=1
	clash_cooldown=maxf(0.0,clash_cooldown-dt)
	var slide:float=(event_origin_distance-27.0)*.5*smoothstep(.4,3.15,event_time)*(1.0-smoothstep(18.6,22.0,event_time))
	slide+=5.2*smoothstep(11.0,11.8,event_time)*(1.0-smoothstep(15.5,16.4,event_time))
	for i in range(2):
		var c:Dictionary=colossi[i]
		var a:Node3D=c.actor
		var p:Vector3=origins[i]+Vector3(c.dir)*slide
		p.y=origins[i].y+(sin(smoothstep(.55,3.2,event_time)*PI*.5)*7.0*(1.0-smoothstep(18.0,22.0,event_time)))
		if i==0:p.y+=sin(event_time*1.3)*1.0 if event_time<21.0 else 0.0
		a.global_position=p
		a.rotation.y=float(c.yaw)
		if is_instance_valid(c.wings):c.wings.animate(event_time,1.0)
		if is_instance_valid(c.head):c.head.sync_pose()
		if is_instance_valid(c.sword_node):c.sword_node.transform=c.sword_rest
		var walking:bool=(event_time>.55 and event_time<3.13) or (event_time>18.8 and event_time<21.95)
		# Backward retreat still faces the opponent and ends on the exact plinth.
		a.anim(dt,walking,1.0,false,1.65 if walking else 0.0)
		# Both keep their physical drawn swords available for the close duel.
		if a.pivots.has("Sword"):a.pivots["Sword"].visible=event_time<11.8 or event_time>15.5
		if a.pivots.has("SheathedSword"):a.pivots["SheathedSword"].visible=event_time>=11.8 and event_time<=15.5
	combat_separation=minf(combat_separation,colossi[0].actor.global_position.distance_to(colossi[1].actor.global_position))
	if event_time>3.1 and event_time<11.5:
		_aim_melee_blades()
		_check_sword_contact()
	if event_time>=11.8 and event_time<13.2:_punch_contact(0)
	if event_time>=14.0 and event_time<15.35:_punch_contact(1)
	if event_time>=EVENT_SECONDS:
		active=false;event_time=0.0;stage=0
		for i in range(2):_set_stone(i,true)

func _aim_melee_blades()->void:
	# The imported greatswords are wrist equipment, not independent projectiles.
	# Actual mesh blades rotate from their original hand pivot and meet at the
	# common impact point as the skeletal arms swing. This is a real animated
	# blade orientation, calculated from the visible model geometry.
	var strength:=0.0
	for hit_time in [3.90,5.95,7.90,9.95]:
		strength=maxf(strength,exp(-pow((event_time-float(hit_time))/.34,2.0)))
	if strength<.045:return
	var sa:Node3D=colossi[0].sword_node;var sb:Node3D=colossi[1].sword_node
	if not is_instance_valid(sa) or not is_instance_valid(sb):return
	var meeting:Vector3=(sa.global_position+sb.global_position)*.5+Vector3(0,2.15*live_scale,.0)
	for i in range(2):
		var sword:Node3D=colossi[i].sword_node
		var segment:=_sword_segment(i)
		if segment.size()!=2:continue
		var pivot:=sword.global_position
		var tip:Vector3=segment[0] if segment[0].distance_to(pivot)>segment[1].distance_to(pivot) else segment[1]
		var from:Vector3=(tip-pivot).normalized()
		var to:Vector3=(meeting-pivot).normalized()
		if from.length()<.01 or to.length()<.01:continue
		var q:=Quaternion(from,to)
		var weighted:=Quaternion.IDENTITY.slerp(q,strength)
		var tr:=sword.global_transform
		tr.basis=Basis(weighted)*tr.basis
		sword.global_transform=tr

func _sword_segment(index:int)->PackedVector3Array:
	var actor:Node3D=colossi[index].actor
	var sword:Node=actor.visual.find_child("Sword",true,false)
	if sword==null:return PackedVector3Array()
	var m:MeshInstance3D=sword if sword is MeshInstance3D else null
	if not is_instance_valid(m):
		for child in sword.find_children("*","MeshInstance3D",true,false):
			m=child;break
	if not is_instance_valid(m) or not m.mesh:return PackedVector3Array()
	var bb:=m.get_aabb();var cen:=bb.get_center()
	var axis:=Vector3.RIGHT
	var leng:float=bb.size.x
	if bb.size.y>leng:axis=Vector3.UP;leng=bb.size.y
	if bb.size.z>leng:axis=Vector3.BACK;leng=bb.size.z
	return PackedVector3Array([m.global_transform*(cen-axis*leng*.48),m.global_transform*(cen+axis*leng*.48)])

func _check_sword_contact()->void:
	var first:=_sword_segment(0);var second:=_sword_segment(1)
	if first.size()!=2 or second.size()!=2:return
	var closest:=Geometry3D.get_closest_points_between_segments(first[0],first[1],second[0],second[1])
	var d:float=closest[0].distance_to(closest[1])
	closest_blade_distance=minf(closest_blade_distance,d)
	if d<4.5 and clash_cooldown<=0.0:
		blade_clashes+=1;clash_cooldown=.75
		var contact:Vector3=(closest[0]+closest[1])*.5
		_flash(contact,0,.85);_flash(contact+Vector3.UP*.45,1,.48)

func _pose(index:int,action:String)->void:
	var a:Node3D=colossi[index].actor
	if a.rig and a.rig.is_skeletal():
		a.rig.trigger(action,.12)
		
	if action=="hit":_flash(a.global_position+Vector3.UP*10.0*live_scale,index,2.6)

func _punch_contact(index:int)->void:
	if punch_contacts[index]:return
	var a:Node3D=colossi[index].actor;var other:Node3D=colossi[1-index].actor
	var sk:Skeleton3D=a.rig.skeleton;var target:Skeleton3D=other.rig.skeleton
	var gap:=INF
	var pos:=Vector3.ZERO
	for hand in ["Wrist.L","Wrist.R"]:
		var hi:=sk.find_bone(hand)
		if hi<0:continue
		var h:=sk.global_transform*sk.get_bone_global_pose(hi).origin
		for bone in ["Head","Chest","Torso","Shoulder.L","Shoulder.R"]:
			var ti:=target.find_bone(bone)
			if ti<0:continue
			var q:=target.global_transform*target.get_bone_global_pose(ti).origin
			if h.distance_to(q)<gap:gap=h.distance_to(q);pos=(h+q)*.5
	punch_min_gap=minf(punch_min_gap,gap)
	# Scaled skeletal hands/armor contact envelope; the hit happens only when
	# the moving hand reaches the other giant's modeled shoulder/chest/head.
	if gap<7.2:
		punch_contacts[index]=true;punch_impacts+=1
		_pose(1-index,"hit");_flash(pos,index,2.2)

func _punch(index:int)->void:
	var a:Node3D=colossi[index].actor
	if a.rig and a.rig.is_skeletal():
		for clip in a.rig.available:
			if str(clip).to_lower().contains("unarmed_melee_attack_punch"):
				a.rig.player.play(clip,.14,1.0);a.rig.current_state="punch";a.rig.action_locked=true;return
		a.rig.trigger("attack",.14)

func _cast(index:int)->void:
	var a:Node3D=colossi[index].actor
	var other:Node3D=colossi[1-index].actor
	var start:=a.global_position+Vector3.UP*31.0+Vector3(colossi[index].dir)*5.0
	var end:=other.global_position+Vector3.UP*28.0
	var v:=MeshInstance3D.new();var s:=SphereMesh.new();s.radius=2.0;s.height=4.0;s.radial_segments=12;s.rings=6
	v.mesh=s;v.material_override=energy_mats[index];add_child(v);v.global_position=start
	bolts.append({"node":v,"life":0.0,"duration":.82,"start":start,"end":end,"index":index})

func _flash(p:Vector3,index:int,size:float)->void:
	var v:=MeshInstance3D.new();var s:=SphereMesh.new();s.radius=size;s.height=size*2;s.radial_segments=12;s.rings=6
	v.mesh=s;v.material_override=energy_mats[index];add_child(v);v.global_position=p
	impacts.append({"node":v,"life":0.0,"duration":.32})

func _update_effects(dt:float)->void:
	for b in bolts:
		b.life+=dt
		var t:=clampf(float(b.life)/float(b.duration),0,1)
		b.node.global_position=b.start.lerp(b.end,t)+Vector3.UP*sin(t*PI)*2.3
		b.node.scale=Vector3.ONE*(.8+.45*t)
		if t>=1.0:
			_flash(b.end,1-int(b.index),4.2);spell_impacts+=1
			b.node.queue_free()
	bolts=bolts.filter(func(b):return b.life<b.duration)
	for f in impacts:
		f.life+=dt
		var t:=float(f.life)/float(f.duration)
		f.node.scale=Vector3.ONE*maxf(.01,sin(PI*clampf(t,0,1)))
		if t>=1.0:f.node.queue_free()
	impacts=impacts.filter(func(f):return f.life<f.duration)

func _make_lore()->void:
	# A weathered memorial on the side of the approach, outside central lane.
	var z:float=-199.0
	var x:float=realm.path_x(z)-2.1
	var y:float=realm.height_at(x,z)
	var plaque:=Node3D.new();add_child(plaque);plaque.position=Vector3(x,y,z)
	var m:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=Vector3(.58,1.12,.24);m.mesh=box
	m.material_override=statue_mat;m.position=Vector3(0,.55,0);plaque.add_child(m)
	var words:=Label3D.new();words.text="THE NINETY-DAY CURSE\nTwo souls. One abyss."
	words.font_size=30;words.pixel_size=.00255;words.modulate=Color(.74,.65,.45);words.outline_size=4
	words.position=Vector3(0,.72,.131);plaque.add_child(words)

func _make_lava()->void:
	var shader:=Shader.new()
	shader.code="""shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);}
void fragment(){
	vec2 p=UV*vec2(9.0,15.0);
	float edge=1.0-smoothstep(.31,.50,length(UV-.5));
	float lava=noise(p+vec2(TIME*.07,-TIME*.031));
	float cracks=pow(max(0.0,1.0-abs(sin(p.x*1.9+p.y*1.1+lava*5.2))),6.0);
	vec3 hot=mix(vec3(.11,.006,.004),vec3(1.0,.085,.008),smoothstep(.38,.72,lava));
	hot+=vec3(1.0,.33,.025)*cracks*.90;
	ALBEDO=hot;
	ALPHA=edge*.87;
	EMISSION=hot*.48;
}
"""
	lava_mat=ShaderMaterial.new();lava_mat.shader=shader
	var locations:Array=realm.cursed_colossi_lava_sites() if realm.has_method("cursed_colossi_lava_sites") else [Vector2(-15.0,-241.0),Vector2(30.0,-241.0),Vector2(-16.0,-254.0),Vector2(30.5,-254.0)]
	for i in range(locations.size()):
		var p:Vector2=locations[i]
		_lava_patch(p,Vector2(3.4+float(i%2),6.0+float(i%3)))

func _lava_patch(center:Vector2,radius:Vector2)->void:
	# Draped over existing physical ravine floor, but these glowing
	# patches have no collision, no floor body, no means of crossing.
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n:=12
	for i in range(n):
		for j in range(n):
			var uv0:=Vector2(float(i)/n,float(j)/n);var uv1:=Vector2(float(i+1)/n,float(j+1)/n)
			for uv in [uv0,Vector2(uv0.x,uv1.y),uv1,uv0,uv1,Vector2(uv1.x,uv0.y)]:
				var xz:Vector2=center+(uv-Vector2(.5,.5))*radius*2.0
				st.set_uv(uv);st.add_vertex(Vector3(xz.x,realm.height_at(xz.x,xz.y)+.045,xz.y))
	st.generate_normals()
	var m:=MeshInstance3D.new();m.mesh=st.commit();m.material_override=lava_mat;m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.name="InfernalRavineEmber_VisualOnly";add_child(m);lava_patches.append(m)
