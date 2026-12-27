extends SubViewportContainer
## Live, real gameplay mesh and skeleton in a dedicated lightweight viewport.
## Selector-only GLBs preserve body/gear/skin/idle but omit every unused
## gameplay clip. Instances cache for instant swapping and only one animates.
const CLASS_ASSETS={"swordsman":"hero_rigged","fallen_knight":"fallen_knight","mage":"mage","elf":"elf","dwarf":"dwarf"}
class PreviewActor extends Node3D:
	var visual:Node3D
	var animation:AnimationPlayer
	var skeleton:Skeleton3D
	func configure(scene:PackedScene,_body_class:String)->void:
		visual=scene.instantiate() as Node3D
		add_child(visual)
		if _body_class=="fallen_knight":preload("res://combat/fallen_finish_v101.gd").apply(visual)
		var animations:=visual.find_children("*","AnimationPlayer",true,false)
		var skeletons:=visual.find_children("*","Skeleton3D",true,false)
		if not animations.is_empty():animation=animations[0] as AnimationPlayer
		if not skeletons.is_empty():skeleton=skeletons[0] as Skeleton3D
		var folded:=visual.find_child("CampfireFoldedCloak",true,false)
		if folded is Node3D:folded.hide()
		# Display equipped gameplay gear, not a separate portrait prop.
		var sheath:=visual.find_child("SheathedSword",true,false)
		var sword:=visual.find_child("Sword",true,false)
		if sheath is Node3D and sword is Node3D:sheath.hide();sword.show()
		if is_instance_valid(animation):
			var clips:=animation.get_animation_list()
			for key in clips:
				if key.to_lower().contains("idle_neutral"):
					animation.get_animation(key).loop_mode=Animation.LOOP_LINEAR
					animation.play(key)
					animation.advance(0)
					break
	func has_skeleton()->bool:
		return is_instance_valid(skeleton)
var viewport:SubViewport
var stage:Node3D
var camera:Camera3D
var actor:Node3D
var model_key:=""
var elapsed:=0.0
var orbit_yaw:=PI+0.18
var visual_yaw:=PI+0.18
var dragging:=false
var touch_index:=-1
var last_drag_time:=0.0
var cache:Dictionary={}
var requests:Dictionary={}
var warm_order:Array[String]=["swordsman","mage","elf","dwarf"]
var selector_active:=false
var root_3d_previous:=false
var last_switch_usec:=0
var cache_hits:=0
var built_count:=0
var gameplay_released:bool=false

func _ready()->void:
	mouse_filter=Control.MOUSE_FILTER_STOP
	stretch=true
	viewport=SubViewport.new()
	viewport.own_world_3d=true
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	viewport.msaa_3d=Viewport.MSAA_DISABLED
	# Render target is independent of the 3D world. Full-resolution HUD remains
	# readable at any device resolution.
	viewport.size=Vector2i(448,348)
	add_child(viewport)
	stage=Node3D.new()
	viewport.add_child(stage)
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("#0c0d10")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("#b7b7ba")
	env.environment.ambient_light_energy=.45
	stage.add_child(env)
	var key_light:=_light(Vector3(3,4,4),Color("#f8e4ce"),1.8)
	key_light.shadow_enabled=true
	key_light.light_cull_mask=1
	_light(Vector3(-4,2,3),Color("#b8c8e1"),.72).light_cull_mask=1
	_light(Vector3(0,3,-5),Color("#dcad69"),1.20).light_cull_mask=1
	_light(Vector3(2,2,4),Color("#d4c3aa"),.38).light_cull_mask=2
	_make_arch_stage()
	camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE
	camera.fov=31.8
	stage.add_child(camera)
	camera.position=Vector3(0,1.55,5.65)
	camera.look_at(Vector3(0,1.28,0))
	camera.current=true
	visibility_changed.connect(_sync_visibility)
	# Request resources concurrently on the menu, not on each touch.
	for key in warm_order:
		var path:=_asset_path(key)
		if ResourceLoader.exists(path):
			var error:=ResourceLoader.load_threaded_request(path,"PackedScene",true)
			if error==OK:requests[key]=path
	set_process(true)

