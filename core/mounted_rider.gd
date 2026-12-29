extends Node3D


var game: Node3D
var actor: Node3D
var horse: Node3D
var visual: Node3D
var sk: Skeleton3D
var hsk: Skeleton3D
var active: = false
var original_pos: = Vector3.ZERO
var source: MeshInstance3D
var original_meshes: Array[Node3D] = []
var original_visibility: Dictionary = {}
var drawn: MeshInstance3D
var stowed: MeshInstance3D
var action_name: = ""
var action_time: = 0.0
var action_length: = 0.56
var action_aim: = Vector3.ZERO
var action_target: Node3D
var bone_map: Dictionary = {}
var saddle_bind: = Transform3D.IDENTITY
var saddle_bone: = -1
var grip_bind: = Vector3.ZERO
var weapon_axis_bind: = Vector3.UP
var weapon_x_bind: = Vector3.RIGHT
var weapon_kind: = "sword"
var weapon_hand: = "R"
var weapon_length: = 1.12
var weapon_grip_world: = Vector3.ZERO
var weapon_tip_world: = Vector3.ZERO
var left_rein_error: = 0.0
var seat_error: = 0.0
var fixed_reins: MeshInstance3D
var fixed_reins_was_visible: bool = false
var live_reins: MeshInstance3D
var live_rein_mesh: ArrayMesh
var live_rein_material: Material
var rein_head_bone: int = -1
var rein_bit_local: Array[Vector3] = []
var rein_hand_endpoints: Array[Vector3] = []
var rein_rendered_segments: int = 0
var finger_pose: Dictionary = {}
var pose_serial: = 0
var old_rider_callback: = 0
var old_horse_callback: = 0
const SELECTED_BONES: = ["Hips", "Chest", "UpperArm.L", "LowerArm.L", "Wrist.L", "Middle1.L", "Middle2.L", "UpperArm.R", "LowerArm.R", "Wrist.R", "Middle1.R", "Middle2.R"]

func configure(g: Node3D) -> void :
	game = g
	name = "MountedRiderPose"

func begin(a: Node3D, h: Node3D) -> void :
	if active and a.visual == visual: return
	if active: finish()
	if not a.has_skeleton() or not h.has_skeleton(): return
	actor = a
	horse = h
	visual = a.visual
	sk = a.rig.skeleton
	hsk = h.rig.skeleton
	if not is_instance_valid(sk) or not is_instance_valid(hsk): return
	active = true
	original_pos = visual.position



	old_rider_callback = actor.rig.player.callback_mode_process
	old_horse_callback = horse.rig.player.callback_mode_process
	actor.rig.player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	horse.rig.player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	actor.rig.player.advance(0.0)
	horse.rig.player.advance(0.0)
	for n in SELECTED_BONES:
		var i: = sk.find_bone(n)
		if i >= 0: bone_map[n] = i
	saddle_bone = hsk.find_bone("Torso2")
	var saddle: = h.visual.find_child("RiderSaddle", true, false) as MeshInstance3D
	if saddle and saddle.skin:
		saddle_bind = _skin_bind(saddle, hsk, "Torso2")
	_begin_live_reins()
	var labels: Dictionary = {"swordsman": "Sword", "monster": "Sword", "dwarf": "StoneforgeWarhammer", "mage": "ArcaneStaff", "elf": "KaelLongbow"}
	weapon_kind = ({"dwarf": "hammer", "mage": "staff", "elf": "bow"} as Dictionary).get(game.current_class, "sword")
	weapon_hand = "L" if weapon_kind == "bow" else "R"
	source = visual.find_child(str(labels.get(game.current_class, "Sword")), true, false) as MeshInstance3D
	for label in ["Sword", "SheathedSword", "StoneforgeWarhammer", "ArcaneStaff", "KaelLongbow"]:
		var n: = visual.find_child(label, true, false) as Node3D
		if is_instance_valid(n) and n is MeshInstance3D and not original_meshes.has(n):
			original_meshes.append(n)
			original_visibility[n] = n.visible
			n.hide()
	if is_instance_valid(source): _make_weapon()
	_load_finger_grip()
	action_name = ""
	action_time = 0.0
	pose_serial += 1

