class_name HeroModels
extends RefCounted
## HeroModels v0.5.2 — tall adult heroes only.
## Knight: LOCKED knight__medieval-knight-character.glb
## (white tabard + plate + shield + sword, user-approved look).
## Never swap it again; Mixamo-rigged version of this exact
## mesh drops in via the MixamoAnimHook AnimationPlayer.
## Mage/Elf/Dwarf: tall static GLBs (wizard hooded / elf
## archer / dwarf king + war axe) with procedural bounce/tilt/
## swing from RiggedAnimator — never glide, never chibi.
## Witch/adventurer/guard/king/princess/villager: Quaternius
## modular adults (~1.83 m), procedural locomotion.
## KayKit chibi pack permanently deleted from res://.

const PATHS := {
	"knight":"res://assets/mixamo_dropin/knight.glb",
	"witch": "res://assets/models/adult_heroes/Witch_Animated.glb",
	"adventurer_m": "res://assets/models/adult_heroes/Hero_Men_Adventurer.glb",
	"adventurer_w": "res://assets/models/adult_heroes/Hero_Women_Adventurer.glb",
	"guard_woman": "res://assets/models/adult_heroes/Guard_Women_Soldier.glb",
	"king": "res://assets/models/adult_heroes/NPC_King.glb",
	"princess": "res://assets/models/adult_heroes/NPC_Princess_Medieval.glb",
	"villager": "res://assets/models/adult_heroes/NPC_Villager_Farmer.glb",
}
## Target height (m), source AABB height (m), source AABB min-y.
const SPECS := {
	"knight":[1.82,1.82,0.0],
	"witch": [1.78, 2.045, 0.0],
	"adventurer_m": [1.82, 1.856, 0.0],
	"adventurer_w": [1.78, 1.828, 0.0],
	"guard_woman": [1.80, 1.830, 0.0],
	"king": [1.86, 1.904, 0.0],
	"princess": [1.76, 1.877, 0.0],
	"villager": [1.80, 1.856, 0.0],
}
static var _cache: Dictionary = {}


static func _scene(key: String) -> PackedScene:
	if _cache.has(key):
		return _cache[key]
	var path: String = PATHS.get(key, "")
	var scene: PackedScene = null
	if path != "" and ResourceLoader.exists(path):
		scene = load(path) as PackedScene
	_cache[key] = scene
	return scene


static func available(class_id: String) -> bool:
	return _scene(_key_for(class_id, {})) != null


static func _key_for(class_id: String, opts: Dictionary) -> String:
	var variant := String(opts.get("hero_variant", ""))
	if variant != "" and PATHS.has(variant):
		return variant
	match class_id:
		"witch", "king", "princess", "villager":
			return class_id
		_:
			return "knight"


