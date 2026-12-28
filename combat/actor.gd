extends Node3D
const GalaxyCloak = preload("res://assets/actors/galaxy_cloak.gd")
const RigDriverScript = preload("res://combat/rig_driver.gd")
const BroomPose = preload("res://world/broom_pose.gd")
var rig
var weighted_melee:RefCounted
var knight_mantle:RefCounted
var ranged_motion:RefCounted
var foot_plant:SkeletonModifier3D
var hero_attention:SkeletonModifier3D
var hero_torch_pose:SkeletonModifier3D
var foot_plant_enabled:=false
var last_attack: = 0.0
var using_mount_pose: = false
var mounted_driver: Node3D
var visual: Node3D
var kind: = "hero"
var health: float = 100.0
var max_health: float = 100.0
var base_y: = 0.0
var home: = Vector3.ZERO
var cooldown: = 1.0
var attack: = 0.0
var poise: = 0.0
var dead: = false
var facing: = 0.0
var pivots: Dictionary = {}
var base: Dictionary = {}
var phase: = 0.0
var sword_sheathed: = false
# Guided Fallen Knight only: actual drawn/ready presentation, no change to
# melee hit timing, physics, the original skin, or other classes.
var fallen_ready_visual:=false
var empty_scabbard:MeshInstance3D
var seated_wardrobe: = false
func configure(model_path: String, type: String, hp: float, p: Vector3, s: float = 1.0) -> void :
	kind = type
	fallen_ready_visual=kind=="hero" and model_path.ends_with("/fallen_knight.glb")
	empty_scabbard=null
	hero_attention=null;hero_torch_pose=null
	if fallen_ready_visual:sword_sheathed=true
	if ranged_motion!=null:ranged_motion.dispose()
	weighted_melee=null;ranged_motion=null;knight_mantle=null
	health = hp
	max_health = hp
	position = p
	home = p
	base_y = p.y


	var witch_variant: = posmod(roundi(p.x * 13.0 + p.z * 7.0), 3)
	var original_path: = model_path
	if model_path.ends_with("witch.glb") and type != "vespera" and witch_variant == 1:
		model_path = "res://assets/actors/mage.glb"
	if ResourceLoader.exists(model_path):
		var packed: PackedScene = load(model_path)
		visual = packed.instantiate()
		add_child(visual)
		visual.scale = Vector3.ONE * s
		if model_path.ends_with("pilot_goblin_scout.glb") or model_path.ends_with("pilot_giant_goblin_chief.glb") or model_path.get_file().begins_with("b02_1") or model_path.get_file().begins_with("b03_") or model_path.get_file().left(6) in ["b05_25", "b05_26", "b05_27", "b05_28", "b08_44", "b08_46", "b08_49"]: _pilot_goblin_cull_bounds(model_path, s)
		if model_path.ends_with("monster.glb") or model_path.ends_with("demon_knight.glb"):
			set_meta("galaxy_mantle_count", GalaxyCloak.apply(visual))



		var animation_role: String = "horse" if kind == "horse" else ("dragon" if kind.begins_with("dragon") else ("humanoid" if kind in ["hero", "companion"] else "pedestrian"))
		rig = RigDriverScript.new().bind(visual, animation_role)
		rig.set_gait_reference(model_path, s)
		for label in ["Leg_R", "Leg_L", "Shin_R", "Shin_L", "Arm_R", "Arm_L", "Head", "Torso", "Sword", "SheathedSword", "Leg_Front_R", "Leg_Front_L", "Leg_Hind_R", "Leg_Hind_L", "Neck", "Tail", "EyeLeft", "EyeRight"]:
			var n: = visual.find_child(label, true, false)
			if n is Node3D:
				pivots[label] = n
				base[label] = n.rotation
		set_seated_wardrobe(false)
		if kind=="hero" and model_path in ["res://assets/actors/player_v22/hero_rigged.glb","res://assets/actors/player_v22/fallen_knight.glb"]:
			knight_mantle=(preload("res://combat/fallen_mantle_motion_v142.gd") if fallen_ready_visual else preload("res://combat/knight_mantle_v38.gd")).new()
			if not knight_mantle.bind(visual):knight_mantle=null
		_update_weapon_visibility(false)
		_apply_appearance(original_path, witch_variant)
		if fallen_ready_visual:
			_install_empty_scabbard()
			_update_weapon_visibility(false)
		if kind=="hero" and (pivots.has("Sword") or visual.find_child("StoneforgeWarhammer",true,false)!=null):
			weighted_melee=preload("res://combat/weighted_melee_v22.gd").new()
			if not weighted_melee.setup(self):weighted_melee=null
		elif kind=="hero" and model_path.contains("/player_v22/") and model_path.get_file() in ["mage.glb","elf.glb"]:
			ranged_motion=preload("res://combat/ranged_motion_v22.gd").new()
			if not ranged_motion.setup(self,model_path.get_file().get_basename()):ranged_motion=null
		if kind=="hero" and model_path.contains("/player_v22/") and has_skeleton():
			foot_plant=preload("res://combat/foot_plant_v22.gd").new()
			foot_plant.configure(self)
			rig.skeleton.add_child(foot_plant)
		if fallen_ready_visual and has_skeleton():
			var attention:SkeletonModifier3D=preload("res://combat/hero_attention_v136.gd").new()
			if attention.configure(self):
				hero_attention=attention;rig.skeleton.add_child(attention)
			else:attention.free()
			var torch_pose:SkeletonModifier3D=preload("res://combat/hero_torch_pose_v136.gd").new()
			if torch_pose.configure(self):
				hero_torch_pose=torch_pose;rig.skeleton.add_child(torch_pose)
			else:torch_pose.free()
