extends Node3D
## Continuous enterable Obsidian Castle. No teleports or pocket space:
## rebuilt exterior shell surrounds this physical Grand Hall, staircase
## and upper private throne gallery. Rear gate is sealed on the isolated cliff.
const X_SCALE:float=0.84
const Z_SCALE:float=0.42
const REAR_RAMP_END:float=-125.0
var anchor:=Vector3.ZERO
var exit_floor:float=0.0
var realm_ref:Node3D
var build_scale:=Vector3(X_SCALE,1.0,Z_SCALE)
const LOWER_Y:float=0.30
const UPPER_Y:float=5.30
const Z_FRONT:float=8.0
const Z_APPROACH:float=15.0
var approach_start_y:float=0.0
const Z_STAIR_TOP:float=-46.0
const Z_STAIR_BASE:float=-28.0
const Z_REAR:float=-79.0
const HALL_HALF:float=9.5
const STAIR_HALF:float=4.3
const PLAYER_LAYER:int=1
const CAMERA_LAYER:int=2
const GROUND_LAYER:int=4
var chamber:Node3D
var wall_body:StaticBody3D
var floor_body:StaticBody3D
var exterior_gate:Node3D
var outside_entry:=Vector3.ZERO
var outside_return:=Vector3.ZERO
var outside_forward:=Vector3.ZERO
var mats:Dictionary={}
var batches:Dictionary={}
var torches:Array[OmniLight3D]=[]
var flame_nodes:Array[Node3D]=[]
var active:bool=false
var clock:float=0.0
var _built:bool=false
const VISUAL_BATCH=preload("res://world/visual_batch_v22.gd")
var glass_batches:Array[Dictionary]=[]
var visual_budget_enabled:bool=true
var simple_mature_interior:bool=false
var mature_finish_active:bool=false
var original_finish:Dictionary={}
var mature_finish:Dictionary={}
var original_flame_meshes:Array[Dictionary]=[]
var mature_flame_mesh:ArrayMesh
var mature_flame_core:ShaderMaterial
var mature_flame_outer:ShaderMaterial
# Mobile only: same original flame child transforms, grouped by hall/stairs/
# gallery and core/outer translucency. Rendered through at most six batches.
var mobile_flame_batch_enabled:bool=true
var mobile_flame_batch_active:bool=false
var mobile_flame_batches:Array[Dictionary]=[]
var flame_batch_clock:float=0.
var visible_flame_assemblies:int=0



func build(realm:Node3D) -> void:
	if _built:return
	_built=true
	realm_ref=realm
	var keep:Node3D=realm.get("keep_node") if is_instance_valid(realm) else null
	var keep_world:=keep.global_position if is_instance_valid(keep) else Vector3(realm.path_x(-205.0),realm.road_y(-205.0)-0.7,-215.0)
	anchor=Vector3(keep_world.x,realm.road_y(-205.0)-LOWER_Y,keep_world.z+3.3)
	var rear_end_z:=anchor.z+REAR_RAMP_END*Z_SCALE
	exit_floor=float(realm.height_at(anchor.x,rear_end_z))-anchor.y+0.08
	# The authored courtyard terrain can sit ~0.2 m below the hall at its
	# reserved footprint. Sink the ramp start below the original floor,
	# then progressively rise to the exact physical hall floor at the portal.
	var approach_world_z:=anchor.z+Z_APPROACH*Z_SCALE
	approach_start_y=minf(LOWER_Y,float(realm.height_at(anchor.x,approach_world_z))-anchor.y)-0.16
	_init_materials()
	chamber=Node3D.new()
	chamber.name="ObsidianKeep_GrandHall"
	add_child(chamber)
	chamber.position=anchor
	chamber.scale=build_scale
	wall_body=StaticBody3D.new()
	wall_body.name="Castle_WallsAndPillars"
	wall_body.collision_layer=PLAYER_LAYER|CAMERA_LAYER
	wall_body.collision_mask=0
	chamber.add_child(wall_body)
	floor_body=StaticBody3D.new()
	floor_body.name="Castle_FloorsStairRamp"
	floor_body.collision_layer=PLAYER_LAYER|CAMERA_LAYER|GROUND_LAYER
	floor_body.collision_mask=0
	chamber.add_child(floor_body)
	_grand_hall()
	_front_approach()
	_grand_staircase()
	_throne_gallery()
	_private_furnishings()
	_finalize_batches()
	_batch_glass_panels()
	set_active(true)

func _world(q:Vector3)->Vector3:
	return anchor+q*build_scale
func _local(p:Vector3)->Vector3:
	return (p-anchor)/build_scale
func spawn_point()->Vector3:
	return _world(Vector3(0.0,LOWER_Y,3.5))
func enter()->Vector3:
	return spawn_point()
func exit_point()->Vector3:
	return _world(Vector3(0.0,LOWER_Y,8.4))
func rear_exit_point()->Vector3:
	return _world(Vector3(0.0,exit_floor,REAR_RAMP_END))
func boss_point()->Vector3:
	return _world(Vector3(0.0,UPPER_Y,-68.0))
func npc_point()->Vector3:
	return _world(Vector3(4.4,LOWER_Y,-10.8))
func boss_spawn_point()->Vector3:
	return boss_point()
func walk_route()->Array[Vector3]:
	# Ordered world-space navigational checkpoints; player can traverse
	# the entire structure by continuous character movement.
	var result:Array[Vector3]=[]
	var outside_z:float=anchor.z+(Z_FRONT+13.0)*Z_SCALE
	result.append(Vector3(realm_ref.path_x(outside_z),realm_ref.road_y(outside_z),outside_z))
	for z in [10.0,8.0,2.5,-9.5,-20.0,-27.5,-31.0,-37.0,-43.0,-46.5,-53.0,-61.5,-68.0]:
		var q:=_world(Vector3(0.0,LOWER_Y,z))
		q.y=height_at(q.x,q.z)
		result.append(q)
	return result
func contains_point(p:Vector3)->bool:
	var q:=_local(p)
	if q.y<-3.5 or q.y>24.0:return false
	if q.z<Z_REAR-0.5 or q.z>Z_FRONT+0.45:return false
	if q.z<Z_REAR:return false
	if q.z>Z_FRONT-1.2 or q.z<Z_REAR+1.2:return absf(q.x)<2.45
	return absf(q.x)<HALL_HALF+0.25
func legal_position(p:Vector3)->bool:
	var q:=_local(p)
	if q.z> Z_FRONT+0.65 or q.z< Z_REAR+0.4:return false
	if q.z<Z_REAR:return false
	var limit:=HALL_HALF-0.45
	if q.z<Z_STAIR_BASE and q.z>Z_STAIR_TOP:limit=STAIR_HALF-0.35
	if q.z>Z_FRONT-1.2 or q.z<Z_REAR+1.2:limit=2.30
	return absf(q.x)<=limit
