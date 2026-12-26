extends Node3D
const Catalog=preload("res://core/creator_catalog.gd")
const Traversal=preload("res://world/traversal_surfaces_v19.gd")
const CatalogGrid=preload("res://ui/creator_catalog_grid.gd")
const Roster=preload("res://world/monster_roster_v13.gd")
const SEED_PATH="res://assets/creator/Graveland-creator-world.json"
const LIVE_LOAD_RADIUS=180.0
const LIVE_UNLOAD_RADIUS=205.0
const SAVE_PATH="user://creator_world_edits_v16.json"
var game:Node3D
var ui:CanvasLayer
var flying:=false
var editing:=false
var up_held:=false
var down_held:=false
var speed:=14.0
var placement_ground:=true
var translation_step:=1.0
var step_index:=1
var filter_index:=0
var filter_button:Button
var ground_button:Button
var step_button:Button
var aim_marker:MeshInstance3D
var selection_marker:MeshInstance3D
var gizmo_clock:=0.0
var controls:Control
var editor_panel:PanelContainer
var flight_button:Button
var up_button:Button
var down_button:Button
var editor_button:Button
var chooser:CatalogGrid
var asset_browse:Button
var catalog_open:=false
var _sync_search:=false
var search:LineEdit
var info:Label
var reticle:Label
var current_paths:Array[String]=[]
var live_catalog:Dictionary={}
var legacy_catalog:Dictionary={}
var live_stream_clock:=0.0
var selected:Node3D
var selected_key:=""
var records:Dictionary={}
var undo_stack:Array[Dictionary]=[]
var placed_root:Node3D
var next_id:=0
var restored:=false
var current_realm:=""
var native_refresh:=0.0
var native_defaults:Dictionary={}

func setup(g:Node3D)->void:
	game=g
	ui=g.ui
	name="CreatorEditor"
	for rec in Roster.all_records():
		if rec.get("authored",false):live_catalog[str(rec.model)]=rec
	# Old visual-only asset paths migrate to their actual 50-entry roster actor.
	for row in Roster.ROWS:
		var model:String=str(row[4])
		var asset:="res://assets/actors/"+model+".glb"
		if not model.is_empty() and not live_catalog.has(asset) and not legacy_catalog.has(asset):legacy_catalog[asset]=Roster.get_record(str(row[0]))
	for old in {"dragon_hydra":"ember_dragon_fire_dragon","dragon_ivory":"frost_wyvern_ice_dragon","dragon_onyx":"black_onyx_dragon","goblin_scout":"goblin_scout","goblin_lv1":"goblin_scout","goblin_lv2":"armored_hobgoblin","goblin_lv3":"goblin_wolf_rider","goblin_king":"giant_goblin_chief","survival_crypt_zombie":"crypt_zombie"}:
		legacy_catalog["res://assets/actors/"+old+".glb"]=Roster.get_record(str({"dragon_hydra":"ember_dragon_fire_dragon","dragon_ivory":"frost_wyvern_ice_dragon","dragon_onyx":"black_onyx_dragon","goblin_scout":"goblin_scout","goblin_lv1":"goblin_scout","goblin_lv2":"armored_hobgoblin","goblin_lv3":"goblin_wolf_rider","goblin_king":"giant_goblin_chief","survival_crypt_zombie":"crypt_zombie"}[old]))
	placed_root=Node3D.new()
	placed_root.name="CreatorPlacedObjects"
	add_child(placed_root)
	controls=ui.container(ui.play)
	flight_button=_button(controls,"CREATOR: FLY",Vector2(15,183),Vector2(160,34),toggle_flight)
	editor_button=_button(controls,"EDIT WORLD",Vector2(15,221),Vector2(96,30),toggle_edit)
	up_button=_button(controls,"UP ↑",Vector2(117,221),Vector2(62,30),func():pass)
	down_button=_button(controls,"DOWN ↓",Vector2(184,221),Vector2(75,30),func():pass)
	up_button.button_down.connect(func():up_held=true)
	up_button.button_up.connect(func():up_held=false)
	down_button.button_down.connect(func():down_held=true)
	down_button.button_up.connect(func():down_held=false)
	reticle=ui.label(controls,"+",Vector2(467,254),Vector2(26,26),22,HORIZONTAL_ALIGNMENT_CENTER,.5,.5)
	reticle.mouse_filter=Control.MOUSE_FILTER_IGNORE
	editor_panel=PanelContainer.new()
	controls.add_child(editor_panel)
	
	# Bottom-right editor stays clear of the movement joystick.
	ui.place(editor_panel,Vector2(648,210),Vector2(304,320),1.0,1.0)
	ui.block_controls.append(editor_panel)
	var box:=VBoxContainer.new()
	box.add_theme_constant_override("separation",3)
	editor_panel.add_child(box)
	info=Label.new()
	info.text="50 LIVE monsters • aim / place"
	info.add_theme_font_size_override("font_size",11)
	info.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	box.add_child(info)
	search=LineEdit.new()
	search.placeholder_text="Search LIVE monsters / assets"
	search.add_theme_font_size_override("font_size",12)
	box.add_child(search)
	search.text_changed.connect(_editor_search)
	asset_browse=Button.new()
	asset_browse.name="OpenAssetGrid"
	asset_browse.text="OPEN ASSET GRID"
	asset_browse.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	asset_browse.custom_minimum_size.y=30
	asset_browse.add_theme_font_size_override("font_size",12)
	box.add_child(asset_browse)
	asset_browse.pressed.connect(open_catalog)
	chooser=CatalogGrid.new()
	chooser.name="CreatorCatalogGrid"
	controls.add_child(chooser)
	ui.place(chooser,Vector2(486,50),Vector2(466,480),1.0,1.0)
	ui.block_controls.append(chooser)
	chooser.hide()
	chooser.selection_changed.connect(_catalog_selection_changed)
	chooser.accepted.connect(close_catalog)
	chooser.closed.connect(close_catalog)
	chooser.search_changed.connect(_picker_search)
	chooser.filter_requested.connect(cycle_filter)
	_refresh_catalog("")
	var filter_row:=_row(box,["ALL ASSETS","GROUND","STEP 1m"],[cycle_filter,toggle_placement,cycle_step])
	filter_button=filter_row[0];ground_button=filter_row[1];step_button=filter_row[2]
	_row(box,["SELECT","PLACE","DELETE"],[select_aimed,place_aimed,delete_selected])
	_row(box,["X−","X+","Y−","Y+","Z−","Z+"],[func():move_selected(Vector3.LEFT),func():move_selected(Vector3.RIGHT),func():move_selected(Vector3.DOWN),func():move_selected(Vector3.UP),func():move_selected(Vector3.FORWARD),func():move_selected(Vector3.BACK)])
	_row(box,["ROT−","ROT+","SIZE−","SIZE+"],[func():rotate_selected(-15),func():rotate_selected(15),func():scale_selected(.8),func():scale_selected(1.25)])
	_row(box,["COPY","SNAP","REVIVE"],[duplicate_selected,snap_selected,revive_nearby])
	_row(box,["UNDO","SAVE","EXPORT","IMPORT"],[undo,save_edits,export_edits,import_clipboard])
	_row(box,["SPEED−","SPEED+","CLOSE"],[func():speed=maxf(3,speed/1.5);_status("Flight speed %.0f"%speed),func():speed=minf(45,speed*1.5);_status("Flight speed %.0f"%speed),toggle_edit])
	aim_marker=_ring(Color("#68f9b3"),.65)
	selection_marker=_ring(Color("#ffcf59"),.85)
	_sync_ui()
	_load_file()