## Build adult hero under parent; null when asset missing
## (caller falls back to procedural, clone stays runnable).
static func build(class_id: String, parent: Node,
		opts: Dictionary = {}) -> Node3D:
	var key := _key_for(class_id, opts)
	var scene := _scene(key)
	if scene == null:
		return null
	var root := Node3D.new()
	root.name = "Visuals"
	root.set_meta("hero_glb", key)
	root.set_meta("rigged", true)
	root.set_meta("adult_hero", true)
	root.set_meta("height_m", float(SPECS[key][0]))
	root.scale = Vector3.ONE * float(opts.get("scale", 1.0))
	parent.add_child(root)
	var pivot := Node3D.new()
	pivot.name = "AnimPivot"
	root.add_child(pivot)
	var spec: Array = SPECS[key]
	var s := float(spec[0]) / float(spec[1])
	var inner := scene.instantiate() as Node3D
	inner.name = "AdultGLB"
	inner.scale = Vector3.ONE * s
	inner.position = Vector3(0, -float(spec[2]) * s, 0)
	inner.rotation.y = PI # models face +Z; game faces -Z
	pivot.add_child(inner)
	_strip_base_disk(inner)
	_tune(inner, key, opts)
	if key in ["witch", "adventurer_m", "adventurer_w",
			"guard_woman", "king", "princess", "villager"]:
		_pose_arms_down(inner, key in ["witch", "adventurer_w", "guard_woman", "princess"])
	# Animation driver: procedural stride/swing for all heroes;
	# skeletal clips auto-detected if a Mixamo rig drops in.
	var ap := inner.find_child("AnimationPlayer", true, false) \
		as AnimationPlayer
	# Mixamo hook: ANY hero whose skeleton is Mixamo-rigged
	# (Paladin now; Mage/Elf/Dwarf when user-supplied Mixamo
	# FBX versions land) reuses the shared paladin clip
	# library — idle/walk/run/slash/cast/jump/death with
	# zero code rewrites. Static GLBs keep smooth procedural.
	var mixamo_skel := inner.find_child("Skeleton3D", true, false) \
		as Skeleton3D
	var is_mixamo := mixamo_skel != null \
		and mixamo_skel.find_bone("mixamorig_Hips") >= 0
	if is_mixamo and ap != null:
		var lib_path := "res://assets/models/paladin/paladin_anims.res"
		if ResourceLoader.exists(lib_path):
			var lib := load(lib_path) as AnimationLibrary
			if lib != null and not ap.has_animation_library("paladin"):
				ap.add_animation_library("paladin", lib)
				# Rename default clip usage: RiggedAnimator finds
				# paladin/idle etc by substring.
	if ap == null:
		ap = AnimationPlayer.new()
		inner.add_child(ap)
	if ap.get_animation_list().is_empty():
		# Mixamo drop-in hook: future auto-rigged exact mesh
		# ships clips here; empty hook marks the slot for now.
		ap.name = "MixamoAnimHook"
	var animator := RiggedAnimator.new()
	animator.name = "RiggedAnimator"
	root.add_child(animator)
	animator.setup(ap, key, pivot, root)
	# Compatibility anchors for sheathe/locomotion lookups.
	for def in [["ArmR", Vector3(0.42, 1.42, 0)],
			["ArmL", Vector3(-0.42, 1.42, 0)],
			["RightHand", Vector3(0.48, 0.95, -0.05)],
			["LeftHand", Vector3(-0.48, 0.95, -0.05)],
			["LegL", Vector3(0.16, 0.92, 0)],
			["LegR", Vector3(-0.16, 0.92, 0)]]:
		var anchor := Node3D.new()
		anchor.name = def[0]
		anchor.position = def[1]
		root.add_child(anchor)
	var sword := Node3D.new()
	sword.name = {"mage": "Staff", "elf": "Bow",
		"dwarf": "Axe"}.get(class_id, "Sword")
	root.get_node("ArmR").add_child(sword)
	var shield := Node3D.new()
	shield.name = "Shield"
	root.get_node("ArmL").add_child(shield)
	return root