func finish() -> void :
	if not active: return
	active = false
	if is_instance_valid(actor) and actor.has_skeleton(): actor.rig.player.callback_mode_process = old_rider_callback
	if is_instance_valid(horse) and horse.has_skeleton(): horse.rig.player.callback_mode_process = old_horse_callback
	if is_instance_valid(visual):
		visual.position = original_pos
		for n in original_meshes:
			if is_instance_valid(n): n.visible = bool(original_visibility.get(n, true))
	if is_instance_valid(actor): actor._update_weapon_visibility(false)
	if is_instance_valid(fixed_reins): fixed_reins.visible = fixed_reins_was_visible
	if is_instance_valid(live_reins): live_reins.queue_free()
	fixed_reins = null
	live_reins = null
	live_rein_mesh = null
	rein_bit_local.clear()
	rein_hand_endpoints.clear()
	rein_rendered_segments = 0
	if is_instance_valid(drawn): drawn.queue_free()
	if is_instance_valid(stowed): stowed.queue_free()
	drawn = null;stowed = null
	original_meshes.clear()
	original_visibility.clear()
	bone_map.clear()
	finger_pose.clear()
	source = null;actor = null;horse = null;visual = null;sk = null;hsk = null
	action_name = ""
	action_target = null

func _skin_bind(mesh: MeshInstance3D, skeleton: Skeleton3D, bone_name: String) -> Transform3D:
	var bi: = skeleton.find_bone(bone_name)
	for i in range(mesh.skin.get_bind_count()):
		if str(mesh.skin.get_bind_name(i)) == bone_name or (bi >= 0 and mesh.skin.get_bind_bone(i) == bi):
			return mesh.skin.get_bind_pose(i)
	return Transform3D.IDENTITY

func _surface_center(arr: PackedVector3Array) -> Vector3:
	if arr.is_empty(): return Vector3.ZERO
	var low: = arr[0]
	var high: = arr[0]
	for v in arr:
		low = low.min(v);high = high.max(v)
	return (low + high) * 0.5

func _make_weapon() -> void :



	var raw_grip: = Vector3( - 0.00620466, - 0.00085475, 0.014049)
	var raw_axis: = Vector3(0.8873275, 0.00723358, 0.461083).normalized()
	if weapon_kind == "hammer":
		raw_grip = Vector3( - 0.0059, - 0.0012, 0.01458)
		raw_axis = Vector3(0.97, - 0.23, 0.02).normalized()
	elif weapon_kind == "staff":
		raw_grip = Vector3( - 0.0059, - 0.0012, 0.01458)
		raw_axis = Vector3(0.97, - 0.22, 0.04).normalized()
	elif weapon_kind == "bow":
		raw_grip = Vector3(0.0059, - 0.0011, 0.0157)
		raw_axis = Vector3.RIGHT
	var raw_x: = raw_axis.cross(Vector3.UP).normalized()
	var raw_z: = raw_x.cross(raw_axis).normalized()
	var bind: = _skin_bind(source, sk, "Wrist." + weapon_hand)
	grip_bind = bind * raw_grip
	weapon_axis_bind = (bind.basis * raw_axis).normalized()
	weapon_x_bind = (bind.basis * raw_x).normalized()
	var result: = ArrayMesh.new()
	weapon_length = 0.0
	for i in range(source.mesh.get_surface_count()):
		var arrays: = source.mesh.surface_get_arrays(i)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
		var mat: Material = source.get_active_material(i)
		var label: String = str(mat.resource_name).to_lower() if mat else ""
		var xs: = 55.0
		var ys: = 85.0
		var zs: = 45.0
		if weapon_kind == "sword":
			if i <= 1: xs = 42.0;zs = 26.0
			elif "leather" in label: xs = 76.0;zs = 69.0
			elif i >= 4: xs = 62.0;zs = 58.0
		elif weapon_kind == "hammer": xs = 68.0;ys = 68.0;zs = 68.0
		elif weapon_kind == "staff": xs = 52.0;ys = 54.0;zs = 52.0
		elif weapon_kind == "bow": xs = 65.0;ys = 77.0;zs = 65.0
		for j in range(verts.size()):
			var raw: = verts[j] - raw_grip
			var local: = Vector3(raw.dot(raw_x), raw.dot(raw_axis), raw.dot(raw_z))
			var y_scale: = ys
			if weapon_kind == "sword" and local.y > 0.00165: y_scale = 46.0
			var y: float = local.y * ys if y_scale == ys else 0.00165 * ys + (local.y - 0.00165) * y_scale
			verts[j] = Vector3(local.x * xs, y, local.z * zs)
			weapon_length = maxf(weapon_length, y)
			if j < norms.size():
				var n: = norms[j]
				norms[j] = Vector3(n.dot(raw_x) / xs, n.dot(raw_axis) / y_scale, n.dot(raw_z) / zs).normalized()
			if tangents.size() >= 4 * (j + 1):
				var k: = j * 4
				var t: = Vector3(tangents[k], tangents[k + 1], tangents[k + 2])
				t = Vector3(t.dot(raw_x) * xs, t.dot(raw_axis) * y_scale, t.dot(raw_z) * zs).normalized()
				tangents[k] = t.x;tangents[k + 1] = t.y;tangents[k + 2] = t.z
		arrays[Mesh.ARRAY_VERTEX] = verts
		if not norms.is_empty(): arrays[Mesh.ARRAY_NORMAL] = norms
		if not tangents.is_empty(): arrays[Mesh.ARRAY_TANGENT] = tangents
		arrays[Mesh.ARRAY_BONES] = null
		arrays[Mesh.ARRAY_WEIGHTS] = null
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if mat: result.surface_set_material(i, mat)
	drawn = MeshInstance3D.new()
	drawn.name = "MountedCavalryWeaponInHand"
	drawn.mesh = result
	add_child(drawn)
	drawn.top_level = true
	drawn.hide()
	stowed = MeshInstance3D.new()
	stowed.name = "MountedCompactWeaponOnSaddle"
	stowed.mesh = result
	add_child(stowed)
	stowed.top_level = true
	stowed.hide()