func _button(parent:Control,title:String,p:Vector2,size_:Vector2,cb:Callable)->Button:
	var b:Button=ui.button(parent,title,p,size_,cb)
	b.add_theme_font_size_override("font_size",12)
	ui.block_controls.append(b)
	return b
func _row(box:VBoxContainer,titles:Array,callbacks:Array)->Array[Button]:
	var result:Array[Button]=[]
	var row:=HBoxContainer.new()
	box.add_child(row)
	for i in titles.size():
		var b:=Button.new()
		b.text=titles[i]
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size",10)
		b.custom_minimum_size=Vector2(0,26)
		row.add_child(b)
		b.pressed.connect(callbacks[i])
		result.append(b)
	return result
func _sync_ui()->void:
	flight_button.text="CREATOR: LAND" if flying else "CREATOR: FLY"
	up_button.visible=flying
	down_button.visible=flying
	editor_panel.visible=editing and not catalog_open
	chooser.visible=editing and catalog_open
	reticle.visible=editing and not catalog_open
	if not editing:
		catalog_open=false
		if is_instance_valid(aim_marker):aim_marker.hide()
		if is_instance_valid(selection_marker):selection_marker.hide()
func _process(dt:float)->void:
	if not is_instance_valid(game) or not is_instance_valid(ui):return
	controls.visible=game.mode=="play" and not ui.overlay_open()
	if is_instance_valid(aim_marker):
		if editing and controls.visible and not catalog_open:
			gizmo_clock+=dt
			if gizmo_clock>.08:
				gizmo_clock=0.0
				_update_gizmos()
		else:
			aim_marker.hide();selection_marker.hide()
	if not controls.visible:up_held=false;down_held=false
	if game.mode=="play" and current_realm!=_realm_id():
		current_realm=_realm_id()
		for a in game.battle.enemies.duplicate():
			if is_instance_valid(a) and a.get_meta("creator_actor",false) and str(a.get_meta("creator_realm",""))!=current_realm:game.battle.remove_creator_actor(a)
		for ch in placed_root.get_children():
			var id:=str(ch.get_meta("creator_id",""))
			if records.has(id):_set_deleted(ch,str(records[id].realm)!=current_realm or bool(records[id].deleted))
		restore_edits()
	if game.mode=="play":
		live_stream_clock+=dt
		if live_stream_clock>=.35:
			live_stream_clock=0.0
			_stream_live_actors()
		native_refresh+=dt
		if native_refresh>.25:
			native_refresh=0.0
			for key in records:
				var rec:Dictionary=records[key]
				if rec.type=="native" and rec.deleted and str(rec.realm)==_realm_id():
					var node:=_node_for(str(key),rec)
					if is_instance_valid(node):_set_deleted(node,true)