func height_at(_x:float,z:float)->float:
	var local_z:float=(z-anchor.z)/Z_SCALE
	if local_z>Z_FRONT and local_z<=Z_APPROACH:return anchor.y+_approach_y(local_z)
	if local_z>=Z_STAIR_BASE:return anchor.y+LOWER_Y
	if local_z<=Z_REAR:return anchor.y+UPPER_Y
	if local_z<=Z_STAIR_TOP:return anchor.y+UPPER_Y
	return anchor.y+lerpf(LOWER_Y,UPPER_Y,(Z_STAIR_BASE-local_z)/(Z_STAIR_BASE-Z_STAIR_TOP))
func floor_height(p:Vector3)->float:
	return height_at(p.x,p.z)
func exit_trigger(p:Vector3)->bool:
	var q:=_local(p)
	return absf(q.x)<2.0 and q.z>=Z_FRONT-0.35 and q.z<Z_FRONT+0.55
func forward_exit_trigger(p:Vector3)->bool:
	var q:=_local(p)
	return false
func outdoor_entry()->Vector3:
	return _world(Vector3(0.0,LOWER_Y,Z_FRONT))
func outdoor_exit()->Vector3:
	return exit_point()
func kingdom_exit()->Vector3:
	return rear_exit_point()
func entry_trigger(p:Vector3)->bool:
	# Entrance is an actual walked-through arch, not a teleport trigger.
	return contains_point(p)
func set_active(on:bool)->void:
	# Keep connected physical castle always present; on only controls lights.
	active=on
	if is_instance_valid(chamber):chamber.visible=true
	if is_instance_valid(wall_body):wall_body.collision_layer=PLAYER_LAYER|CAMERA_LAYER
	if is_instance_valid(floor_body):floor_body.collision_layer=PLAYER_LAYER|CAMERA_LAYER|GROUND_LAYER
	set_process(true)

func _batch_glass_panels()->void:
	var candidates:Array=[]
	for child in chamber.get_children():
		if child is MeshInstance3D and child.material_override is StandardMaterial3D and str(child.material_override.resource_name).begins_with("Castle_glass_"):
			candidates.append(child)
	glass_batches=VISUAL_BATCH.merge(chamber,candidates,"KeepLeadedGlassBatch")

func set_visual_budget(on:bool)->void:
	visual_budget_enabled=on
	VISUAL_BATCH.set_enabled(glass_batches,on)
	if not on:
		for f in flame_nodes:f.show()
	_update_mobile_flame_batches(0.,true)

func _process(dt:float)->void:
	_update_mature_finish()
	clock+=dt
	var camera:=get_viewport().get_camera_3d()
	var high:bool=is_instance_valid(realm_ref) and realm_ref.quality=="high"
	# The outer silhouette, main masonry/floor and all collision remain in
	# place. Only tiny animated flame meshes are distance-budgeted, and a
	# generous radius ensures the entire connected hall remains visible
	# through its gateway during approach and while walking inside.
	var reach:float=52.0 if high else 34.0
	if is_instance_valid(realm_ref) and realm_ref.quality=="low":reach=27.0
	for i in range(torches.size()):
		var l:=torches[i]
		var distance:float=l.global_position.distance_to(camera.global_position) if is_instance_valid(camera) else 0.0
		l.visible=distance<18.5
		if not l.visible:continue
		var energy:float=l.get_meta("energy",1.8)
		l.light_energy=energy*(0.92+0.065*sin(clock*8.4+float(i)*1.93)+0.028*cos(clock*13.1+float(i)*2.21))
	var flame_visibility_changed:=false
	visible_flame_assemblies=0
	for i in range(flame_nodes.size()):
		var f:=flame_nodes[i]
		var show:bool=not visual_budget_enabled or not is_instance_valid(camera) or f.global_position.distance_squared_to(camera.global_position)<reach*reach
		if f.visible!=show:
			f.visible=show;flame_visibility_changed=true
		if not show:continue
		visible_flame_assemblies+=1
		f.scale.y=0.94+0.08*sin(clock*10.0+float(i)*1.71)
		f.rotation.z=0.065*sin(clock*5.8+float(i)*0.9)
	_update_mobile_flame_batches(dt,flame_visibility_changed)
	

func set_simple_mature_interior(enabled:bool)->void:
	simple_mature_interior=enabled
	_update_mature_finish()

func _update_mature_finish()->void:
	if not _built or not is_instance_valid(realm_ref):return
	var desired:bool=simple_mature_interior and realm_ref.quality!="low" and (not realm_ref.mobile_scene or realm_ref.perf_tier<=1 or realm_ref.quality=="high")
	if desired==mature_finish_active:return
	if desired and original_finish.is_empty():
		var ashlar:Texture2D=load("res://assets/world/weathered_ashlar_v113.jpg")
		var floor_tex:Texture2D=load("res://assets/world/keep_materials_v150/keep_floor_neutral.jpg")
		var rug_tex:Texture2D=load("res://assets/world/keep_materials_v150/keep_woven_rug.jpg")
		if ashlar==null or floor_tex==null or rug_tex==null:return
		mature_finish={
			"wall":{"albedo_texture":ashlar,"albedo_color":Color(.79,.78,.80),"uv1_scale":Vector3(.77,.72,1.),"roughness":.94},
			"trim":{"albedo_texture":ashlar,"albedo_color":Color(.95,.86,.70),"uv1_scale":Vector3(.62,.62,1.),"roughness":.9},
			"dark":{"albedo_texture":ashlar,"albedo_color":Color(.43,.45,.48),"uv1_scale":Vector3(.79,.79,1.),"roughness":.93},
			"floor":{"albedo_texture":floor_tex,"albedo_color":Color(.80,.82,.85),"uv1_scale":Vector3(.80,.70,1.),"roughness":.89},
			"rug":{"albedo_texture":rug_tex,"albedo_color":Color(.86,.82,.78),"uv1_scale":Vector3(.65,.48,1.),"roughness":.99},
			"glass_blue":{"albedo_texture":load("res://assets/world/keep_stained_glass_v153/blue_leaded_glass.png"),"albedo_color":Color.WHITE,"emission":Color.BLACK,"emission_energy_multiplier":0.0},
			"glass_violet":{"albedo_texture":load("res://assets/world/keep_stained_glass_v153/violet_leaded_glass.png"),"albedo_color":Color.WHITE,"emission":Color.BLACK,"emission_energy_multiplier":0.0},
			"glass_amber":{"albedo_texture":load("res://assets/world/keep_stained_glass_v153/amber_leaded_glass.png"),"albedo_color":Color.WHITE,"emission":Color.BLACK,"emission_energy_multiplier":0.0}}
		for key in mature_finish:
			var m:StandardMaterial3D=mats[key]
			var old:Dictionary={}
			for property in mature_finish[key]:old[property]=m.get(property)
			original_finish[key]=old
	var source:Dictionary=mature_finish if desired else original_finish
	for key in source:
		var m:StandardMaterial3D=mats[key]
		for property in source[key]:m.set(property,source[key][property])
	_update_mature_flames(desired)
	mature_finish_active=desired
	_update_mobile_flame_batches(0.,true)