static func _tune(node: Node, key: String, opts: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var aabb := mi.get_aabb()
		if aabb.size.y < 0.09 and aabb.size.x > 0.45 and aabb.size.z > 0.45:
			mi.visible = false # built-in base disk/pedestal
			return
		mi.visibility_range_end = 40.0
		mi.visibility_range_end_margin = 10.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mi.mesh != null:
			for surf in mi.mesh.get_surface_count():
				var mat := mi.get_surface_override_material(surf)
				if mat == null:
					mat = mi.mesh.surface_get_material(surf)
				if mat is StandardMaterial3D:
					var dup := (mat as StandardMaterial3D).duplicate() \
						as StandardMaterial3D
					var c := dup.albedo_color
					var grey := (c.r + c.g + c.b) / 3.0
					var dark := 1.0 if key == "knight" else 0.72
					dup.albedo_color = Color(
						lerpf(c.r, grey, 0.0 if key == "knight" else 0.28) * dark,
						lerpf(c.g, grey, 0.0 if key == "knight" else 0.28) * dark,
						lerpf(c.b, grey, 0.0 if key == "knight" else 0.28) * (dark + (0.0 if key == "knight" else 0.05)), c.a)
					if key == "knight":
						dup.metallic = 0.55
						dup.roughness = 0.38

						dup.albedo_color = Color(c.r * 1.32, c.g * 1.29, c.b * 1.36, c.a)
					else:
						dup.roughness = 0.92
					mi.set_surface_override_material(surf, dup)
	for child in node.get_children():
		_tune(child, key, opts)


## Modular adults ship in T-pose with no clips: drop arms to a
## natural stand (procedural pivot motion carries walk/swing).
static func _pose_arms_down(inner: Node3D, flip: bool = false) -> void:
	var skel := inner.find_child("Skeleton3D", true, false) \
		as Skeleton3D
	if skel == null:
		return
	for side in ["L", "R"]:
		var i := skel.find_bone("UpperArm." + side)
		if i < 0:
			continue
		var q := Quaternion(Vector3(0, 0, 1),
			deg_to_rad((68.0 if side == "L" else -68.0) * (-1.0 if flip else 1.0)))
		skel.set_bone_pose_rotation(i, q
			* skel.get_bone_rest(i).basis.get_rotation_quaternion())


## Remove baked flat pedestal triangles (all verts near ground
## plane and far from centre) from single-mesh hero GLBs.
static func _strip_base_disk(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() == 1:
			var arrays := mi.mesh.surface_get_arrays(0)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if idx.size() >= 3 and verts.size() > 0:
				var min_y := INF
				for v in verts:
					min_y = minf(min_y, v.y)
				var kept := PackedInt32Array()
				var removed := 0
				for t in range(0, idx.size() - 2, 3):
					var disk := true
					for k in 3:
						var v := verts[idx[t + k]]
						if v.y > min_y + 0.13 or Vector2(v.x, v.z).length() < 0.27:
							disk = false
					if disk:
						removed += 1
					else:
						kept.append(idx[t]); kept.append(idx[t + 1]); kept.append(idx[t + 2])
				if removed > 20:
					arrays[Mesh.ARRAY_INDEX] = kept
					var mesh := ArrayMesh.new()
					mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
					mesh.surface_set_material(0, mi.mesh.surface_get_material(0))
					mi.mesh = mesh
	for child in node.get_children():
		_strip_base_disk(child)


static func _attach_paladin_sword(inner: Node3D) -> void:
	var skel := inner.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		return
	var attach := BoneAttachment3D.new()
	attach.name = "PaladinSwordAttach"
	attach.bone_name = "mixamorig_RightHand"
	skel.add_child(attach)
	var sword := Node3D.new()
	sword.name = "PaladinSword"
	# Grip at hilt, blade up/forward along the hand — the old
	# flat 90deg X stabbed sideways through the hip at idle.
	sword.position = Vector3(0, 0.02, -0.03)
	sword.rotation_degrees = Vector3(-125, 0, -10)
	sword.scale = Vector3.ONE * 95.0 # Mixamo armature is cm-scaled
	attach.add_child(sword)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.72, 0.76, 0.82)
	steel.metallic = 0.85
	steel.roughness = 0.32
	var blade := MeshInstance3D.new()
	var bm := PrismMesh.new()
	bm.size = Vector3(0.055, 0.95, 0.012)
	bm.material = steel
	blade.mesh = bm
	blade.position = Vector3(0, 0.55, 0)
	sword.add_child(blade)
	var guard := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 0.025
	gm.bottom_radius = 0.025
	gm.height = 0.22
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.55, 0.42, 0.20)
	gold.metallic = 0.7
	gm.material = gold
	guard.mesh = gm
	guard.position = Vector3(0, 0.07, 0)
	guard.rotation_degrees = Vector3(0, 0, 90)
	sword.add_child(guard)
	var grip := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.022
	cm.bottom_radius = 0.022
	cm.height = 0.16
	var leather := StandardMaterial3D.new()
	leather.albedo_color = Color(0.25, 0.16, 0.10)
	cm.material = leather
	grip.mesh = cm
	grip.position = Vector3(0, -0.02, 0)
	sword.add_child(grip)