func _load_finger_grip() -> void :


	var clip: StringName = &""
	for candidate in actor.rig.available:
		if str(candidate).to_lower().replace("|", "_").ends_with("idle_sword"):
			clip = candidate;break
	if clip == &"": return
	var animation: Animation = actor.rig.player.get_animation(clip)
	if not animation: return
	for i in range(animation.get_track_count()):
		if animation.track_get_type(i) != Animation.TYPE_ROTATION_3D: continue
		var n: = str(animation.track_get_path(i)).get_slice(":", 1)
		if not n.ends_with("." + weapon_hand) or not (n.begins_with("Index") or n.begins_with("Middle") or n.begins_with("Ring") or n.begins_with("Pinky") or n.begins_with("Thumb")): continue
		var bi: = sk.find_bone(n)
		if bi >= 0: finger_pose[bi] = animation.rotation_track_interpolate(i, 0.1)

func request_action(state: String) -> void :
	if not active: return
	if state in ["attack", "heavy", "spell", "ranged"]:
		action_name = state
		action_time = 0.0
		action_length = 0.82 if state == "heavy" else (0.56 if state == "attack" else 0.56)
		action_aim = Vector3.ZERO
		action_target = null


		if is_instance_valid(game.battle):
			var best: = 3.35
			for e in game.battle.enemies:
				if not is_instance_valid(e) or e.dead or not e.visible: continue
				var delta: Vector3 = e.position - actor.position
				var local: Vector3 = actor.global_basis.inverse() * delta
				var d: = Vector2(local.x, local.z).length()
				if d < best and local.x > - 0.15 and local.z < 0.25:
					best = d
					action_target = e
					action_aim = e.position + Vector3.UP * 0.9

func _bone_world(n: String) -> Vector3:
	var i: int = bone_map.get(n, -1)
	if i < 0: return Vector3.INF
	return sk.global_transform * sk.get_bone_global_pose(i).origin

func _saddle_point(raw: Vector3) -> Vector3:
	if saddle_bone < 0: return horse.global_position + horse.global_basis * Vector3(raw.x * 45.0, 1.56, raw.y * 45.0)
	return hsk.global_transform * hsk.get_bone_global_pose(saddle_bone) * saddle_bind * raw

func _aim_bone(segment: String, child: String, target_world: Vector3) -> void :
	var i: int = bone_map.get(segment, -1)
	var ci: int = bone_map.get(child, -1)
	if i < 0 or ci < 0: return
	var p: = sk.get_bone_global_pose(i)
	var old_dir: Vector3 = sk.get_bone_global_pose(ci).origin - p.origin
	var target: Vector3 = sk.global_transform.affine_inverse() * target_world - p.origin
	if old_dir.length() < 1e-05 or target.length() < 1e-05: return
	var q: = Quaternion(old_dir.normalized(), target.normalized())
	var goal: = q * p.basis.orthonormalized().get_rotation_quaternion()
	var parent: = sk.get_bone_parent(i)
	if parent >= 0: goal = sk.get_bone_global_pose(parent).basis.orthonormalized().get_rotation_quaternion().inverse() * goal
	sk.set_bone_pose_rotation(i, goal.normalized())