func _status(s:String)->void:
	if is_instance_valid(info):info.text=s
	game.message="CREATOR · "+s
	game.message_timer=2.4
func toggle_flight()->void:
	if game.mode!="play" or game.creator_warp_pending:return
	if flying:
		# Stay in flight over open air until a safe nearby landing is available.
		var landing:=Traversal.landing_position(game,game.player_body.global_position)
		if not landing.is_finite():
			var ground:float=game._ground(game.player_body.global_position)
			if not is_finite(ground) or game.player_body.global_position.y-ground>6.0:
				_status("Descend to safe ground · DOWN")
				return
		editing=false
		flying=false
		if landing.is_finite():game._teleport(landing,true)
		else:game._creator_warp(game.player_body.global_position)
	else:
		_start_flight()
	_sync_ui()
func _start_flight()->void:
	if game.resting:game._end_rest()
	game._set_swimming(false)
	game.riding=false
	game.horse.hide()
	game._update_mount_collision()
	game.lock_target=null
	game.fall_death_timer=0.0
	game.falling=false
	game.player_body.velocity=Vector3.ZERO
	game.player_body.move_and_collide(Vector3.UP*.4)
	game.first_person=false
	game.hero.show()
	flying=true
	_status("FLIGHT ON · UP / DOWN")
func toggle_edit()->void:
	if game.mode!="play":return
	editing=not editing
	if editing and not flying:_start_flight()
	_sync_ui()
var flight_hud_clock:=1.0
func flight_tick(dt:float)->void:
	game.battle.health=game.battle.max_health
	game.battle.curse_time=0.0
	game.fall_death_timer=0.0
	game.falling=false
	var axis:Vector2=Vector2.ZERO if catalog_open else game.input_axis()
	var horizontal:=Vector3(axis.x,0,axis.y).rotated(Vector3.UP,game.smooth_yaw)
	var lift:=0.0 if catalog_open else float(up_held or Input.is_key_pressed(KEY_U))-float(down_held or Input.is_key_pressed(KEY_O))
	var step:=Vector3(horizontal.x,lift,horizontal.z).limit_length()*speed*dt
	var p:Vector3=game.player_body.global_position+step
	if not p.is_finite():
		game._respawn_after_fall()
		return
	if not game._in_demon_realm() and game.interior_kind.is_empty():
		var extent:float=game.realm.world_extent()-6
		p.x=clampf(p.x,-extent,extent)
		p.z=clampf(p.z,-extent,extent)
	elif not game._legal_position(p):
		p.x=game.player_body.global_position.x;p.z=game.player_body.global_position.z
	var floor_height:float=game._ground(p)
	if is_finite(floor_height):p.y=clampf(p.y,floor_height+.20,maxf(floor_height+220.0,230.0))
	game.player_body.move_and_collide(p-game.player_body.global_position)
	game.player_body.velocity=Vector3.ZERO
	game.hero.global_position=game.player_body.global_position+Vector3.UP*.03
	if horizontal.length_squared()>.01:game.hero.rotation.y=atan2(-horizontal.x,-horizontal.z)
	game.hero.foot_plant_enabled=false
	game.hero.anim(dt,false,1.0,false,0.0)
	game._update_camera(dt)
	# Flight/edit is a live preview, never a global AI pause.
	game.battle.update(dt)
	if is_instance_valid(game.survival):game.survival.update_world(dt)
	game.battle.health=game.battle.max_health
	flight_hud_clock+=dt
	if flight_hud_clock>=.065:
		flight_hud_clock=0.0
		game.ui.refresh(game.campaign,game.battle,"CREATOR · FLIGHT / EDIT")
func open_catalog()->void:
	if not editing:return
	catalog_open=true
	up_held=false;down_held=false
	game.touch_look_id=-1
	_sync_search=true
	chooser.search.text=search.text
	_sync_search=false
	chooser.filter.text=["ALL ASSETS","LIVE ONLY","PROPS ONLY"][filter_index]
	chooser.finish_items()
	_sync_ui()
func close_catalog()->void:
	catalog_open=false
	chooser.search.release_focus()
	_sync_ui()
func _editor_search(query:String)->void:
	if _sync_search:return
	_sync_search=true
	chooser.search.text=query
	_sync_search=false
	_refresh_catalog(query)
func _picker_search(query:String)->void:
	if _sync_search:return
	_sync_search=true
	search.text=query
	_sync_search=false
	_refresh_catalog(query)
func _catalog_selection_changed(index:int)->void:
	if not is_instance_valid(asset_browse):return
	asset_browse.text="GRID ▦  " + chooser.get_item_text(index) if index>=0 else "OPEN ASSET GRID"