## Heater shield, two skeletal homes (v0.5.7): drawn on the
## LeftForeArm, sheathed flat on the Spine2 back. The
## SheatheController toggles which copy is visible, so the
## shield never floats beside the body. NPC knights (no
## controller) keep the arm shield drawn.
static func _shield_mesh() -> Node3D:
	var shield := Node3D.new()
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.36, 0.40, 0.48)
	steel.metallic = 0.65
	steel.roughness = 0.42
	var crimson := StandardMaterial3D.new()
	crimson.albedo_color = Color(0.45, 0.10, 0.12)
	crimson.roughness = 0.7
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.55, 0.42, 0.20)
	gold.metallic = 0.7
	var plate := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.52, 0.58, 0.045)
	pm.material = crimson
	plate.mesh = pm
	plate.position = Vector3(0, 0.10, 0)
	shield.add_child(plate)
	var point := MeshInstance3D.new()
	var tm := PrismMesh.new()
	tm.size = Vector3(0.52, 0.30, 0.045)
	tm.material = crimson
	point.mesh = tm
	point.position = Vector3(0, -0.34, 0)
	point.rotation_degrees = Vector3(0, 0, 180)
	shield.add_child(point)
	var cross_v := MeshInstance3D.new()
	var cvm := CapsuleMesh.new()
	cvm.radius = 0.05
	cvm.height = 0.72
	cvm.material = gold
	cross_v.mesh = cvm
	cross_v.position = Vector3(0, 0.02, -0.035)
	cross_v.scale = Vector3(1, 1, 0.25)
	shield.add_child(cross_v)
	var cross_h := MeshInstance3D.new()
	var chm := CapsuleMesh.new()
	chm.radius = 0.05
	chm.height = 0.40
	chm.material = gold
	cross_h.mesh = chm
	cross_h.position = Vector3(0, 0.16, -0.035)
	cross_h.rotation_degrees = Vector3(0, 0, 90)
	cross_h.scale = Vector3(1, 1, 0.25)
	shield.add_child(cross_h)
	return shield


static func _attach_paladin_shields(inner: Node3D) -> void:
	var skel := inner.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		return
	# Drawn: strapped to the left forearm, face outward.
	var arm_attach := BoneAttachment3D.new()
	arm_attach.name = "PaladinShieldArmAttach"
	arm_attach.bone_name = "mixamorig_LeftForeArm"
	skel.add_child(arm_attach)
	var arm_shield := _shield_mesh()
	arm_shield.name = "PaladinShieldArm"
	arm_shield.scale = Vector3.ONE * 95.0 # cm armature
	arm_shield.position = Vector3(-8.0, 12.0, 0.0) # cm bone units
	arm_shield.rotation_degrees = Vector3(0, 0, 90)
	arm_attach.add_child(arm_shield)
	# Sheathed: flat against the back (Spine2), face rearward.
	var back_attach := BoneAttachment3D.new()
	back_attach.name = "PaladinShieldBackAttach"
	back_attach.bone_name = "mixamorig_Spine2"
	skel.add_child(back_attach)
	var back_shield := _shield_mesh()
	back_shield.name = "PaladinShieldBack"
	back_shield.scale = Vector3.ONE * 95.0
	back_shield.position = Vector3(14.0, -6.0, -23.0) # cm bone units: 0.24 m behind spine
	back_shield.rotation_degrees = Vector3(8, 90, 0) # flat on back
	back_shield.visible = false
	back_attach.add_child(back_shield)