func _arm_ik(side: String, target_world: Vector3, pole_world: Vector3) -> void :
	var shoulder: = _bone_world("UpperArm." + side)
	var elbow: = _bone_world("LowerArm." + side)
	var wrist: = _bone_world("Wrist." + side)
	if not shoulder.is_finite() or not elbow.is_finite() or not wrist.is_finite(): return
	var l1: = shoulder.distance_to(elbow)
	var l2: = elbow.distance_to(wrist)
	var dir: = target_world - shoulder
	if dir.length() < 0.001: return
	var d: = clampf(dir.length(), absf(l1 - l2) + 0.005, l1 + l2 - 0.008)
	dir = dir.normalized()
	var bend: = pole_world - dir * dir.dot(pole_world)
	if bend.length() < 0.001: bend = actor.global_basis.z - dir * dir.dot(actor.global_basis.z)
	bend = bend.normalized()
	var along: float = (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var height: = sqrt(maxf(0.0, l1 * l1 - along * along))
	var want_elbow: = shoulder + dir * along + bend * height
	var want_wrist: = shoulder + dir * d
	_aim_bone("UpperArm." + side, "LowerArm." + side, want_elbow)
	_aim_bone("LowerArm." + side, "Wrist." + side, want_wrist)

func _rein_pose(side: String, raw: Vector3) -> void :
	var target: = _saddle_point(raw)
	var wrist: = _bone_world("Wrist." + side)
	var palm: = _bone_world("Middle1." + side)
	if not wrist.is_finite() or not palm.is_finite(): return
	var s: float = -1.0 if side == "L" else 1.0
	var pole: = actor.global_basis * Vector3(s * 0.52, - 0.9, 0.2)
	_arm_ik(side, target - (palm - wrist), pole)
	# The first arm rotation also rotates the wrist-to-knuckle offset.
	# Correct that residual using the actual posed hand, preserving both arm
	# segment lengths and the existing outward elbow pole. Keep only a
	# better solution; unreachable reins cannot make the arm stretch.
	var upper: int = bone_map.get("UpperArm." + side, -1)
	var lower: int = bone_map.get("LowerArm." + side, -1)
	var best_error: float = _bone_world("Middle1." + side).distance_to(target)
	if upper >= 0 and lower >= 0:
		var best_upper: Quaternion = sk.get_bone_pose_rotation(upper)
		var best_lower: Quaternion = sk.get_bone_pose_rotation(lower)
		for correction in range(2):
			if best_error <= 0.008: break
			var actual_wrist: Vector3 = _bone_world("Wrist." + side)
			var actual_palm: Vector3 = _bone_world("Middle1." + side)
			_arm_ik(side, actual_wrist + (target - actual_palm), pole)
			var error: float = _bone_world("Middle1." + side).distance_to(target)
			if error >= best_error:
				sk.set_bone_pose_rotation(upper, best_upper)
				sk.set_bone_pose_rotation(lower, best_lower)
				break
			best_error = error
			best_upper = sk.get_bone_pose_rotation(upper)
			best_lower = sk.get_bone_pose_rotation(lower)
	if side == "L": left_rein_error = best_error

# The original authored reins are rigidly skinned to the horse torso.
# Retain that model on all unridden horses. For the mounted player only,
# attach each leather strand to its original rest bit and the posed hand.
func _begin_live_reins() -> void:
	fixed_reins = horse.visual.find_child("RiderReins", true, false) as MeshInstance3D
	rein_head_bone = hsk.find_bone("Head")
	if not is_instance_valid(fixed_reins) or not fixed_reins.mesh or saddle_bone < 0 or rein_head_bone < 0: return
	fixed_reins_was_visible = fixed_reins.visible
	live_rein_material = fixed_reins.get_active_material(0)
	var bit_to_head: Transform3D = hsk.get_bone_global_rest(rein_head_bone).affine_inverse() * hsk.get_bone_global_rest(saddle_bone) * saddle_bind
	# Centers of the two original GLB rein bit-end rings, in raw bind space.
	rein_bit_local = [bit_to_head * Vector3(0.0034, -0.03305, 0.0379364), bit_to_head * Vector3(-0.0034, -0.03305, 0.0379364)]
	live_rein_mesh = ArrayMesh.new()
	live_reins = MeshInstance3D.new()
	live_reins.name = "LiveLeatherReins"
	live_reins.mesh = live_rein_mesh
	live_reins.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(live_reins)
	live_reins.top_level = true
	live_reins.global_transform = Transform3D.IDENTITY
	fixed_reins.hide()

# Submit the identical unindexed leather triangles in one array surface,
# rather than 384 individual vertex/normal/UV renderer calls. Preserve the
# real posed bit and hand attachments, normals, UVs, material and lifecycle.
func _update_live_reins(armed: bool) -> void:
	if not is_instance_valid(live_reins) or not is_instance_valid(fixed_reins) or rein_bit_local.size() != 2: return
	fixed_reins.hide()
	rein_hand_endpoints.clear()
	rein_rendered_segments = 0
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var uvs:=PackedVector2Array()
	var up: Vector3 = horse.global_basis.y.normalized()
	var right: Vector3 = horse.global_basis.x.normalized()
	for i in range(2):
		var side: String = "L" if i == 0 else "R"
		var sign_value: float = 1.0 if i == 0 else -1.0
		var start: Vector3 = hsk.global_transform * hsk.get_bone_global_pose(rein_head_bone) * rein_bit_local[i]
		var resting: bool = armed and (side == weapon_hand or (weapon_kind == "bow" and action_name == "ranged"))
		var end: Vector3 = _saddle_point(Vector3(sign_value * 0.0032, -0.0105, 0.0415)) if resting else _bone_world("Middle1." + side)
		if not end.is_finite(): continue
		rein_hand_endpoints.append(end)
		var points: Array[Vector3] = []
		for k in range(9):
			var f: float = float(k) / 8.0
			points.append(start.lerp(end, f) + (right * -sign_value * 0.055 - up * 0.035) * sin(f * PI))
		for k in range(8):
			var a: Vector3 = points[k]
			var b: Vector3 = points[k + 1]
			var axis: Vector3 = (b - a).normalized()
			var width: Vector3 = axis.cross(up).normalized()
			if width.length_squared() < 0.01: width = right
			var normal: Vector3 = width.cross(axis).normalized()
			var w: Vector3 = width * 0.010
			var h: Vector3 = normal * 0.003
			var offsets: Array[Vector3] = [w+h, -w+h, -w-h, w-h]
			var u0:float=float(k)/8.0
			var u1:float=float(k+1)/8.0
			for face in range(4):
				var next: int = (face + 1) % 4
				var n: Vector3 = (offsets[face] + offsets[next]).normalized()
				var a0:Vector3=a+offsets[face]
				var b0:Vector3=b+offsets[face]
				var b1:Vector3=b+offsets[next]
				var a1:Vector3=a+offsets[next]
				vertices.append(a0);vertices.append(b0);vertices.append(b1);vertices.append(a0);vertices.append(b1);vertices.append(a1)
				normals.append(n);normals.append(n);normals.append(n);normals.append(n);normals.append(n);normals.append(n)
				uvs.append(Vector2(u0,0.0));uvs.append(Vector2(u1,0.0));uvs.append(Vector2(u1,1.0));uvs.append(Vector2(u0,0.0));uvs.append(Vector2(u1,1.0));uvs.append(Vector2(u0,1.0))
			rein_rendered_segments += 1
	live_rein_mesh.clear_surfaces()
	if not vertices.is_empty():
		var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_NORMAL]=normals;arrays[Mesh.ARRAY_TEX_UV]=uvs
		live_rein_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		live_rein_mesh.surface_set_material(0,live_rein_material)