func _refresh_catalog(query:String)->void:
	var old_path:String=current_paths[chooser.selected] if chooser.selected>=0 and chooser.selected<current_paths.size() else ""
	current_paths.clear()
	chooser.clear()
	var order:Array=["builtin:rock","builtin:stone_block","builtin:platform","builtin:tree"]
	for asset in live_catalog:order.append(asset)
	for asset in Catalog.ASSETS:
		if not live_catalog.has(asset) and not legacy_catalog.has(asset):order.append(asset)
	for asset in order:
		var rec:Dictionary=live_catalog.get(asset,{})
		if filter_index==1 and rec.is_empty():continue
		if filter_index==2 and not rec.is_empty():continue
		var label_:String=("LIVE · %s"%rec.name) if not rec.is_empty() else (asset.trim_prefix("builtin:") if asset.begins_with("builtin:") else asset.get_file().get_basename())
		if not query.is_empty() and not label_.to_lower().contains(query.to_lower()) and not asset.to_lower().contains(query.to_lower()):continue
		current_paths.append(asset)
		var badge:String="PROP" if asset.begins_with("builtin:") else "MODEL"
		chooser.add_item(label_.replace("_"," "),str(rec.get("id","")),badge)
	if chooser.item_count>0:
		var old_index:=current_paths.find(old_path)
		chooser.select(old_index if old_index>=0 else 0)
	else:
		chooser.finish_items()
		_catalog_selection_changed(-1)
func _catalog_record(asset:String)->Dictionary:
	return live_catalog.get(asset,legacy_catalog.get(asset,{}))
func _stream_live_actors()->void:
	if not is_instance_valid(game) or game.mode!="play" or game.creator_warp_pending:return
	var pos:Vector3=game.hero.global_position
	var realm_id:=_realm_id()
	for key in records:
		var rec:Dictionary=records[key]
		if rec.get("type","")!="placed" or _catalog_record(str(rec.get("asset",""))).is_empty():continue
		var node:=_node_for(str(key),rec)
		var distance:=Vector2(pos.x,pos.z).distance_to(Vector2(float(rec.transform[9]),float(rec.transform[11])))
		if is_instance_valid(node) and (str(rec.realm)!=realm_id or distance>LIVE_UNLOAD_RADIUS):
			if node==selected:selected=null;selected_key=""
			game.battle.remove_creator_actor(node)
		elif not is_instance_valid(node) and str(rec.realm)==realm_id and not rec.deleted and distance<LIVE_LOAD_RADIUS:
			_apply_record(str(key),rec)
func cycle_filter()->void:
	filter_index=(filter_index+1)%3
	filter_button.text=["ALL ASSETS","LIVE ONLY","PROPS ONLY"][filter_index]
	chooser.filter.text=filter_button.text
	_refresh_catalog(search.text)

func toggle_placement()->void:
	placement_ground=not placement_ground
	ground_button.text="GROUND" if placement_ground else "FREE AIR"
	_status("Ground snap on" if placement_ground else "Free 3D placement")

func cycle_step()->void:
	step_index=(step_index+1)%3
	translation_step=[.25,1.0,5.0][step_index]
	step_button.text="STEP %.2fm"%translation_step
	_status("Move step %.2f m"%translation_step)

func _ring(color_:Color,radius:float)->MeshInstance3D:
	var marker:=MeshInstance3D.new()
	var mesh:=TorusMesh.new()
	mesh.inner_radius=radius-.05;mesh.outer_radius=radius+.05
	mesh.rings=20;mesh.ring_segments=6
	marker.mesh=mesh
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=color_;mat.emission_enabled=true;mat.emission=color_;mat.emission_energy_multiplier=1.5
	marker.material_override=mat
	marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker);marker.hide()
	return marker

func _placement_hit()->Dictionary:
	var view:Camera3D=game.camera
	var center:=view.get_viewport().get_visible_rect().size*.5
	var start:=view.project_ray_origin(center)
	var direction:=view.project_ray_normal(center)
	var q:=PhysicsRayQueryParameters3D.create(start,start+direction*180.0,7)
	q.exclude=[game.player_body.get_rid()]
	q.collide_with_areas=false
	return get_world_3d().direct_space_state.intersect_ray(q)

func _ground_at(point:Vector3,ignore:Node3D=null)->float:
	var predicted:float=game._ground(point)
	if not is_finite(predicted):return point.y
	var q:=PhysicsRayQueryParameters3D.create(Vector3(point.x,maxf(point.y+16.0,predicted+8.0),point.z),Vector3(point.x,predicted-4.0,point.z),4)
	var exclude:Array[RID]=[game.player_body.get_rid()]
	if is_instance_valid(ignore):
		if ignore is CollisionObject3D:exclude.append(ignore.get_rid())
		for body in ignore.find_children("*","CollisionObject3D",true,false):exclude.append(body.get_rid())
	q.exclude=exclude
	var hit:=get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and hit.normal.y>.45:return float(hit.position.y)
	return predicted

func _placement_point()->Vector3:
	var hit:=_placement_hit()
	var point:Vector3=hit.position if not hit.is_empty() else game.camera.global_position-game.camera.global_basis.z*8.0
	if placement_ground:
		if hit.is_empty() or hit.normal.y<.45:point.y=_ground_at(point)
	return point