func _build_mature_flame_mesh()->ArrayMesh:
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const HEIGHTS:=[-.25,-.18,-.07,.06,.18,.25]
	const RADII:=[.055,.115,.14,.095,.050,.006]
	const BENDS:=[0.,-.015,.008,.027,.05,.08]
	for j in range(5):
		for i in range(8):
			for corner in [Vector2i(i,j),Vector2i(i+1,j),Vector2i(i+1,j+1),Vector2i(i,j),Vector2i(i+1,j+1),Vector2i(i,j+1)]:
				var phase:=TAU*float(corner.x)/8.
				var ring:int=corner.y
				var r:float=RADII[ring]*(1.+.12*sin(phase*3.+float(ring)*.8))
				st.set_uv(Vector2(float(corner.x)/8.,float(ring)/5.))
				st.add_vertex(Vector3(BENDS[ring]+r*cos(phase),HEIGHTS[ring],r*sin(phase)))
	return st.commit()

func _update_mature_flames(enabled:bool)->void:
	if enabled and original_flame_meshes.is_empty():
		mature_flame_mesh=_build_mature_flame_mesh()
		var shader:Shader=load("res://world/shaders/keep_flame_v150.gdshader")
		mature_flame_core=ShaderMaterial.new();mature_flame_core.shader=shader;mature_flame_core.set_shader_parameter("core_layer",true)
		mature_flame_outer=ShaderMaterial.new();mature_flame_outer.shader=shader
		for node in flame_nodes:
			for child in node.get_children():
				var mi:=child as MeshInstance3D
				if mi==null or not mi.mesh is CylinderMesh:continue
				var old:=mi.mesh as CylinderMesh
				original_flame_meshes.append({"node":mi,"mesh":old,"mat":mi.material_override,"scale":mi.scale,"trial_scale":Vector3(old.bottom_radius/.16,old.height/.5,old.bottom_radius/.16),"core":mi.material_override==mats["fire_core"]})
	for rec in original_flame_meshes:
		var mi:MeshInstance3D=rec.node
		if not is_instance_valid(mi):continue
		mi.mesh=mature_flame_mesh if enabled else rec.mesh
		mi.material_override=(mature_flame_core if rec.core else mature_flame_outer) if enabled else rec.mat
		mi.scale=rec.trial_scale if enabled else rec.scale

func set_mobile_flame_batch_enabled(enabled:bool)->void:
	mobile_flame_batch_enabled=enabled
	_update_mobile_flame_batches(0.,true)

func _make_mobile_flame_batches()->void:
	if not mobile_flame_batches.is_empty() or original_flame_meshes.is_empty():return
	var groups:Dictionary={}
	for rec in original_flame_meshes:
		var mi:MeshInstance3D=rec.node
		var zone:int=0 if mi.get_parent().position.z>=Z_STAIR_BASE else (1 if mi.get_parent().position.z>=Z_STAIR_TOP else 2)
		var key:String="%d:%d"%[zone,int(rec.core)]
		if not groups.has(key):groups[key]={"core":rec.core,"nodes":[]}
		groups[key].nodes.append(mi)
	for key in groups:
		var group:Dictionary=groups[key]
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.mesh=mature_flame_mesh;batch.instance_count=group.nodes.size()
		var node:=MultiMeshInstance3D.new();node.name="KeepMobileFlame_"+key.replace(":","_")
		node.multimesh=batch;node.material_override=mature_flame_core if group.core else mature_flame_outer
		node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bounds:=AABB()
		for mi in group.nodes:
			var pos:Vector3=mi.get_parent().position
			var local_bound:=AABB(pos-Vector3.ONE*1.2,Vector3.ONE*2.4)
			bounds=local_bound if not bounds.has_volume() else bounds.merge(local_bound)
		node.custom_aabb=bounds;node.hide();chamber.add_child(node)
		var buffer:=PackedFloat32Array();buffer.resize(group.nodes.size()*12)
		mobile_flame_batches.append({"node":node,"nodes":group.nodes,"buffer":buffer})

func _update_mobile_flame_batches(dt:float,force:bool=false)->void:
	if not is_instance_valid(realm_ref) or not is_instance_valid(chamber):return
	var want:bool=mobile_flame_batch_enabled and visual_budget_enabled and mature_finish_active and realm_ref.mobile_scene and realm_ref.quality!="low" and visible_flame_assemblies>0
	if want!=mobile_flame_batch_active:
		if want:_make_mobile_flame_batches()
		mobile_flame_batch_active=want and not mobile_flame_batches.is_empty()
		for rec in original_flame_meshes:
			if is_instance_valid(rec.node):rec.node.visible=not mobile_flame_batch_active
		for group in mobile_flame_batches:
			group.node.visible=mobile_flame_batch_active
		force=true
	if not mobile_flame_batch_active:return
	flame_batch_clock+=dt
	if not force and flame_batch_clock<.055:return
	flame_batch_clock=0.
	# One typed transform buffer upload per sector instead of per-flame
	# material draw. Parent torch animation retains its exact current local pose;
	# shader TIME provides continuous flicker between buffer updates.
	for group in mobile_flame_batches:
		var buffer:PackedFloat32Array=group.buffer
		var count:=0
		for mi in group.nodes:
			var f:Node3D=mi.get_parent()
			if not f.visible:continue
			var tr:Transform3D=f.transform*mi.transform
			var j:=count*12
			buffer[j]=tr.basis.x.x;buffer[j+1]=tr.basis.y.x;buffer[j+2]=tr.basis.z.x;buffer[j+3]=tr.origin.x
			buffer[j+4]=tr.basis.x.y;buffer[j+5]=tr.basis.y.y;buffer[j+6]=tr.basis.z.y;buffer[j+7]=tr.origin.y
			buffer[j+8]=tr.basis.x.z;buffer[j+9]=tr.basis.y.z;buffer[j+10]=tr.basis.z.z;buffer[j+11]=tr.origin.z
			count+=1
		group.buffer=buffer
		var node:MultiMeshInstance3D=group.node
		node.multimesh.buffer=buffer
		node.multimesh.visible_instance_count=count
		node.visible=count>0

func _material(key:String,texture:String,color:Color,rough:float=0.84,metal:float=0.0)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.resource_name="Castle_"+key
	m.albedo_color=color
	m.roughness=rough
	m.metallic=metal
	m.metallic_specular=0.38
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if not texture.is_empty() and ResourceLoader.exists(texture):m.albedo_texture=load(texture)
	mats[key]=m
	return m

func _emit(key:String,c:Color,energy:float)->void:
	var m:=_material(key,"",c,0.5)
	m.emission_enabled=true
	m.emission=c
	m.emission_energy_multiplier=energy
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode=BaseMaterial3D.CULL_DISABLED