func anim(t: float, moving: bool, speed: float = 1.0, mounted: bool = false, ground_speed: float = -1.0) -> void :
	if not visual: return
	if knight_mantle:
		if fallen_ready_visual:knight_mantle.set_motion(global_position,rotation.y)
		knight_mantle.tick(t,maxf(0.,ground_speed),mounted,seated_wardrobe)
	_update_weapon_visibility(mounted)
	if rig and rig.is_skeletal():
		rig.frame_dt=t
		if mounted and kind == "hero":
			if rig.has_method("mounted_pose"): rig.mounted_pose(maxf(0, ground_speed))
			elif rig.has("mount"): rig.play_state("mount", 0.0, 0.2, true)
		elif attack > 0 and last_attack <= 0:
			rig.trigger("attack")
		else:
			if using_mount_pose: rig.release_action()
			var motion_speed:float=ground_speed if ground_speed>=0. else (2.0*speed if moving else 0.)
			if fallen_ready_visual and not sword_sheathed and motion_speed<.08 and rig.current_state!="guard" and rig.has("ready") and not rig.action_locked:
				rig.play_state("ready",0.0,.18)
			else:rig.locomotion(motion_speed,1.85,5.5)
		if kind in ["witch", "warlock", "vespera"] and has_meta("broom"):
			BroomPose.apply(self, rig.action_locked and rig.current_state == "spell")
		using_mount_pose = mounted
		last_attack = attack
		attack = maxf(0, attack - t * 2.0)
		poise = maxf(0, poise - t)
		return
	phase += t * (10 if moving else 1.8) * speed
	var stride: = sin(phase) * (0.5 if moving else 0.025)
	for k in pivots.keys():
		var n: Node3D = pivots[k]
		n.rotation = base[k]
		match k:
			"Leg_R":
				n.rotation.x += stride if not mounted else -0.75
				if mounted: n.rotation.z += 0.47
			"Leg_L":
				n.rotation.x -= stride if not mounted else -0.75
				if mounted: n.rotation.z -= 0.47
			"Shin_R", "Shin_L":
				if mounted: n.rotation.x += 1.1
			"Arm_R":
				n.rotation.x -= stride * 0.38
				if attack > 0:
					n.rotation.z += sin((1.0 - attack) * PI) * 1.65 - 0.5
					n.rotation.x -= sin(attack * PI) * 1.45
				elif sword_sheathed: n.rotation.x -= 0.4
				else: n.rotation.x -= 0.22
			"Arm_L": n.rotation.x += stride * 0.38
			"Leg_Front_R", "Leg_Hind_L": n.rotation.x += stride
			"Leg_Front_L", "Leg_Hind_R": n.rotation.x -= stride
			"Neck": n.rotation.x += sin(phase) * 0.06
			"Tail": n.rotation.z += sin(phase * 0.6) * 0.1
			"Sword":
				if sword_sheathed: n.rotation.z += 1.5
	visual.position.y = absf(sin(phase)) * 0.035 if moving else sin(phase) * 0.012
	attack = maxf(0.0, attack - t * 2.0)
	poise = maxf(0.0, poise - t)
func damage(n: float) -> bool:
	health = maxf(0.0, health - n)
	poise = 0.2
	if health <= 0:
		dead = true
		visible = false
	return dead

func trigger_anim(state: String) -> void :
	if using_mount_pose and is_instance_valid(mounted_driver) and mounted_driver.active:
		mounted_driver.request_action(state)
	if rig and rig.is_skeletal():
		if using_mount_pose and state in ["attack", "heavy"] and rig.has("mounted_attack"):
			rig.trigger("mounted_attack", 0.08)
		else: rig.trigger(state,.07 if state in ["attack","heavy"] else .18)
		# The caller already triggered the desired clip (including heavy).
		# Prevent anim() from restarting it as a light attack on the next tick.
		if state in ["attack","heavy","mounted_attack","ranged","spell","class_cast","fly_attack"]:last_attack=maxf(last_attack,attack)