func _placement_offset(asset:String)->float:
	if not _catalog_record(asset).is_empty():return .05
	return .63 if asset=="builtin:rock" else (.19 if asset=="builtin:platform" else (.51 if asset=="builtin:stone_block" else (.45 if asset=="builtin:tree" else .1)))

func _bounds(n:Node3D)->AABB:
	var nodes:Array=n.find_children("*","MeshInstance3D",true,false)
	if n is MeshInstance3D:nodes.push_front(n)
	var found:=false
	var box:=AABB(n.global_position,Vector3.ZERO)
	for v in nodes:
		if v.mesh==null:continue
		var area:AABB=v.global_transform*v.get_aabb()
		if not found:box=area;found=true
		else:box=box.merge(area)
	return box

func _update_gizmos()->void:
	var point:=_placement_point()
	aim_marker.global_position=point+Vector3.UP*.055
	aim_marker.show()
	if is_instance_valid(selected) and selected.visible:
		var box:=_bounds(selected)
		var radius:=clampf(maxf(box.size.x,box.size.z)*.55,.6,15.0)
		selection_marker.global_position=Vector3(box.get_center().x,box.position.y+.07,box.get_center().z)
		selection_marker.scale=Vector3(radius/.85,1.0,radius/.85)
		selection_marker.show()
	else:selection_marker.hide()

func _new_id()->String:
	var key:="Placed_%d_%d"%[int(Time.get_unix_time_from_system()),next_id]
	next_id+=1
	while records.has(key):
		key="Placed_%d_%d"%[int(Time.get_unix_time_from_system()),next_id]
		next_id+=1
	return key

func _aim_ray()->Dictionary:
	var view:Camera3D=game.camera
	var point:=view.get_viewport().get_visible_rect().size*.5
	var start:=view.project_ray_origin(point)
	var dir:=view.project_ray_normal(point)
	var q:=PhysicsRayQueryParameters3D.create(start,start+dir*180.0,15)
	q.collide_with_areas=true
	q.exclude=[game.player_body.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q)
func _is_protected(n:Node3D)->bool:
	if n==aim_marker or n==selection_marker:return true
	if n==game or n==game.realm or n==game.hero or n==game.horse or n==game.player_body or n==game.camera or n==game.camera_arm or n==placed_root or n==self:return true
	if game.hero.is_ancestor_of(n) or game.horse.is_ancestor_of(n) or game.player_body.is_ancestor_of(n):return true
	var label_:=str(n.name).to_lower()
	return "terraintile" in label_ or "physicalwildernessstreaming" in label_ or "terrainphysicsfloor" in label_ or "terrainfloor" in label_ or "terrainmesh" in label_ or "groundmesh" in label_ or "terrainchunk" in label_ or "collisionfloor" in label_
func _find_target(collider:Node)->Node3D:
	var n:=collider
	while is_instance_valid(n) and n!=game:
		if n is Node3D:
			if n.has_meta("creator_id"):return n
			if n.has_method("damage") and n.has_method("anim") and not _is_protected(n):return n
		n=n.get_parent()
	if collider is Node3D and not _is_protected(collider):
		var parent:=collider.get_parent()
		if parent is Node3D and not _is_protected(parent) and parent.get_child_count()<=14:
			for ch in parent.get_children():
				if ch is MeshInstance3D:return parent
		if collider.get_child_count()>0:
			for ch in collider.get_children():
				if ch is MeshInstance3D:return collider
	return null
func _pick_mesh()->Node3D:
	var cam:Camera3D=game.camera
	var center:=cam.get_viewport().get_visible_rect().size*.5
	var best:Node3D=null
	var score:=INF
	for item in game.find_children("*","MeshInstance3D",true,false):
		var node:=item as MeshInstance3D
		if not node.is_visible_in_tree() or _is_protected(node) or node.mesh==null:continue
		var distance:=cam.global_position.distance_to(node.global_position)
		if distance>65.0 or distance<.5:continue
		var pos:=node.global_transform*node.get_aabb().get_center()
		if cam.is_position_behind(pos):continue
		var px:=cam.unproject_position(pos).distance_to(center)
		if px>40:continue
		var rank:=px+distance*.2
		if rank<score:
			var parent:=node.get_parent()
			var target:=_find_target(node)
			if is_instance_valid(target):best=target
			elif parent is Node3D and not _is_protected(parent) and parent.scene_file_path.ends_with(".glb"):best=parent
			else:best=node
			score=rank
	return best
func select_aimed()->void:
	var hit:=_aim_ray()
	var target:Node3D=_find_target(hit.get("collider")) if not hit.is_empty() else null
	if not is_instance_valid(target):target=_pick_mesh()
	if not is_instance_valid(target):_status("No editable object • aim again");return
	selected=target
	selected_key=str(target.get_meta("creator_id")) if target.has_meta("creator_id") else "native:"+str(game.get_path_to(target))
	if not records.has(selected_key):_remember_native()
	_status("Selected "+str(target.name))
func _remember_native()->void:
	if not is_instance_valid(selected):return
	native_defaults[selected_key]={"transform":selected.global_transform,"visible":selected.visible,"process":selected.process_mode}
	records[selected_key]={"type":"native","path":str(game.get_path_to(selected)),"name":str(selected.name),"realm":_realm_id(),"transform":_encode(selected.global_transform),"deleted":false,"original":_encode(selected.global_transform)}