func _init_materials()->void:
	var base:="res://assets/world/"
	_material("wall",base+"cathedral_AshMasonry.png",Color(0.66,0.59,0.62),0.91)
	_material("trim",base+"cathedral_CutLimestone.png",Color(0.93,0.83,0.67),0.84)
	_material("floor",base+"bridge_Cobble.png",Color(0.66,0.69,0.71),0.64)
	_material("dark",base+"cathedral_BlackSlate.png",Color(0.52,0.46,0.52),0.81)
	_material("iron",base+"house_Iron.png",Color(0.53,0.55,0.64),0.55,0.52)
	_material("wood",base+"house_Oak.png",Color(0.57,0.41,0.29),0.93)
	_material("brass",base+"potion_shop_Copper.png",Color(0.86,0.63,0.23),0.51,0.47)
	_material("fabric",base+"tower_Cloth.png",Color(0.57,0.07,0.10),0.94)
	_material("rug","",Color(0.25,0.021,0.035),0.98)
	_material("gold","",Color(0.65,0.43,0.14),0.69,0.40)
	var black:=_material("shadow","",Color(0.007,0.008,0.018),1.0)
	black.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	black.cull_mode=BaseMaterial3D.CULL_DISABLED
	_emit("fire",Color(1.0,0.30,0.045),1.9)
	_emit("fire_core",Color(1.0,0.76,0.23),2.2)
	_emit("glass_blue",Color(0.10,0.23,0.61),0.66)
	_emit("glass_violet",Color(0.31,0.11,0.53),0.70)
	_emit("glass_amber",Color(0.82,0.25,0.055),0.55)

func _st(mat:String)->SurfaceTool:
	if not batches.has(mat):
		var st:=SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(mats[mat])
		batches[mat]=st
	return batches[mat]

func _quad(mat:String,a:Vector3,b:Vector3,c:Vector3,d:Vector3,repeat_scale:float=0.48)->void:
	# UV mapped world-distance face so masonry blocks retain believable scale.
	var n:Vector3=(c-a).cross(b-a).normalized()
	var u:float=a.distance_to(b)*repeat_scale
	var v:float=a.distance_to(d)*repeat_scale
	var st:=_st(mat)
	var points:=[a,b,c,d]
	var uv:=[Vector2.ZERO,Vector2(u,0.0),Vector2(u,v),Vector2(0.0,v)]
	for k in [0,1,2,0,2,3]:
		st.set_uv(uv[k])
		st.set_normal(n)
		st.add_vertex(points[k])

func _tri(mat:String,a:Vector3,b:Vector3,c:Vector3)->void:
	var st:=_st(mat)
	var n:Vector3=(c-a).cross(b-a).normalized()
	var points:=[a,b,c]
	for k in range(3):
		st.set_normal(n)
		st.set_uv(Vector2(points[k].x+points[k].z,points[k].y)*0.5)
		st.add_vertex(points[k])

func _box(p:Vector3,size:Vector3,mat:String,rotation:Vector3=Vector3.ZERO,collide:bool=false,on_floor:bool=false)->void:
	var t:=Transform3D(Basis.from_euler(rotation),p)
	var d:=size*0.5
	var vv:=[Vector3(-d.x,-d.y,-d.z),Vector3(d.x,-d.y,-d.z),Vector3(d.x,d.y,-d.z),Vector3(-d.x,d.y,-d.z),Vector3(-d.x,-d.y,d.z),Vector3(d.x,-d.y,d.z),Vector3(d.x,d.y,d.z),Vector3(-d.x,d.y,d.z)]
	var faces:=[[0,1,2,3],[5,4,7,6],[4,0,3,7],[1,5,6,2],[3,2,6,7],[4,5,1,0]]
	for face in faces:
		_quad(mat,t*vv[face[0]],t*vv[face[1]],t*vv[face[2]],t*vv[face[3]])
	if collide:_collision_box(p,size,on_floor,rotation)

func _collision_box(p:Vector3,size:Vector3,on_floor:bool=false,rotation:Vector3=Vector3.ZERO)->void:
	var c:=CollisionShape3D.new()
	var shape:=BoxShape3D.new()
	shape.size=size
	c.shape=shape
	c.position=p
	c.rotation=rotation
	(floor_body if on_floor else wall_body).add_child(c)

func _cylinder(p:Vector3,top:float,bottom:float,height:float,mat:String,segments:int=12,rot:Vector3=Vector3.ZERO)->void:
	var t:=Transform3D(Basis.from_euler(rot),p)
	for i in range(segments):
		var a:=TAU*float(i)/segments
		var b:=TAU*float(i+1)/segments
		var v0:=Vector3(cos(a)*bottom,-height*0.5,sin(a)*bottom)
		var v1:=Vector3(cos(b)*bottom,-height*0.5,sin(b)*bottom)
		var v2:=Vector3(cos(b)*top,height*0.5,sin(b)*top)
		var v3:=Vector3(cos(a)*top,height*0.5,sin(a)*top)
		_quad(mat,t*v0,t*v1,t*v2,t*v3,1.0)
		_tri(mat,t*Vector3(0,height*0.5,0),t*v3,t*v2)
		_tri(mat,t*Vector3(0,-height*0.5,0),t*v1,t*v0)

func _beam(a:Vector3,b:Vector3,width:float,depth:float,mat:String,collide:bool=false)->void:
	var d:=b-a
	var p:=(a+b)*0.5
	var axis:=d.normalized()
	var z:=Vector3.FORWARD
	if absf(axis.dot(z))>0.9:z=Vector3.RIGHT
	var x:=axis.cross(z).normalized()
	var zz:=x.cross(axis).normalized()
	var basis:=Basis(x,axis,zz)
	_box(p,Vector3(width,d.length(),depth),mat,basis.get_euler(),collide)

func _arch_y(x:float,radius:float,spring:float,rise:float)->float:
	var a:=absf(x/radius)
	return spring+rise*sqrt(maxf(0.0,2.25-pow(a+0.5,2.0)))/sqrt(2.0)

func _arch_rib(z:float,r:float,spring:float,rise:float,thickness:float,depth:float,mat:String)->void:
	var segments:=20
	for j in range(segments):
		var a:=lerpf(-r,r,float(j)/segments)
		var b:=lerpf(-r,r,float(j+1)/segments)
		var p:=Vector3(a,_arch_y(a,r,spring,rise),z)
		var q:=Vector3(b,_arch_y(b,r,spring,rise),z)
		_beam(p,q,thickness,depth,mat)
		# Narrow carved inner line / voussoir rim.
		_beam(p+Vector3(0,-0.12,depth*0.51),q+Vector3(0,-0.12,depth*0.51),thickness*0.30,0.10,"trim")