func _asset_path(key:String)->String:
	# Preview models are exact gameplay meshes with just the idle clip.
	# All four independently authored models use this stable path.
	var name_:String=str(CLASS_ASSETS[key])
	for candidate in [
		"res://assets/actors/player_v22/previews/"+name_+".glb",
		"res://assets/actors/player_v22/"+name_+".glb",
		"res://assets/actors/previews/"+name_+".glb",
		"res://assets/actors/"+name_+".glb"]:
		if ResourceLoader.exists(candidate):return candidate
	return "res://assets/actors/"+name_+".glb"

func _light(p:Vector3,c:Color,e:float)->DirectionalLight3D:
	var light:=DirectionalLight3D.new()
	light.light_color=c;light.light_energy=e
	stage.add_child(light);light.position=p;light.look_at(Vector3(0,1,0))
	return light

func _material(color:Color,roughness:float=.87,metallic:float=.0)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=color;m.roughness=roughness;m.metallic=metallic
	return m

func _block(pos:Vector3,dimensions:Vector3,m:Material,angle:float=0.0)->void:
	var part:=MeshInstance3D.new()
	var mesh:=BoxMesh.new();mesh.size=dimensions
	part.mesh=mesh;part.material_override=m;part.layers=2;part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(part);part.position=pos;part.rotation.z=angle

func _cylinder(pos:Vector3,top:float,bottom:float,height:float,m:Material)->void:
	var part:=MeshInstance3D.new()
	var mesh:=CylinderMesh.new()
	mesh.top_radius=top;mesh.bottom_radius=bottom;mesh.height=height;mesh.radial_segments=48
	part.mesh=mesh;part.material_override=m;part.layers=3
	stage.add_child(part);part.position=pos

func _make_arch_stage()->void:
	# Original compact medieval stone alcove. Geometry is tiny and the
	# quiet lighting makes the actual armor silhouette the focus.
	var floor_mat:=_material(Color("#2c3034"),.95)
	floor_mat.albedo_texture=preload("res://assets/pbr/cobblestone_floor_04_diff.jpg")
	floor_mat.normal_enabled=true
	floor_mat.normal_texture=preload("res://assets/pbr/cobblestone_floor_04_nor_gl.jpg")
	floor_mat.normal_scale=.48
	floor_mat.uv1_triplanar=true
	floor_mat.uv1_scale=Vector3.ONE*.78
	var edge_mat:=_material(Color("#423b30"),.89,.18)
	var stone_dark:=_material(Color("#25282b"),.96)
	stone_dark.albedo_texture=preload("res://assets/pbr/castle_brick_01_diff.jpg")
	stone_dark.normal_enabled=true
	stone_dark.normal_texture=preload("res://assets/pbr/castle_brick_01_nor_gl.jpg")
	stone_dark.normal_scale=.6
	stone_dark.uv1_triplanar=true;stone_dark.uv1_scale=Vector3.ONE*.75
	var stone_light:=stone_dark.duplicate() as StandardMaterial3D
	stone_light.albedo_color=Color("#323539")
	var stone_trim:=stone_dark.duplicate() as StandardMaterial3D
	stone_trim.albedo_color=Color("#46413a")
	_cylinder(Vector3(0,-.12,0),1.18,1.24,.22,floor_mat)
	_cylinder(Vector3(0,-.245,0),1.26,1.31,.05,edge_mat)
	_cylinder(Vector3(0,-.31,0),1.31,1.33,.09,stone_dark)
	# Background floor slab below the plinth, enclosing the set.
	_block(Vector3(0,-.43,-.7),Vector3(7,.2,6),stone_dark)
	for side in [-1.0,1.0]:
		var x:float=2.35*side
		_block(Vector3(x,1.47,-2.55),Vector3(1.45,3.7,.18),stone_dark)
	_block(Vector3(0,3.47,-2.55),Vector3(3.5,.8,.18),stone_dark)
	# Two weathered piers and radial arch voussoirs. The opening is dark
	# and unobstructed so the character doesn't disappear into the backdrop.
	for side in [-1.0,1.0]:
		var x:float=1.34*side
		_block(Vector3(x,.02,-1.8),Vector3(.58,.26,.58),stone_trim)
		for i in range(5):
			_block(Vector3(x,.33+i*.31,-1.8),Vector3(.43,.297,.45),stone_dark if i%2==0 else stone_light)
		_block(Vector3(x,1.92,-1.8),Vector3(.58,.17,.6),stone_trim)
	# Contiguous wedge-shaped arch stones, each with a narrow mortar seam.
	for i in 14:
		var step:=PI/14.0
		var a:=step*i+.008
		var b:=step*(i+1)-.008
		var vertices:=PackedVector3Array()
		for z in [-2.05,-1.61]:
			for radius in [1.08,1.43]:
				for angle in [a,b]:
					vertices.append(Vector3(cos(angle)*radius,1.96+sin(angle)*radius,z))
		var sides:=[0,1,3,2,4,6,7,5,0,4,5,1,2,3,7,6,0,2,6,4,1,5,7,3]
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in range(0,sides.size(),4):
			for k in [0,1,2,0,2,3]:
				var v:Vector3=vertices[sides[j+k]]
				st.set_uv(Vector2(v.x,v.y));st.add_vertex(v)
		st.generate_normals()
		var wedge:=MeshInstance3D.new()
		wedge.mesh=st.commit();wedge.material_override=stone_dark if i%2 else stone_light
		wedge.layers=2;wedge.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;stage.add_child(wedge)
	# A shader-generated muted haze has no source texture or copied art.
	var bg:=MeshInstance3D.new()
	var quad:=QuadMesh.new();quad.size=Vector2(6,5)
	bg.mesh=quad
	var shader:=Shader.new()
	shader.code="""shader_type spatial;
render_mode unshaded,cull_disabled;
void fragment() {
 vec2 p=UV-vec2(0.5,0.43);
 float glow=exp(-dot(p*vec2(1.5,1.0),p*vec2(1.5,1.0))*12.0);
 float grain=fract(sin(dot(UV*1080.0,vec2(12.9898,78.233)))*43758.5453);
 ALBEDO=vec3(.035,.037,.043)+vec3(.11,.083,.054)*glow+grain*.007;
}
"""
	var mat:=ShaderMaterial.new();mat.shader=shader;bg.material_override=mat
	stage.add_child(bg);bg.position=Vector3(0,1.35,-2.8)