func _realm_id()->String:
	return "demon" if game._in_demon_realm() else ("interior:"+game.interior_kind if not game.interior_kind.is_empty() else "surface")
func _encode(t:Transform3D)->Array:
	var out:Array=[]
	for v in [t.basis.x,t.basis.y,t.basis.z,t.origin]:
		out.append_array([v.x,v.y,v.z])
	return out
func _decode(a:Array)->Transform3D:
	if a.size()!=12:return Transform3D.IDENTITY
	return Transform3D(Basis(Vector3(float(a[0]),float(a[1]),float(a[2])),Vector3(float(a[3]),float(a[4]),float(a[5])),Vector3(float(a[6]),float(a[7]),float(a[8]))),Vector3(float(a[9]),float(a[10]),float(a[11])))
func _make_primitive(asset:String)->Node3D:
	var root:=Node3D.new()
	var mesh:=MeshInstance3D.new()
	var mat:=StandardMaterial3D.new()
	mat.roughness=.92
	match asset:
		"builtin:rock":
			var stone:=SphereMesh.new();stone.radius=.8;stone.height=1.25;stone.radial_segments=8;stone.rings=4;mesh.mesh=stone;mat.albedo_color=Color("#625d61")
		"builtin:tree":
			var tree:=CylinderMesh.new();tree.top_radius=.04;tree.bottom_radius=.35;tree.height=2.8;tree.radial_segments=6;mesh.mesh=tree;mat.albedo_color=Color("#3c5648")
		"builtin:platform":
			var slab:=BoxMesh.new();slab.size=Vector3(3,.35,3);mesh.mesh=slab;mat.albedo_color=Color("#807a90")
		_:
			var block:=BoxMesh.new();block.size=Vector3(1.5,1,1.5);mesh.mesh=block;mat.albedo_color=Color("#76727e")
	mesh.material_override=mat
	root.add_child(mesh)
	mesh.create_trimesh_collision()
	for body in mesh.find_children("*","StaticBody3D",true,false):
		body.collision_layer=7
		body.set_meta("creator_walkable",true)
	return root
func _spawn(asset:String,id:String,t:Transform3D)->Node3D:
	var record:=_catalog_record(asset)
	if not record.is_empty():
		return game.battle.spawn_creator_monster(str(record.id),id,t,_realm_id())
	var n:Node3D
	if asset.begins_with("builtin:"):n=_make_primitive(asset)
	elif ResourceLoader.exists(asset):
		var pack:=load(asset) as PackedScene
		if pack==null:return null
		n=pack.instantiate() as Node3D
	else:return null
	if not is_instance_valid(n):return null
	n.name=id
	n.set_meta("creator_id",id)
	placed_root.add_child(n)
	n.global_transform=t
	if not asset.begins_with("builtin:"):
		for m in n.find_children("*","MeshInstance3D",true,false):
			if m.mesh!=null and m.get_aabb().size.length()<35.0:m.create_trimesh_collision()
	for b in n.find_children("*","StaticBody3D",true,false):
		b.collision_layer=7
		b.set_meta("creator_walkable",true)
	return n
func _create_placement(asset:String,t:Transform3D)->Node3D:
	var id:=_new_id()
	var n:=_spawn(asset,id,t)
	if not is_instance_valid(n):_status("Asset unavailable");return null
	undo_stack.append({"key":id,"before":{}})
	records[id]={"type":"placed","asset":asset,"transform":_encode(t),"realm":_realm_id(),"deleted":false}
	selected=n;selected_key=id
	_status("LIVE · "+str(_catalog_record(asset).name) if n.get_meta("creator_actor",false) else "Placed "+asset.get_file().get_basename())
	save_edits(false)
	return n

func place_aimed()->void:
	if catalog_open:return
	if chooser.selected<0 or chooser.selected>=current_paths.size():return
	var asset:=current_paths[chooser.selected]
	var point:=_placement_point()
	point.y+=_placement_offset(asset)
	_create_placement(asset,Transform3D(Basis.IDENTITY,point))

func duplicate_selected()->void:
	if not is_instance_valid(selected) or not records.has(selected_key):_status("Select an object first");return
	var rec:Dictionary=records[selected_key]
	var asset:String=str(rec.get("asset",selected.get_meta("model_source","")))
	if asset.is_empty():_status("Only placed objects or roster actors can be copied");return
	var t:Transform3D=selected.global_transform
	var offset:=maxf(2.5,clampf(_bounds(selected).size.x*.6,2.0,15.0))
	t.origin+=Vector3.RIGHT*offset
	if placement_ground:t.origin.y=_ground_at(t.origin)+_placement_offset(asset)
	if is_instance_valid(_create_placement(asset,t)):_status("Copied "+asset.get_file().get_basename())

func snap_selected()->void:
	if not _before_edit():_status("Select an object first");return
	var p:Vector3=selected.global_position
	var box:=_bounds(selected)
	var offset:=.05 if selected.get_meta("creator_actor",false) else clampf(p.y-box.position.y,.0,20.0)+.025
	p.y=_ground_at(p,selected)+offset
	selected.global_position=p
	_commit()
	_status("Snapped to physical ground")