func _wrist_weapon_orientation(axis_world: Vector3) -> Basis:
	var i: int = bone_map.get("Wrist." + weapon_hand, -1)
	if i < 0: return Basis.IDENTITY
	var p: = sk.get_bone_global_pose(i)
	var current: Vector3 = (p.basis * weapon_axis_bind).normalized()
	var target: Vector3 = (sk.global_basis.inverse() * axis_world).normalized()
	var q: = Quaternion(current, target)
	var goal: = q * p.basis.orthonormalized().get_rotation_quaternion()
	var parent: = sk.get_bone_parent(i)
	if parent >= 0: goal = sk.get_bone_global_pose(parent).basis.orthonormalized().get_rotation_quaternion().inverse() * goal
	sk.set_bone_pose_rotation(i, goal.normalized())
	for fi in finger_pose: sk.set_bone_pose_rotation(fi, finger_pose[fi])
	var wrist_pose: = sk.get_bone_global_pose(i)



	var knuckle: = _bone_world("Middle1." + weapon_hand)
	var finger: = _bone_world("Middle2." + weapon_hand)
	var wrist: = _bone_world("Wrist." + weapon_hand)
	weapon_grip_world = knuckle.lerp(finger, 0.12) + (wrist - knuckle) * 0.23 if knuckle.is_finite() and finger.is_finite() and wrist.is_finite() else sk.global_transform * wrist_pose * grip_bind
	var y: Vector3 = (sk.global_basis * wrist_pose.basis * weapon_axis_bind).normalized()
	var x: Vector3 = sk.global_basis * wrist_pose.basis * weapon_x_bind
	x = (x - y * x.dot(y)).normalized()
	if x.length() < 0.001: x = actor.global_basis.x
	var z: = x.cross(y).normalized()
	x = y.cross(z).normalized()
	weapon_tip_world = weapon_grip_world + y * weapon_length
	return Basis(x, y, z)