func has_skeleton() -> bool:
	return rig != null and rig.is_skeletal()


# Original sheath mesh has two disconnected leather components and ten
# brass components. The lower 36 body triangles and 66 band triangles are
# the actual scabbard; the upper detached handle/pommel/guard are the
# stowed sword. Reuse the exact original vertices, weights, UVs and maps,
# filtering only indices in a separate visual for the drawn state.
func _install_empty_scabbard()->void:
	var source:=pivots.get("SheathedSword") as MeshInstance3D
	if not is_instance_valid(source) or not is_instance_valid(source.mesh) or source.mesh.get_surface_count()!=4:return
	const CENTER:=Vector3(.00153296,.00232634,.01371855)
	const AXIS:=Vector3(.5102458,-.09417661,.85485667)
	const LIMIT:=.00065
	var subset:=ArrayMesh.new()
	for i in range(2):
		var arrays:Array=source.mesh.surface_get_arrays(i)
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var original:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var kept:=PackedInt32Array()
		for j in range(0,original.size(),3):
			if (vertices[original[j]]-CENTER).dot(AXIS)<LIMIT and (vertices[original[j+1]]-CENTER).dot(AXIS)<LIMIT and (vertices[original[j+2]]-CENTER).dot(AXIS)<LIMIT:
				kept.append(original[j]);kept.append(original[j+1]);kept.append(original[j+2])
		if kept.size()!=([108,198][i]):return
		arrays[Mesh.ARRAY_INDEX]=kept
		subset.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		subset.surface_set_material(i,source.mesh.surface_get_material(i))
	empty_scabbard=MeshInstance3D.new()
	empty_scabbard.name="EmptyScabbard"
	empty_scabbard.mesh=subset
	empty_scabbard.transform=source.transform
	empty_scabbard.skin=source.skin
	empty_scabbard.skeleton=source.skeleton
	empty_scabbard.cast_shadow=source.cast_shadow
	empty_scabbard.layers=source.layers
	empty_scabbard.gi_mode=source.gi_mode
	for i in range(2):
		empty_scabbard.set_surface_override_material(i,source.get_surface_override_material(i))
	source.get_parent().add_child(empty_scabbard)
	empty_scabbard.hide()

func _update_weapon_visibility(mounted: bool) -> void :
	if not pivots.has("SheathedSword") or not pivots.has("Sword"): return
	var drawn: Node3D = pivots["Sword"]
	var stowed: Node3D = pivots["SheathedSword"]
	if mounted and is_instance_valid(mounted_driver) and mounted_driver.active:
		drawn.hide();stowed.hide()
		if is_instance_valid(empty_scabbard):empty_scabbard.hide()
		return
	if seated_wardrobe:
		drawn.hide();stowed.hide()
		if is_instance_valid(empty_scabbard):empty_scabbard.hide()
		return
	var attack_active: bool = attack > 0.0 or (rig != null and rig.is_skeletal() and rig.action_locked and (rig.current_state in ["attack", "heavy", "mounted_attack"] or rig.current_state.begins_with("melee_")))
	stowed.visible=sword_sheathed if fallen_ready_visual else (not attack_active or sword_sheathed)
	drawn.visible=not stowed.visible
	if is_instance_valid(empty_scabbard):empty_scabbard.visible=drawn.visible

func set_seated_wardrobe(seated: bool) -> void :
	if seated_wardrobe!=seated and fallen_ready_visual and knight_mantle!=null:knight_mantle.reset_motion()
	seated_wardrobe = seated
	if not is_instance_valid(visual): return
	var normal: = visual.find_child("ThickTatteredCloak", true, false)
	var folded: = visual.find_child("CampfireFoldedCloak", true, false)
	if normal is Node3D and folded is Node3D: normal.visible = not seated;folded.visible = seated
	_update_weapon_visibility(false)