func revive_nearby()->void:
	var count:=0
	var hero_pos:Vector3=game.hero.global_position
	for key in records:
		var rec:Dictionary=records[key]
		if rec.get("type","")!="placed" or rec.get("deleted",false) or _catalog_record(str(rec.get("asset",""))).is_empty() or rec.get("realm","")!=_realm_id():continue
		var n:=_node_for(str(key),rec)
		var pos:=_decode(rec.transform).origin
		if Vector2(hero_pos.x,hero_pos.z).distance_to(Vector2(pos.x,pos.z))>LIVE_LOAD_RADIUS:continue
		if not is_instance_valid(n) or n.dead:
			_apply_record(str(key),rec)
			n=_node_for(str(key),rec)
			if is_instance_valid(n):
				n.health=n.max_health;n.dead=false;n.cooldown=1.0
				if n.rig:n.rig.release_action();n.rig.play_state("idle",0.0,.1,true)
				count+=1
	_status("Revived %d saved monsters"%count)

func _before_edit()->bool:
	if not is_instance_valid(selected) or not records.has(selected_key):return false
	undo_stack.append({"key":selected_key,"before":records[selected_key].duplicate(true)})
	if undo_stack.size()>250:undo_stack.pop_front()
	return true
func _commit()->void:
	records[selected_key].transform=_encode(selected.global_transform)
	if selected.has_method("damage") and "home" in selected:
		selected.home=selected.position
		selected.base_y=selected.position.y
		if selected.get_meta("creator_actor",false):game.battle.creator_relocate(selected)
	_status("Updated "+str(selected.name))
	save_edits(false)
func move_selected(delta:Vector3)->void:
	if not _before_edit():return
	selected.global_position+=delta*translation_step
	_commit()
func rotate_selected(degrees:float)->void:
	if not _before_edit():return
	selected.rotate_y(deg_to_rad(degrees));_commit()
func scale_selected(factor:float)->void:
	if not _before_edit():return
	var scale_:Vector3=selected.scale*factor
	selected.scale=Vector3(clampf(scale_.x,.08,40),clampf(scale_.y,.08,40),clampf(scale_.z,.08,40));_commit()
func _set_deleted(n:Node3D,value:bool)->void:
	if n.get_meta("creator_actor",false):
		n.set_meta("creator_hidden",value)
		game.battle.invalidate_ai_selection()
		n.dead=value
		if not value and n.health<=0:n.health=n.max_health
	if value and not n.has_meta("creator_original_process"):n.set_meta("creator_original_process",n.process_mode)
	n.visible=not value
	n.process_mode=Node.PROCESS_MODE_DISABLED if value else int(n.get_meta("creator_original_process",Node.PROCESS_MODE_INHERIT))
	if n.has_method("damage") and "dead" in n and not n.get_meta("creator_actor",false):
		if value and not n.has_meta("creator_original_dead"):n.set_meta("creator_original_dead",n.dead)
		n.dead=true if value else bool(n.get_meta("creator_original_dead",false))
	var bodies:Array=n.find_children("*","CollisionObject3D",true,false)
	if n is CollisionObject3D:bodies.append(n)
	for b in bodies:
		if value:
			if not b.has_meta("creator_collision_layer"):b.set_meta("creator_collision_layer",b.collision_layer)
			b.collision_layer=0
		elif b.has_meta("creator_collision_layer"):b.collision_layer=int(b.get_meta("creator_collision_layer"))
func delete_selected()->void:
	if not _before_edit():return
	records[selected_key].deleted=true
	_set_deleted(selected,true)
	_status("Removed "+str(selected.name))
	selected=null;selected_key=""
	save_edits(false)
func _node_for(id:String,rec:Dictionary)->Node3D:
	if rec.type=="placed":
		if not _catalog_record(str(rec.get("asset",""))).is_empty():return game.battle.get_node_or_null(NodePath(id)) as Node3D
		return placed_root.get_node_or_null(NodePath(id)) as Node3D
	return game.get_node_or_null(NodePath(rec.path)) as Node3D
func _apply_record(id:String,rec:Dictionary)->void:
	if str(rec.get("realm","surface"))!=_realm_id():return
	if rec.type=="native" and not rec.deleted and rec.get("original",[])==rec.transform:return
	var n:=_node_for(id,rec)
	if not is_instance_valid(n) and rec.type=="placed":
		if not _catalog_record(str(rec.asset)).is_empty():
			if rec.deleted:return
			var pos:Vector3=game.hero.global_position
			if Vector2(pos.x,pos.z).distance_to(Vector2(float(rec.transform[9]),float(rec.transform[11])))>LIVE_LOAD_RADIUS:return
		n=_spawn(str(rec.asset),id,_decode(rec.transform))
	if not is_instance_valid(n) or _is_protected(n):return
	if rec.type=="native" and not rec.deleted and rec.get("original",[])==rec.transform:return
	n.global_transform=_decode(rec.transform)
	if n.has_method("damage") and "home" in n:
		n.home=n.position
		n.base_y=n.position.y
		if n.get_meta("creator_actor",false):game.battle.creator_relocate(n)
	_set_deleted(n,bool(rec.deleted))