func _smooth_key(a: Vector3, b: Vector3, f: float) -> Vector3:
	return a.lerp(b, smoothstep(0.0, 1.0, f))

func _strike_targets(f: float, guarding: bool) -> Array[Vector3]:


	var hand: = Vector3(0.26, - 0.15, - 0.17)
	var blade: = Vector3(0.34, 0.94, - 0.12)
	if guarding: return [Vector3(0.16, 0.02, - 0.31), Vector3(0.64, 0.65, - 0.25).normalized()]
	if f < 0.24:
		hand = _smooth_key(Vector3(0.15, - 0.22, - 0.11), Vector3(0.28, 0.1, 0.08), f / 0.24)
		blade = _smooth_key(Vector3(0.32, 0.93, - 0.12), Vector3(0.75, 0.55, 0.37), f / 0.24)
	elif f < 0.52:
		hand = _smooth_key(Vector3(0.28, 0.1, 0.08), Vector3(0.26, - 0.1, - 0.29), (f - 0.24) / 0.28)
		blade = _smooth_key(Vector3(0.75, 0.55, 0.37), Vector3(0.66, - 0.43, - 0.74), (f - 0.24) / 0.28)
	elif f < 0.78:
		hand = _smooth_key(Vector3(0.26, - 0.1, - 0.29), Vector3(0.28, - 0.25, - 0.06), (f - 0.52) / 0.26)
		blade = _smooth_key(Vector3(0.66, - 0.43, - 0.74), Vector3(0.91, - 0.3, 0.34), (f - 0.52) / 0.26)
	else:
		hand = _smooth_key(Vector3(0.28, - 0.25, - 0.06), Vector3(0.16, - 0.17, - 0.18), (f - 0.78) / 0.22)
		blade = _smooth_key(Vector3(0.91, - 0.3, 0.34), Vector3(0.34, 0.94, - 0.12), (f - 0.78) / 0.22)
	return [hand, blade.normalized()]

func _update_materials() -> void :
	if not is_instance_valid(source) or not is_instance_valid(drawn) or not is_instance_valid(stowed): return
	for i in range(source.mesh.get_surface_count()):
		var mat: Material = source.get_active_material(i)
		if drawn.get_surface_override_material(i) != mat:
			drawn.set_surface_override_material(i, mat)
			stowed.set_surface_override_material(i, mat)