func _apply_appearance(path: String, variant: int) -> void :
	if has_meta("fallen_ash_finish_materials"):remove_meta("fallen_ash_finish_materials")
	if path.ends_with("/fallen_knight.glb"):
		_apply_fallen_materials()
	elif path.ends_with("companion_bram.glb"):


		visual.scale.x *= 1.16
		var helmet: = visual.find_child("KnightBascinet", true, false)
		if helmet is Node3D: helmet.hide()
		_tint_surfaces(Color(1.0, 0.68, 0.4), Color(0.67, 0.31, 0.12), Color(0.82, 0.41, 0.19), true)
		set_meta("appearance_profile", "Bram · bronze veteran")
	elif path.ends_with("companion_seren.glb"):
		visual.scale.x *= 0.92
		_tint_surfaces(Color(0.74, 0.81, 0.63), Color(0.34, 0.95, 0.48), Color(0.54, 0.37, 0.23), false)
		set_meta("appearance_profile", "Seren · green-clad archer")
	elif path.ends_with("witch.glb") or path.ends_with("warlock.glb"):
		var cloth: Color = [Color(0.64, 0.44, 1.0), Color(1.0, 0.55, 0.48), Color(0.45, 0.9, 0.68)][variant]
		var hair: Color = [Color(0.75, 0.82, 1), Color(0.46, 0.23, 0.12), Color(1.0, 0.9, 0.71)][variant]
		visual.scale.x *= [1.05, 0.88, 1.14][variant]
		_tint_surfaces(Color(0.83, 0.82, 0.95), cloth, hair, false)
		set_meta("appearance_profile", ["Moon coven elder", "Crimson coven adept", "Forest coven witch"][variant])

func _apply_fallen_materials()->void:
	set_meta("fallen_ash_finish_materials",preload("res://combat/fallen_finish_v101.gd").apply(visual))

func _tint_surfaces(metal: Color, cloth: Color, hair: Color, bronze: bool) -> void :



	for raw in visual.find_children("*", "MeshInstance3D", true, false):
		var mesh: = raw as MeshInstance3D
		if not is_instance_valid(mesh.mesh): continue
		for surface in range(mesh.mesh.get_surface_count()):
			var source: = mesh.get_active_material(surface) as StandardMaterial3D
			if not is_instance_valid(source): continue
			var mat_name: = source.resource_name.to_lower()
			var tint: = Color.WHITE
			if "hair" in mat_name: tint = hair
			elif "metal" in mat_name or "steel" in mat_name: tint = metal
			elif "skin" in mat_name or "eye" in mat_name: continue
			elif "gold" in mat_name and not bronze: continue
			elif "black" in mat_name or "blue" in mat_name or "brown" in mat_name or "leather" in mat_name or "white" in mat_name: tint = cloth
			if tint == Color.WHITE: continue
			var material: = source.duplicate() as StandardMaterial3D
			material.albedo_color = source.albedo_color * tint
			mesh.set_surface_override_material(surface, material)

func _pilot_goblin_cull_bounds(model_path: String, scale_: float) -> void :




	var scout: bool = model_path.ends_with("pilot_goblin_scout.glb")
	var source_bounds: = AABB(Vector3(-1.15, - 0.55, -1.05), Vector3(2.3, 2.35, 2.8)) if scout else AABB(Vector3(-3.0, -1.9, -2.3), Vector3(5.45, 5.9, 6.1))
	if model_path.get_file().begins_with("b02_10") or model_path.get_file().begins_with("b02_11"): source_bounds = AABB(Vector3(-1.2, - 0.55, -1.15), Vector3(2.4, 2.6, 3.0))
	elif model_path.get_file().begins_with("b02_12"): source_bounds = AABB(Vector3(-1.8, - 0.45, -1.85), Vector3(3.6, 3.0, 3.7))
	elif model_path.get_file().begins_with("b02_13"): source_bounds = AABB(Vector3(-1.45, - 0.5, -1.4), Vector3(2.9, 2.8, 3.6))
	elif model_path.get_file().begins_with("b03_"): source_bounds = AABB(Vector3(-1.2, - 0.6, -1.3), Vector3(2.4, 3.1, 3.3))
	elif model_path.get_file().left(6) in ["b05_25", "b05_26", "b05_27"]: source_bounds = AABB(Vector3(-1.25, - 0.85, -1.55), Vector3(3.1, 3.9, 3.95))
	elif model_path.get_file().begins_with("b05_28"): source_bounds = AABB(Vector3(-2.3, -1.0, -2.05), Vector3(4.65, 4.35, 4.85))
	elif model_path.get_file().left(6) in ["b08_44", "b08_46", "b08_49"]: source_bounds = AABB(Vector3(-2.25, -1.3, -2.3), Vector3(4.5, 5.35, 5.65))
	var actor_bounds: = AABB(source_bounds.position * scale_, source_bounds.size * scale_)
	for mesh in visual.find_children("*", "MeshInstance3D", true, false):
		if not mesh.mesh: continue
		if mesh.global_transform.basis.determinant() == 0.0: continue
		var relative: Transform3D = global_transform.affine_inverse() * mesh.global_transform
		mesh.custom_aabb = relative.affine_inverse() * actor_bounds
	set_meta("pilot_cull_bounds", actor_bounds)