func _sync_visibility()->void:
	var shown:=is_visible_in_tree()
	if viewport:viewport.render_target_update_mode=SubViewport.UPDATE_WHEN_VISIBLE if shown else SubViewport.UPDATE_DISABLED
	# The opaque selector does not need the expensive 9.6 km 3D world rendered
	# behind it. Disable only the parent viewport; this preview owns its world.
	var main_view:=get_viewport()
	if shown and not selector_active:
		root_3d_previous=main_view.disable_3d
		main_view.disable_3d=true
		selector_active=true
	elif not shown and selector_active:
		main_view.disable_3d=root_3d_previous
		selector_active=false
	set_process(shown or not warm_order.is_empty())
	for value in cache.values():
		value.process_mode=Node.PROCESS_MODE_INHERIT if shown and value==actor else Node.PROCESS_MODE_DISABLED
	if not shown:dragging=false;touch_index=-1

func _gui_input(event:InputEvent)->void:
	if event is InputEventScreenTouch:
		if event.pressed and touch_index<0:
			touch_index=event.index;dragging=true
		elif event.index==touch_index and not event.pressed:
			touch_index=-1;dragging=false
		accept_event()
	elif event is InputEventScreenDrag and event.index==touch_index:
		orbit_yaw+=event.relative.x*.014;last_drag_time=elapsed;accept_event()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if touch_index<0:dragging=event.pressed
		accept_event()
	elif event is InputEventMouseMotion and dragging and touch_index<0:
		orbit_yaw+=event.relative.x*.014;last_drag_time=elapsed;accept_event()