func _vault(z0:float,z1:float,floor_y:float)->void:
	var r:=HALL_HALF
	var spring:=floor_y+8.4
	var rise:=4.2
	for j in range(24):
		var a:=lerpf(-r,r,float(j)/24.0)
		var b:=lerpf(-r,r,float(j+1)/24.0)
		var ya:=_arch_y(a,r,spring,rise)+0.18
		var yb:=_arch_y(b,r,spring,rise)+0.18
		_quad("wall",Vector3(a,ya,z0),Vector3(b,yb,z0),Vector3(b,yb,z1),Vector3(a,ya,z1),0.29)
	# Invisible collision ceiling slab above vaulted roof; camera/player cannot leave.
	_collision_box(Vector3(0,spring+rise+0.4,(z0+z1)*0.5),Vector3(r*2.1,0.7,absf(z0-z1)+0.5))

func _column(x:float,z:float,y:float,h:float)->void:
	# Bundled Gothic shaft, octagonal plinth, carved capitals, ashlar bands.
	_box(Vector3(x,y+0.14,z),Vector3(1.50,0.28,1.5),"dark")
	_box(Vector3(x,y+0.36,z),Vector3(1.25,0.16,1.25),"trim")
	_cylinder(Vector3(x,y+0.58,z),0.52,0.64,0.30,"trim",8)
	_cylinder(Vector3(x,y+h*0.5,z),0.45,0.49,h-1.1,"wall",16)
	for k in range(4):
		var a:=TAU*float(k)/4.0+PI/4.0
		_cylinder(Vector3(x+cos(a)*0.42,y+h*0.5,z+sin(a)*0.42),0.13,0.16,h-1.15,"trim",10)
	for yy in [y+1.0,y+h-0.9,y+h-0.56]:
		_cylinder(Vector3(x,yy,z),0.59,0.59,0.12,"dark",12)
	_cylinder(Vector3(x,y+h-0.42,z),0.71,0.54,0.28,"trim",8)
	_box(Vector3(x,y+h-0.19,z),Vector3(1.4,0.18,1.4),"trim")
	var c:=CollisionShape3D.new()
	var shape:=CylinderShape3D.new()
	shape.radius=0.71
	shape.height=h
	c.shape=shape
	c.position=Vector3(x,y+h*0.5,z)
	wall_body.add_child(c)

func _pointed_panel(r:float,spring:float,top:float)->ArrayMesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(22):
		var x:=lerpf(-r,r,float(i)/22.0)
		var xx:=lerpf(-r,r,float(i+1)/22.0)
		var y:=_arch_y(x,r,spring,top-spring)
		var yy:=_arch_y(xx,r,spring,top-spring)
		for v in [Vector3(x,0,0),Vector3(xx,0,0),Vector3(xx,yy,0),Vector3(x,0,0),Vector3(xx,yy,0),Vector3(x,y,0)]:
			st.set_uv(Vector2((v.x+r)/(2.0*r),v.y/top))
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func _panel(parent:Node3D,p:Vector3,r:float,spring:float,top:float,mat:String,yaw:float=0.0)->MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.mesh=_pointed_panel(r,spring,top)
	m.material_override=mats[mat]
	m.position=p
	m.rotation.y=yaw
	parent.add_child(m)
	return m

func _stained_window(x:float,z:float,y:float,side:float)->void:
	# Pointed leaded stained glass on interior wall, arched stone frame.
	var facing:=(-PI*0.5 if side>0.0 else PI*0.5)
	_panel(chamber,Vector3(x,y,z),1.15,2.15,3.66,"glass_blue",facing)
	for offset in [-0.44,0.42]:
		_panel(chamber,Vector3(x-side*0.022,y+0.24,z+offset),0.36,1.66,2.73,"glass_violet" if offset<0.0 else "glass_amber",facing)
	_box(Vector3(x-side*0.048,y+1.46,z),Vector3(0.09,2.93,0.095),"iron")
	_box(Vector3(x-side*0.06,y+1.34,z),Vector3(0.11,0.08,2.20),"iron")
	for i in range(14):
		var a:=lerpf(-1.20,1.20,float(i)/14)
		var b:=lerpf(-1.20,1.20,float(i+1)/14)
		_beam(Vector3(x-side*0.09,y+_arch_y(a,1.2,2.15,1.65),z+a),Vector3(x-side*0.09,y+_arch_y(b,1.2,2.15,1.65),z+b),0.17,0.15,"trim")
	for s in [-1.0,1.0]:
		_box(Vector3(x-side*0.08,y+1.12,z+s*1.19),Vector3(0.17,2.24,0.17),"trim")
	_box(Vector3(x-side*0.16,y-0.03,z),Vector3(0.35,0.17,2.7),"trim")

func _banner(x:float,z:float,y:float,side:float)->void:
	# Folded crimson hanging banner with gold hem, original eclipse insignia.
	var width:=1.34
	var h:=2.85
	var xx:=x-side*0.09
	for i in range(12):
		var a:float=lerpf(-width*0.5,width*0.5,float(i)/12)
		var b:float=lerpf(-width*0.5,width*0.5,float(i+1)/12)
		var pa:=xx-side*0.045*sin(float(i)*1.3)
		var pb:=xx-side*0.045*sin(float(i+1)*1.3)
		var ya:=y-h+0.37*absf(a)/(width*0.5)
		var yb:=y-h+0.37*absf(b)/(width*0.5)
		if side>0.0:_quad("fabric",Vector3(pa,ya,z+a),Vector3(pb,yb,z+b),Vector3(pb,y,z+b),Vector3(pa,y,z+a),0.6)
		else:_quad("fabric",Vector3(pb,yb,z+b),Vector3(pa,ya,z+a),Vector3(pa,y,z+a),Vector3(pb,y,z+b),0.6)
	_box(Vector3(x-side*0.12,y+0.07,z),Vector3(0.13,0.13,width+0.35),"brass")
	for t in [-1.0,1.0]:
		_cylinder(Vector3(x-side*0.12,y+0.07,z+t*(width*0.5+0.23)),0.10,0.10,0.19,"brass",8,Vector3(PI*0.5,0,0))
	# Golden eclipse emblem (a small raised ring from 18 relief segments).
	for i in range(18):
		var a:=TAU*float(i)/18
		var b:=TAU*float(i+1)/18
		var pa:=Vector3(x-side*0.18,y-1.13+0.38*sin(a),z+0.38*cos(a))
		var pb:=Vector3(x-side*0.18,y-1.13+0.38*sin(b),z+0.38*cos(b))
		_beam(pa,pb,0.041,0.042,"gold")