func undo()->void:
	if undo_stack.is_empty():_status("Nothing to undo");return
	var edit:Dictionary=undo_stack.pop_back()
	if edit.has("batch_added"):
		for key in edit.batch_added:
			if not records.has(key):continue
			var n:=_node_for(str(key),records[key])
			if is_instance_valid(n):
				if n.get_meta("creator_actor",false):game.battle.remove_creator_actor(n)
				else:n.queue_free()
			records.erase(key)
		selected=null;selected_key="";save_edits(false);_status("Import undone");return
	var id:String=edit.key
	var old:Dictionary=edit.before
	if old.is_empty():
		if records.has(id):
			var n:=_node_for(id,records[id])
			if is_instance_valid(n):
				if n.get_meta("creator_actor",false):game.battle.remove_creator_actor(n)
				else:n.queue_free()
			records.erase(id)
	else:
		records[id]=old
		_apply_record(id,old)
	selected=null;selected_key=""
	save_edits(false)
	_status("Last edit undone")
func _load_file()->void:
	var path:=SAVE_PATH if FileAccess.file_exists(SAVE_PATH) else SEED_PATH
	if not FileAccess.file_exists(path):return
	var parsed=JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary and parsed.get("edits") is Dictionary:records=parsed.edits
func restore_edits()->void:
	for id in records:
		if records[id] is Dictionary:_apply_record(str(id),records[id])
	restored=true
func save_edits(show_status:bool=true)->void:
	var data:={"format":"EclipseBladeCreatorWorld","version":1,"edits":records}
	var f:=FileAccess.open(SAVE_PATH,FileAccess.WRITE)
	if f==null:_status("Save failed");return
	f.store_string(JSON.stringify(data,"",true,true))
	f.close()
	if show_status:_status("World edits saved locally")
func export_edits()->void:
	save_edits(false)
	var json:=FileAccess.get_file_as_string(SAVE_PATH)
	DisplayServer.clipboard_set(json)
	_status("Export JSON copied • paste into a file")

func _safe_import_transform(values)->bool:
	if not values is Array or values.size()!=12:return false
	for i in values.size():
		if typeof(values[i]) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(values[i])):return false
		if absf(float(values[i]))>(10000.0 if i>=9 else 50.0):return false
	var t:=_decode(values)
	return absf(t.basis.determinant())>.000001

func _validate_import_record(id:String,rec)->bool:
	if not rec is Dictionary or not _safe_import_transform(rec.get("transform",[])) or not rec.get("deleted") is bool:return false
	if rec.get("realm","") not in ["surface","demon"] and not str(rec.get("realm","")).begins_with("interior:"):return false
	if rec.get("type","")=="placed":
		if not id.begins_with("Placed_") or "/" in id or ".." in id or ":" in id or id.length()>90:return false
		var asset:String=str(rec.get("asset",""))
		return asset in ["builtin:rock","builtin:stone_block","builtin:platform","builtin:tree"] or not _catalog_record(asset).is_empty() or asset in Catalog.ASSETS
	if rec.get("type","")=="native":
		if not id.begins_with("native:") or not rec.get("path") is String or not rec.get("name") is String:return false
		# Never import an arbitrary NodePath: only an inert original record or
		# a matching existing native object with the same original transform.
		if not _safe_import_transform(rec.get("original",[])):return false
		if not rec.get("deleted",false) and rec.original==rec.transform:return true
		var path:String=str(rec.get("path",""))
		if path.is_empty() or ".." in path or path.begins_with("/") or ":" in path:return false
		var node:=game.get_node_or_null(NodePath(path)) as Node3D
		if not is_instance_valid(node) or _is_protected(node) or str(node.name)!=str(rec.get("name","")):return false
		return node.global_position.distance_to(_decode(rec.original).origin)<.5
	return false

func import_world_json(value:String)->Dictionary:
	var result:={"added":0,"kept":0,"rejected":0}
	if value.length()>2000000:_status("Import too large");return result
	var parsed=JSON.parse_string(value)
	if not parsed is Dictionary or parsed.get("format","")!="EclipseBladeCreatorWorld" or not parsed.get("edits") is Dictionary:
		_status("Invalid Creator world JSON");return result
	var incoming:Dictionary=parsed.edits
	if incoming.size()>1000:_status("Import limit: 1000 objects");return result
	var added:Array[String]=[]
	for id in incoming:
		var key:String=str(id)
		if records.has(key):result.kept+=1;continue
		if not _validate_import_record(key,incoming[id]):result.rejected+=1;continue
		records[key]=incoming[id].duplicate(true);added.append(key)
		_apply_record(key,records[key]);result.added+=1
	if not added.is_empty():
		undo_stack.append({"batch_added":added});save_edits(false)
	_status("Imported %d • kept %d • rejected %d"%[result.added,result.kept,result.rejected])
	return result

func import_clipboard()->void:
	import_world_json(DisplayServer.clipboard_get())