func _build_actor(key:String,packed:PackedScene)->Node3D:
	if is_instance_valid(cache.get(key)):return cache[key]
	var fresh:=PreviewActor.new()
	stage.add_child(fresh)
	fresh.configure(packed,key)
	# Stable camera fit uses real bounds; excludes stowed blade, seated cloak.
	var bounds:=AABB()
	var first:=true
	for child in fresh.find_children("*","MeshInstance3D",true,false):
		var m:=child as MeshInstance3D
		if not m.mesh or not m.is_visible_in_tree():continue
		var box:AABB=m.global_transform*m.get_aabb()
		if first:bounds=box;first=false
		else:bounds=bounds.merge(box)
	if not first and bounds.size.y>.01:
		var scale_factor:=minf(2.52/bounds.size.y,2.44/maxf(.1,maxf(bounds.size.x,bounds.size.z)))
		if key=="dwarf":scale_factor*=.92
		fresh.scale=Vector3.ONE*scale_factor
		fresh.visual.position+=Vector3(-bounds.get_center().x,-bounds.position.y,-bounds.get_center().z)
	fresh.hide();fresh.process_mode=Node.PROCESS_MODE_DISABLED
	cache[key]=fresh
	warm_order.erase(key)
	built_count+=1
	return fresh

func show_class(key:String)->void:
	if not viewport or not CLASS_ASSETS.has(key):return
	var start:=Time.get_ticks_usec()
	if model_key==key and is_instance_valid(actor):return
	if is_instance_valid(actor):actor.hide();actor.process_mode=Node.PROCESS_MODE_DISABLED
	if cache.has(key):
		actor=cache[key];cache_hits+=1
	else:
		var path:=_asset_path(key)
		var scene:PackedScene
		if requests.has(key):
			# Cold-load only if player opens instantly. The next choices use resident instances.
			scene=ResourceLoader.load_threaded_get(path) as PackedScene
			requests.erase(key)
		else:scene=load(path) as PackedScene
		if not scene:return
		actor=_build_actor(key,scene)
	model_key=key
	elapsed=0
	orbit_yaw=PI+float({"swordsman":-.66,"fallen_knight":-.66,"mage":.16,"elf":-.32,"dwarf":-.35}.get(key,.18))
	visual_yaw=orbit_yaw
	actor.rotation.y=visual_yaw
	last_drag_time=0
	actor.show()
	_sync_visibility()
	last_switch_usec=Time.get_ticks_usec()-start

func release_for_gameplay()->void:
	# The menu's independently rigged preview scenes are not the live
	# player. Free them instead of keeping five meshes/skins/textures in
	# RAM throughout Android gameplay. Drain only completed background
	# resource requests; never block an actual start on an unused preview.
	gameplay_released=true
	for preview in cache.values():
		if is_instance_valid(preview):preview.queue_free()
	cache.clear();actor=null;model_key=""
	warm_order.clear()
	set_process(not requests.is_empty())

func resume_menu()->void:
	if not gameplay_released:return
	gameplay_released=false
	warm_order=["swordsman","mage","elf","dwarf"]
	for key in warm_order:
		if requests.has(key):continue
		var path:=_asset_path(key)
		if ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path,"PackedScene",true)==OK:requests[key]=path
	set_process(true)

func _process(delta:float)->void:
	if gameplay_released:
		for key in requests.keys():
			var status:=ResourceLoader.load_threaded_get_status(requests[key])
			if status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:continue
			if status==ResourceLoader.THREAD_LOAD_LOADED:ResourceLoader.load_threaded_get(requests[key])
			requests.erase(key)
		if requests.is_empty():set_process(false)
		return

	# Build one finished asynchronous request per frame; hidden instances
	# do not render, skin, tick animation or allocate on repeated taps.
	if not warm_order.is_empty():
		for key in warm_order:
			if requests.has(key) and ResourceLoader.load_threaded_get_status(requests[key])==ResourceLoader.THREAD_LOAD_LOADED:
				var scene:=ResourceLoader.load_threaded_get(requests[key]) as PackedScene
				requests.erase(key)
				if scene:_build_actor(key,scene)
				break
	if not selector_active or not is_instance_valid(actor):
		if warm_order.is_empty():set_process(false)
		return
	elapsed+=delta
	if not dragging and elapsed-last_drag_time>2.0:orbit_yaw+=delta*.18
	# Frame-rate-independent smooth damping tracks the swipe without jumps.
	visual_yaw=lerpf(visual_yaw,orbit_yaw,1.0-exp(-delta*(23.0 if dragging else 10.0)))
	actor.rotation.y=visual_yaw