func _torch(p:Vector3,color:Color,energy:float=1.9)->void:
	_cylinder(p-Vector3(0,0.33,0),0.08,0.055,0.57,"wood",8)
	_cylinder(p-Vector3(0,0.05,0),0.18,0.11,0.19,"iron",9)
	_cylinder(p+Vector3(0,0.02,0),0.22,0.19,0.09,"brass",10)
	var f:=Node3D.new()
	f.position=p+Vector3.UP*0.20
	chamber.add_child(f)
	for i in range(3):
		var mi:=MeshInstance3D.new()
		var c:=CylinderMesh.new()
		c.top_radius=0.012
		c.bottom_radius=0.16-float(i)*0.023
		c.height=0.39+float(i)*0.11
		c.radial_segments=7
		c.rings=1
		mi.mesh=c
		mi.material_override=mats["fire_core" if i==1 else "fire"]
		mi.position=Vector3(0.057*sin(float(i)*2.0),float(i)*0.055,0.044*cos(float(i)*2.0))
		mi.rotation.z=0.17*sin(float(i)*2.0)
		mi.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.add_child(mi)
	flame_nodes.append(f)
	var l:=OmniLight3D.new()
	l.position=p+Vector3.UP*0.36
	l.light_color=color
	l.light_energy=energy
	l.omni_range=9.6
	l.omni_attenuation=1.3
	l.shadow_enabled=false
	l.set_meta("energy",energy)
	chamber.add_child(l)
	torches.append(l)

func _floor_mat(z0:float,z1:float,y:float,half:float)->void:
	var length:=absf(z0-z1)
	_box(Vector3(0,y-0.23,(z0+z1)*0.5),Vector3(half*2.0,0.46,length),"floor",Vector3.ZERO,true,true)
	# Long stone aisle inlays and richly colored runner, noncolliding.
	_box(Vector3(0,y+0.015,(z0+z1)*0.5),Vector3(3.25,0.028,length-1.1),"rug")
	for s in [-1.0,1.0]:
		_box(Vector3(s*1.59,y+0.035,(z0+z1)*0.5),Vector3(0.055,0.036,length-1.0),"gold")
		_box(Vector3(s*4.53,y+0.012,(z0+z1)*0.5),Vector3(0.15,0.02,length),"dark")
		_box(Vector3(s*(half-0.26),y+0.025,(z0+z1)*0.5),Vector3(0.49,0.05,length),"trim")

func _sidewalls(z0:float,z1:float,y:float,h:float)->void:
	var length:=absf(z0-z1)
	for s in [-1.0,1.0]:
		var x:float=s*(HALL_HALF+0.45)
		_box(Vector3(x,y+h*0.5,(z0+z1)*0.5),Vector3(0.85,h,length),"wall",Vector3.ZERO,true)
		for y0 in [0.18,0.48,3.9,7.9]:
			_box(Vector3(s*(HALL_HALF-0.08),y+y0,(z0+z1)*0.5),Vector3(0.21,0.18,length),"trim")
		for zz in range(int(ceilf(z1))+4,int(floorf(z0))-3,8):
			var z:=float(zz)
			_stained_window(s*(HALL_HALF-0.03),z,y+3.0,s)
			_banner(s*(HALL_HALF-0.13),z+3.0,y+5.8,s)

func _endwall(z:float,y:float,h:float,half:float)->void:
	var doorway:=2.45
	var width:=half-doorway
	for s in [-1.0,1.0]:
		_box(Vector3(s*(doorway+width*0.5),y+h*0.5,z),Vector3(width,h,0.85),"wall",Vector3.ZERO,true)
	_box(Vector3(0,y+7.95,z),Vector3(doorway*2.0,3.3,0.86),"wall",Vector3.ZERO,true)
	_arch_rib(z+0.45,doorway,y+3.8,2.62,0.55,0.85,"trim")
	for s in [-1.0,1.0]:
		_box(Vector3(s*doorway,y+1.9,z+0.43),Vector3(0.53,3.8,0.65),"trim")
		_box(Vector3(s*doorway,y+0.21,z+0.43),Vector3(0.75,0.43,0.82),"dark")

func _grand_hall()->void:
	_floor_mat(Z_FRONT,Z_STAIR_BASE,LOWER_Y,HALL_HALF)
	_sidewalls(Z_FRONT,Z_STAIR_BASE,LOWER_Y,9.6)
	_vault(Z_FRONT,Z_STAIR_BASE,LOWER_Y)
	_endwall(Z_FRONT,LOWER_Y,9.6,HALL_HALF)
	var title:=Label3D.new()
	title.text="GRAND GATE · EXIT"
	title.double_sided=false
	title.modulate=Color(1.0,0.77,0.38)
	title.font_size=38
	title.pixel_size=0.009
	title.outline_size=6
	title.rotation.y=PI
	title.position=Vector3(0,3.4,Z_FRONT-0.54)
	chamber.add_child(title)
	var entrance:=Label3D.new()
	entrance.text="OBSIDIAN KEEP"
	entrance.double_sided=false
	entrance.modulate=Color(1.0,0.77,0.38)
	entrance.font_size=38
	entrance.pixel_size=0.0085
	entrance.outline_size=6
	entrance.position=Vector3(0,3.4,Z_FRONT+.62)
	chamber.add_child(entrance)
	for zz in [1.5,-7.4,-16.3,-25.0]:
		var z:float=zz
		_arch_rib(z,HALL_HALF,LOWER_Y+8.4,4.2,0.36,0.58,"dark")
		_arch_rib(z,5.65,LOWER_Y+6.25,3.0,0.49,0.75,"trim")
		for s in [-1.0,1.0]:
			_column(s*5.65,z,LOWER_Y,6.3)
			_torch(Vector3(s*5.65,LOWER_Y+2.9,z+0.58),Color(1.0,0.47,0.15),2.15)
	# Arcade ribs connect column runs longitudinally.
	for side in [-1.0,1.0]:
		for zmid in [-2.9,-11.85,-20.7]:
			for j in range(17):
				var a:float=lerpf(-4.35,4.35,float(j)/17.0)
				var b:float=lerpf(-4.35,4.35,float(j+1)/17.0)
				var pa:=Vector3(side*5.65,_arch_y(a,4.35,LOWER_Y+5.95,2.0),zmid+a)
				var pb:=Vector3(side*5.65,_arch_y(b,4.35,LOWER_Y+5.95,2.0),zmid+b)
				_beam(pa,pb,0.32,0.44,"trim")
	# Relief plinths and iron braziers adjacent to walls (not in aisle).
	for s in [-1.0,1.0]:
		for z in [-5.0,-21.0]:
			_box(Vector3(s*8.28,LOWER_Y+0.36,z),Vector3(1.16,0.72,1.16),"dark",Vector3.ZERO,true)
			_cylinder(Vector3(s*8.28,LOWER_Y+1.03,z),0.46,0.25,0.60,"iron",12)
			_torch(Vector3(s*8.28,LOWER_Y+1.48,z),Color(1.0,0.38,0.12),1.8)

func _approach_y(z:float)->float:
	return lerpf(approach_start_y,LOWER_Y,clampf((Z_APPROACH-z)/(Z_APPROACH-Z_FRONT),0.0,1.0))