func tick(dt: float, a: Node3D, h: Node3D, ground_speed: float, guarding: bool, first_person: bool) -> void :
	if not active or a.visual != visual: begin(a, h)
	if not active: return
	actor.rig.player.advance(dt)
	horse.rig.player.advance(dt)
	sk.force_update_all_bone_transforms()
	hsk.force_update_all_bone_transforms()
	for n in original_meshes:
		if is_instance_valid(n): n.hide()


	var saddle: = _saddle_point(Vector3(0, 0.00075, 0.0351)) + horse.global_basis.y.normalized() * 0.075
	var hip: = _bone_world("Hips")
	if hip.is_finite():
		var delta: = actor.global_basis.inverse() * (saddle - hip)
		visual.position += Vector3(clampf(delta.x, - 0.25, 0.25), clampf(delta.y, - 0.35, 0.35), clampf(delta.z, - 0.25, 0.25))
		seat_error = _bone_world("Hips").distance_to(saddle)

	var armed: = not action_name.is_empty() or guarding
	if armed:
		var f: = clampf(action_time / maxf(0.1, action_length), 0.0, 1.0)
		var axis_world: = Vector3.UP
		if weapon_kind == "bow":
			var shoulder: = _bone_world("UpperArm.L")
			if shoulder.is_finite(): _arm_ik("L", shoulder + actor.global_basis * Vector3( - 0.18, - 0.02, - 0.34), actor.global_basis * Vector3( - 0.8, - 0.4, 0.15))
			if action_name == "ranged":
				var draw_shoulder: = _bone_world("UpperArm.R")
				if draw_shoulder.is_finite():
					_arm_ik("R", draw_shoulder + actor.global_basis * Vector3( - 0.13, 0.03, - 0.2 - 0.1 * sin(f * PI)), actor.global_basis * Vector3(0.8, - 0.3, 0.4))
			else: _rein_pose("R", Vector3( - 0.0032, - 0.0105, 0.0415))
			axis_world = actor.global_basis * Vector3( - 0.12, 0.96, - 0.15)
		else:
			_rein_pose("L", Vector3(0.0032, - 0.0105, 0.0415))
			var targets: = _strike_targets(f, guarding and action_name.is_empty())
			if weapon_kind == "staff": targets = [Vector3(0.17, 0.02, - 0.28 - 0.08 * sin(f * PI)), Vector3(0.25, 0.94, - 0.22)]
			var shoulder: = _bone_world("UpperArm.R")
			if is_instance_valid(action_target) and not action_target.dead:
				action_aim = action_target.position + Vector3.UP * 0.9
			var impact: = smoothstep(0.28, 0.43, f) * (1.0 - smoothstep(0.6, 0.76, f))
			var aim_ok: = action_aim != Vector3.ZERO and weapon_kind in ["sword", "hammer"] and not action_name.is_empty()
			if shoulder.is_finite():
				var hand_target: Vector3 = shoulder + actor.global_basis * targets[0]
				if aim_ok and impact > 0.01:
					var reach: Vector3 = actor.global_basis.inverse() * (action_aim - shoulder)
					if reach.x > 0.1:
						reach = reach.normalized() * 0.49
						reach.x = maxf(reach.x, 0.21)
						reach.y = clampf(reach.y, - 0.36, 0.13)
						reach.z = clampf(reach.z, - 0.32, 0.1)
						hand_target = hand_target.lerp(shoulder + actor.global_basis * reach, impact * 0.85)
				_arm_ik("R", hand_target, actor.global_basis * Vector3(0.72, - 0.6, 0.2))
			axis_world = actor.global_basis * targets[1]
			if aim_ok and impact > 0.01:
				var toward: Vector3 = action_aim - _bone_world("Middle1.R")
				var local: Vector3 = actor.global_basis.inverse() * toward


				if local.x > 0.06:
					local.x = maxf(local.x, 0.08)
					local.y = clampf(local.y, -1.6, 0.3)
					axis_world = axis_world.lerp(actor.global_basis * local.normalized(), impact * 0.96)
		if is_instance_valid(drawn):
			var b: = _wrist_weapon_orientation(axis_world.normalized())
			drawn.global_transform = Transform3D(b, weapon_grip_world)
	else:
		_rein_pose("L", Vector3(0.0032, - 0.0105, 0.0415))
		_rein_pose("R", Vector3( - 0.0032, - 0.0105, 0.0415))
	if is_instance_valid(drawn) and is_instance_valid(stowed):


		var right: = horse.global_basis.x.normalized()
		var forward: Vector3 = - horse.global_basis.z.normalized()
		var up: = horse.global_basis.y.normalized()
		var reserve_grip: = saddle + right * 0.43 + up * 0.02 - forward * 0.17
		var y: Vector3 = (right * 0.12 - up * 0.47 - forward * 0.88).normalized()
		var x: = up.cross(y).normalized()
		var z: = x.cross(y).normalized()
		stowed.global_transform = Transform3D(Basis(x, y, z), reserve_grip)
		stowed.visible = not armed and not first_person
		drawn.visible = armed and not first_person
		_update_materials()
	sk.force_update_all_bone_transforms()
	_update_live_reins(armed)
	if not action_name.is_empty():
		action_time += dt
		if action_time >= action_length:
			action_name = ""