func _front_approach()->void:
	# Solid continuous walk-on stone threshold, not a teleport or a step.
	# World slope starts below old mesh at z~-205.4, then reaches hall y
	# exactly at z=-208.34; floor mask 7 keeps rider/camera ground consistent.
	var half:=2.60
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a:=Vector3(-half,approach_start_y,Z_APPROACH)
	var b:=Vector3(half,approach_start_y,Z_APPROACH)
	var c:=Vector3(half,LOWER_Y,Z_FRONT)
	var d:=Vector3(-half,LOWER_Y,Z_FRONT)
	for v in [a,c,b,a,d,c]:st.add_vertex(v)
	var collider:=CollisionShape3D.new()
	var shape:=st.commit().create_trimesh_shape()
	shape.backface_collision=true
	collider.shape=shape
	floor_body.add_child(collider)
	_quad("floor",a,d,c,b)
	# Edge trim is visual-only and settles into the existing courtyard.
	for side in [-1.0,1.0]:
		var x:float=side*half
		_quad("trim",Vector3(x,approach_start_y,Z_APPROACH),Vector3(x,approach_start_y-0.12,Z_APPROACH),Vector3(x,LOWER_Y-0.12,Z_FRONT),Vector3(x,LOWER_Y,Z_FRONT))

func _grand_staircase()->void:
	# Real smooth 15.5-degree floor ramp; visible individual stone treads
	# align exactly with the ramp, avoiding player capsule snag at each riser.
	var length:=Z_STAIR_BASE-Z_STAIR_TOP
	var steps:=25
	var rise:=(UPPER_Y-LOWER_Y)/steps
	var tread:=length/steps
	for i in range(steps):
		var z:=Z_STAIR_BASE-(float(i)+0.5)*tread
		var yy:=LOWER_Y+float(i+1)*rise
		_box(Vector3(0.0,yy-0.20,z),Vector3(STAIR_HALF*2.0,0.40,tread+0.019),"floor")
		_box(Vector3(0,yy-0.028,z+tread*0.44),Vector3(STAIR_HALF*2.03,0.055,0.105),"trim")
		_box(Vector3(0,yy+0.015,z),Vector3(3.2,0.028,tread+0.01),"rug")
	# Mesh concave ramp, exact floor-height relation, mask 1+2+4.
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a:=Vector3(-STAIR_HALF,LOWER_Y,Z_STAIR_BASE)
	var b:=Vector3(STAIR_HALF,LOWER_Y,Z_STAIR_BASE)
	var c:=Vector3(STAIR_HALF,UPPER_Y,Z_STAIR_TOP)
	var d:=Vector3(-STAIR_HALF,UPPER_Y,Z_STAIR_TOP)
	for v in [a,c,b,a,d,c]:st.add_vertex(v)
	var ramp_mesh:=st.commit()
	var cshape:=CollisionShape3D.new()
	var ramp:=ramp_mesh.create_trimesh_shape()
	ramp.backface_collision=true
	cshape.shape=ramp
	floor_body.add_child(cshape)
	for s in [-1.0,1.0]:
		# Continuous heavy balustrade slope and side walls; stairs are wide
		# enough to dodge-roll and fight without clipping furniture.
		var a0:=Vector3(s*(STAIR_HALF+0.27),LOWER_Y+0.55,Z_STAIR_BASE)
		var b0:=Vector3(s*(STAIR_HALF+0.27),UPPER_Y+0.55,Z_STAIR_TOP)
		_beam(a0,b0,1.26,0.64,"wall",true)
		_beam(a0+Vector3.UP*0.74,b0+Vector3.UP*0.74,0.19,0.82,"trim",true)
		for i in range(6):
			var t:=float(i)/5.0
			var p:=a0.lerp(b0,t)
			_box(p+Vector3.UP*0.36,Vector3(0.82,1.47,0.83),"trim",Vector3.ZERO,true)
			if i%2==0:_torch(p+Vector3.UP*1.24,Color(1.0,0.51,0.17),1.95)
		_box(Vector3(s*7.2,LOWER_Y+4.75,(Z_STAIR_BASE+Z_STAIR_TOP)*0.5),Vector3(5.0,9.5,length),"wall",Vector3.ZERO,true)
	# Full vaulted stair corridor; high enough for the following camera.
	_box(Vector3(0,UPPER_Y+5.5,(Z_STAIR_BASE+Z_STAIR_TOP)*0.5),Vector3(STAIR_HALF*2.0+1.0,0.6,length),"wall",Vector3.ZERO,true)
	_arch_rib(Z_STAIR_BASE,STAIR_HALF+0.25,LOWER_Y+4.2,2.7,0.50,0.72,"trim")
	_arch_rib(Z_STAIR_TOP,STAIR_HALF+0.2,UPPER_Y+3.1,2.1,0.45,0.68,"trim")

func _throne_gallery()->void:
	_floor_mat(Z_STAIR_TOP,Z_REAR,UPPER_Y,HALL_HALF)
	_sidewalls(Z_STAIR_TOP,Z_REAR,UPPER_Y,9.6)
	_vault(Z_STAIR_TOP,Z_REAR,UPPER_Y)
	_endwall(Z_REAR,UPPER_Y,9.6,HALL_HALF)
	# Private keep: no rear passage, no bypass road. Seal former aperture with actual stone and collision.
	_box(Vector3(0,UPPER_Y+3.25,Z_REAR),Vector3(4.95,6.5,0.88),"wall",Vector3.ZERO,true)
	var title:=Label3D.new()
	title.text="PRIVATE SANCTUARY"
	title.double_sided=false
	title.font_size=36
	title.pixel_size=0.009
	title.outline_size=6
	title.modulate=Color(1.0,0.77,0.36)
	title.position=Vector3(0,UPPER_Y+3.2,Z_REAR+0.63)
	chamber.add_child(title)
	for zz in [-50.0,-60.2,-71.5]:
		var z:float=zz
		_arch_rib(z,HALL_HALF,UPPER_Y+8.4,4.2,0.40,0.61,"trim")
		for s in [-1.0,1.0]:
			_column(s*7.35,z,UPPER_Y,7.9)
			_torch(Vector3(s*7.35,UPPER_Y+3.1,z+0.62),Color(0.70,0.23,1.0) if z<-69.0 else Color(1.0,0.45,0.13),2.25)
	# Raised stone throne and carved seat on dais to one side, clear
	# central arena for boss combat and open exit behind.
	var x:=0.0
	var z:=-74.6
	# Large dais visually offset into rear side bays, not on the travel lane.
	for s in [-1.0,1.0]:
		_box(Vector3(s*4.95,UPPER_Y+0.23,z),Vector3(3.8,0.46,3.35),"dark",Vector3.ZERO,true)
		_box(Vector3(s*4.95,UPPER_Y+0.52,z),Vector3(3.25,0.19,2.95),"trim",Vector3.ZERO,true)
		var sx:float=s*4.95
		_box(Vector3(sx,UPPER_Y+0.92,z-0.24),Vector3(1.84,0.67,1.55),"wall",Vector3.ZERO,true)
		_box(Vector3(sx,UPPER_Y+1.35,z-0.24),Vector3(1.8,0.19,1.36),"fabric")
		_box(Vector3(sx,UPPER_Y+2.44,z-0.90),Vector3(1.93,2.2,0.36),"dark",Vector3.ZERO,true)
		_box(Vector3(sx,UPPER_Y+2.28,z-0.68),Vector3(1.45,1.78,0.15),"fabric")
		for a in [-1.0,1.0]:
			_cylinder(Vector3(sx+a*0.98,UPPER_Y+2.08,z-0.89),0.12,0.17,2.85,"gold",8)
			_box(Vector3(sx+a*0.95,UPPER_Y+1.58,z-0.19),Vector3(0.23,0.23,1.4),"brass")
		_arch_rib(z-0.66,0.91,UPPER_Y+3.2,0.72,0.16,0.26,"gold")
	# Arena's gold eclipse sigil, drawn on the actual walkable stone floor.
	for i in range(48):
		var a:=TAU*float(i)/48.0
		var b:=TAU*float(i+1)/48.0
		var p:=Vector3(4.45*cos(a),UPPER_Y+0.051,-66.4+4.45*sin(a))
		var q:=Vector3(4.45*cos(b),UPPER_Y+0.051,-66.4+4.45*sin(b))
		_beam(p,q,0.07,0.035,"gold")
		var p2:=Vector3(3.98*cos(a),UPPER_Y+0.05,-66.4+3.98*sin(a))
		var q2:=Vector3(3.98*cos(b),UPPER_Y+0.05,-66.4+3.98*sin(b))
		_beam(p2,q2,0.035,0.029,"gold")
	# Blue rose window behind altar and additional wall sconces.
	_panel(chamber,Vector3(0,UPPER_Y+5.9,Z_REAR+0.46),1.34,1.35,2.8,"glass_violet",0.0)
	for s in [-1.0,1.0]:
		_torch(Vector3(s*3.7,UPPER_Y+1.7,-73.0),Color(0.36,0.22,1.0),2.8)
		_cylinder(Vector3(s*3.7,UPPER_Y+0.63,-73.0),0.28,0.38,1.25,"dark",10)
	var ambient:=OmniLight3D.new()
	ambient.position=Vector3(0,UPPER_Y+5.0,-65.5)
	ambient.light_color=Color(0.61,0.43,1.0)
	ambient.light_energy=2.0
	ambient.omni_range=16.5
	ambient.shadow_enabled=false
	ambient.set_meta("energy",2.0)
	chamber.add_child(ambient)
	torches.append(ambient)

func _private_furnishings()->void:
	# Private home furnishings deliberately remain in side alcoves.
	# The original central hall/stair routes and former boss waypoint stay clear.
	var y:=UPPER_Y
	var bed:=Vector3(-5.1,y,-55.7)
	_box(bed+Vector3.UP*0.36,Vector3(2.7,0.69,6.2),"wood",Vector3.ZERO,true)
	_box(bed+Vector3.UP*0.76,Vector3(2.58,0.34,5.95),"fabric")
	_box(bed+Vector3(0,0.98,2.18),Vector3(2.18,0.21,1.20),"trim")
	_box(bed+Vector3(0,1.07,3.18),Vector3(2.88,1.72,0.38),"wood",Vector3.ZERO,true)
	_box(bed+Vector3(0,0.67,-3.13),Vector3(2.88,0.84,0.42),"wood")
	for x in [-1.22,1.22]:
		for z in [-2.85,2.85]:
			_cylinder(bed+Vector3(x,1.13,z),.13,.17,2.24,"brass",8)
	# Desk and sturdy chest opposite the private sleeping bench.
	var desk:=Vector3(5.3,y,-55.4)
	_box(desk+Vector3.UP*.93,Vector3(2.53,.25,3.7),"wood",Vector3.ZERO,true)
	for x in [-1.04,1.04]:
		for z in [-1.57,1.57]:
			_box(desk+Vector3(x,.44,z),Vector3(.19,.88,.28),"wood",Vector3.ZERO,true)
	_box(desk+Vector3(.29,1.12,.3),Vector3(.76,.15,1.0),"trim")
	_torch(desk+Vector3(.55,1.62,-1.15),Color(1,.55,.21),1.6)
	var chest:=Vector3(5.12,y,-59.3)
	_box(chest+Vector3.UP*.39,Vector3(2.0,.78,2.22),"wood",Vector3.ZERO,true)
	_box(chest+Vector3.UP*.84,Vector3(2.07,.16,2.29),"wood")
	for x in [-.68,.68]:
		_box(chest+Vector3(x,.83,0),Vector3(.16,.18,2.37),"iron")
	_box(chest+Vector3(0,.51,1.13),Vector3(.37,.36,.12),"brass")

func _rear_y(z:float)->float:
	var t:=clampf((Z_REAR-z)/(Z_REAR-REAR_RAMP_END),0.0,1.0)
	return lerpf(UPPER_Y,exit_floor,t)

func _rear_walkway()->void:
	# A real ramp behind the Postern Gate descends to the outdoor kingdom.
	# Matching start/end heights avoid both hidden teleport and abrupt drop.
	var steps:=22
	var len0:float=Z_REAR-REAR_RAMP_END
	var tread:=len0/steps
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(steps):
		var za:=Z_REAR-float(i)*tread
		var zb:=za-tread
		var ya:=_rear_y(za)
		var yb:=_rear_y(zb)
		var a:=Vector3(-2.75,ya,za)
		var b:=Vector3(2.75,ya,za)
		var c:=Vector3(2.75,yb,zb)
		var d:=Vector3(-2.75,yb,zb)
		_quad("floor",a,d,c,b)
		for v in [a,c,b,a,d,c]:st.add_vertex(v)
		for side in [-1.0,1.0]:
			_beam(Vector3(side*2.95,ya+0.35,za),Vector3(side*2.95,yb+0.35,zb),0.55,0.52,"wall",true)
			_beam(Vector3(side*2.95,ya+0.74,za),Vector3(side*2.95,yb+0.74,zb),0.18,0.60,"trim")
	var shp:=CollisionShape3D.new()
	var ramp:=st.commit().create_trimesh_shape()
	ramp.backface_collision=true
	shp.shape=ramp
	floor_body.add_child(shp)

func _finalize_batches()->void:
	# Only one ArrayMesh per material for the entire compact keep; mesh
	# collision is independent. Large surfaces use tiled original textures.
	for key in batches:
		var st:SurfaceTool=batches[key]
		var m:=MeshInstance3D.new()
		m.name="CastleBatch_"+str(key)
		m.mesh=st.commit()
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		chamber.add_child(m)
	batches.clear()
