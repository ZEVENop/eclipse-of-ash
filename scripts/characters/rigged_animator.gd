class_name RiggedAnimator
extends Node
## RiggedAnimator v0.5.2 — procedural stride/swing for the
## locked static heroes (medieval knight / wizard / elf /
## dwarf). If a Mixamo auto-rigged version of the exact knight
## mesh drops in, its AnimationPlayer clips are auto-detected
## by name (idle/walk/run/attack/...) and take over locomotion
## with zero code rewrites; procedural overlay stays subtle.
## KayKit chibi + Quaternius KnightCharacter deleted forever.

var _ap: AnimationPlayer
var _pivot: Node3D
var _root: Node3D
var _class_id: String = "knight"
var _current: String = ""
var _action_until: float = 0.0
var _prev_arm_r: float = 0.0
var _dead: bool = false
var _phase: float = 0.0
var _time: float = 0.0
var _swing_t: float = 9.0
var _swing_dur: float = 0.42
var _speed: float = 0.0
var _grounded: bool = true
var _seated: float = 0.0
var _aiming: bool = false
var _blocking: bool = false
var _clips: Dictionary = {}
var _dust: Array = []
var _last_stride: int = 0
var _smooth_speed: float = 0.0
var _move_blend: float = 0.0
var _running: bool = false
var _skel: Skeleton3D
var _bones: Dictionary = {} ## name -> [index, base_pose_quat]
var _axe: Node3D
var _axe_rest: Vector3

const CLIP_KEYS := {
	"draw":["draw"], "sheathe":["sheathe"],
	"idle": ["idle"], "walk": ["walk"], "run": ["run", "sprint"],
	"jump": ["jump"], "melee": ["slash", "attack", "swing", "cleave"],
	"pow": ["spin", "special", "power"], "death": ["death", "die"],
	"roll": ["roll", "dodge"], "block": ["block"], "cast": ["cast"],
}


func setup(ap: AnimationPlayer, class_id: String,
		pivot: Node3D = null, root: Node3D = null) -> void:
	_ap = ap
	_class_id = class_id
	_pivot = pivot
	_root = root
	process_priority = 100
	if _root != null:
		_skel = _root.find_child("Skeleton3D", true, false) \
			as Skeleton3D
		_axe = _root.find_child("AdultAxe", true, false) as Node3D
		if _axe != null:
			_axe_rest = _axe.rotation
	if _skel != null and (_ap == null or _ap.get_animation_list().is_empty()):
		# Quaternius modular adults: real skeleton, zero clips.
		# Cache base pose (arms already posed down) so _process
		# can drive true leg/arm bone swing procedurally.
		for bone_name in ["Hips", "Chest", "Head",
				"UpperLeg.L", "UpperLeg.R",
				"LowerLeg.L", "LowerLeg.R",
				"Foot.L", "Foot.R",
				"UpperArm.L", "UpperArm.R",
				"LowerArm.L", "LowerArm.R"]:
			var bi := _skel.find_bone(bone_name)
			if bi >= 0:
				_bones[bone_name] = [bi,
					_skel.get_bone_pose_rotation(bi)]
	if _ap != null:
		for anim_name in _ap.get_animation_list():
			var low := anim_name.to_lower()
			for key in CLIP_KEYS:
				if _clips.has(key):
					continue
				for needle in CLIP_KEYS[key]:
					if needle in low:
						_clips[key] = anim_name
						break
		for key in ["idle", "walk", "run"]:
			if _clips.has(key):
				_ap.get_animation(_clips[key]).loop_mode = \
					Animation.LOOP_LINEAR
		_play("idle", 1.0)


func has_skeletal_clips() -> bool:
	return _clips.has("walk")


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _play(key: String, speed_scale: float = 1.0) -> void:
	if _ap == null or not _clips.has(key):
		return
	var anim_name: String = _clips[key]
	if _current != anim_name:
		_current = anim_name
		_ap.play(anim_name, 0.30, speed_scale) # weighty blend
	else:
		_ap.speed_scale = speed_scale


## One-shot: pow/cast/shoot/hit/death/melee/block_hit/roll.
## Procedural torso twist + lunge always runs, synced with the
## slash arc VFX, so the weapon visibly moves with the slash.
func play_action(kind: String) -> void:
	if _dead and kind != "death":
		return
	_swing_t = 0.0
	_swing_dur = 0.55 if kind == "pow" else 0.42
	if kind == "death":
		_dead = true
	_action_until = _now() + _swing_dur
	if _ap == null or _clips.is_empty():
		return
	var key := "melee"
	var speed_scale := 1.45
	match kind:
		"draw","sheathe":
			key = kind
			speed_scale = 1.0
		"pow":
			key = "pow" if _clips.has("pow") else ("cast" if _clips.has("cast") else "melee")
			speed_scale = 1.1
		"death":
			key = "death"
			speed_scale = 1.0
		"roll":
			key = "roll"
		"hit", "block_hit":
			key = "block" if _clips.has("block") else "idle"
			speed_scale = 1.8
	if not _clips.has(key):
		return
	_current = _clips[key]
	_ap.play(_current, 0.08, speed_scale)
	_action_until = _now() + _ap.get_animation(_current).length \
		/ speed_scale * 0.92


func set_locomotion(speed: float, grounded: bool,
		overrides: Dictionary) -> void:
	if _dead:
		return
	_speed = speed
	_grounded = grounded
	_seated = float(overrides.get("seated", 0.0))
	_aiming = bool(overrides.get("aiming", false))
	_blocking = bool(overrides.get("blocking", false))
	var arm_r := float(overrides.get("arm_r_weight", 0.0))
	if arm_r > 0.55 and _prev_arm_r <= 0.55 and _seated < 0.5:
		# Mage/Elf never swing staff/bow like a sword.
		play_action("shoot" if _class_id in ["mage", "elf"] else "melee")
	_prev_arm_r = arm_r
	if _clips.is_empty() or _now() < _action_until:
		return
	if _seated > 0.5 or _blocking or _aiming or speed < 0.25:
		_play("idle", 1.0)
	elif not grounded:
		_play("jump", 1.0)
	else:
		# Hysteresis: never flip walk<->run (clip reset) at threshold.
		if _running and speed < 4.2:
			_running = false
		elif not _running and speed > 4.6:
			_running = true
		if _running:
			_play("run", clampf(_smooth_speed / 6.0, 0.85, 1.10))
		else:
			# Natural stride: 1.0x at the 2.6 m/s walk speed.
			_play("walk", clampf(_smooth_speed / 2.6, 0.85, 1.05))


func _spawn_dust(side: float) -> void:
	if _root == null or _dust.size() >= 6:
		return
	var puff := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.06
	sphere.height = 0.08
	sphere.radial_segments = 8
	sphere.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.72, 0.66, 0.55, 0.18)
	sphere.material = mat
	puff.mesh = sphere
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(puff)
	# World-space: puff stays at the heel plant, never trails the
	# moving hero as an orphan floating blob.
	puff.top_level = true
	puff.global_position = _root.global_position \
		+ _root.global_transform.basis * Vector3(0.16 * side, 0.04, 0.18)
	_dust.append([puff, 0.0])


func _process(delta: float) -> void:
	_time += delta
	_swing_t += delta
	for i in range(_dust.size() - 1, -1, -1):
		var entry: Array = _dust[i]
		entry[1] = float(entry[1]) + delta
		var puff := entry[0] as MeshInstance3D
		if not is_instance_valid(puff) or float(entry[1]) > 0.35:
			if is_instance_valid(puff):
				puff.queue_free()
			_dust.remove_at(i)
			continue
		var t := float(entry[1]) / 0.35
		puff.scale = Vector3.ONE * (1.0 + t * 1.2)
		puff.global_position.y += delta * 0.05
		var m := (puff.mesh as SphereMesh).material \
			as StandardMaterial3D
		m.albedo_color.a = 0.18 * (1.0 - t)
	if _pivot == null:
		return
	_smooth_speed = lerpf(_smooth_speed, _speed,
		1.0 - exp(-8.0 * delta))
	var skeletal := has_skeletal_clips()
	if skeletal:
		# ZERO procedural tilt/bob/lean/swing on skeletal Knight:
		# Mixamo clips own all motion, pivot stays identity so
		# root motion can never drift/tilt the hero.
		_pivot.position = Vector3.ZERO
		_pivot.rotation = Vector3.ZERO
		_pivot.scale = Vector3.ONE
		return
	# v0.5.6 smooth gait for static Mage/Elf/Dwarf (0-bone
	# meshes) + true bone swing for skeleton-but-no-clip
	# Quaternius adults. Phase is DISTANCE-driven: one full
	# cycle (2 steps) per cycle_len metres travelled, so the
	# bob/sway cadence always matches ground speed — no
	# skating glide, no jerky hopping. All curves are pure
	# sinusoids of the cycle angle (C1-continuous).
	var target_move := clampf(_smooth_speed / 2.4, 0.0, 1.0) \
		if _grounded else 0.0
	if _seated > 0.5:
		target_move = 0.0
	_move_blend = lerpf(_move_blend, target_move,
		1.0 - exp(-6.0 * delta))
	var moving := _move_blend
	# Per-class gait character.
	var cycle_len := clampf(1.7 + _smooth_speed * 0.30, 1.9, 3.7)
	var bob_amp := 0.045
	var roll_amp := 0.055
	var yaw_amp := 0.085
	match _class_id:
		"elf": # light, long stride, minimal bob
			cycle_len *= 1.12
			bob_amp = 0.034
			roll_amp = 0.042
			yaw_amp = 0.10
		"mage": # robe sway, stately
			cycle_len *= 1.05
			bob_amp = 0.030
			roll_amp = 0.065
			yaw_amp = 0.07
		"dwarf": # short heavy stomping stride
			cycle_len *= 0.78
			bob_amp = 0.058
			roll_amp = 0.085
			yaw_amp = 0.11
	if _grounded and _seated < 0.5:
		_phase += delta * _smooth_speed / cycle_len * moving
	var theta := _phase * TAU
	var step_idx := int(floor(_phase * 2.0))
	if moving > 0.4 and step_idx != _last_stride:
		_last_stride = step_idx
		_spawn_dust(1.0 if step_idx % 2 == 0 else -1.0)
	# Vertical: dip at each foot plant, rise at mid-stance —
	# two smooth humps per cycle, never a cusp.
	var bounce := -cos(theta * 2.0) * bob_amp * moving
	var roll := sin(theta) * roll_amp * moving
	var yaw := sin(theta) * yaw_amp * moving
	var lean := -0.05 * moving \
		- clampf((_smooth_speed - 4.3) * 0.045, 0.0, 0.09) \
		+ sin(theta * 2.0) * 0.016 * moving
	var y := bounce + bob_amp * moving
	var surge := sin(theta * 2.0) * 0.022 * moving
	if _seated > 0.5:
		y -= 0.52
		lean = 0.06
	elif not _grounded:
		y += 0.04
		lean -= 0.08
	if _aiming:
		lean -= 0.07
		yaw += 0.18
	if _blocking:
		y -= 0.05
		lean -= 0.06
	var swing_sweep := 0.0
	if _swing_t < _swing_dur:
		var t := _swing_t / _swing_dur
		swing_sweep = sin(t * PI)
		if _class_id in ["mage", "elf"]:
			lean += 0.10 * swing_sweep
			yaw += 0.08 * swing_sweep
			surge += 0.10 * swing_sweep
		else:
			yaw += lerpf(-0.65, 0.75, t) * swing_sweep
			lean -= 0.22 * swing_sweep
			y += 0.04 * swing_sweep
			surge -= 0.22 * swing_sweep
	if _dead and _clips.has("death"):
		return
	if _dead:
		_pivot.rotation.x = move_toward(_pivot.rotation.x,
			-PI / 2.0 + 0.12, delta * 3.0)
		_pivot.position.y = move_toward(_pivot.position.y, 0.18,
			delta * 1.5)
		return
	var breathe := 1.0 + sin(_time * 2.0) * 0.012 * (1.0 - moving)
	var squash := 1.0 - (0.5 + 0.5 * cos(theta * 2.0)) \
		* 0.012 * moving
	_pivot.scale = Vector3(breathe, breathe * squash, breathe)
	_pivot.position.x = sin(theta) * 0.032 * moving
	_pivot.position.y = y + sin(_time * 2.0) * 0.008 * (1.0 - moving)
	_pivot.position.z = surge
	_pivot.rotation = Vector3(lean, yaw, roll)
	# Weapon-pivot arm illusion: dwarf axe counter-swings
	# against the stride like a carried arm.
	if _axe != null and is_instance_valid(_axe):
		_axe.rotation = _axe_rest + Vector3(
			sin(theta) * 0.28 * moving
				- swing_sweep * 1.5,
			0.0, sin(theta) * 0.10 * moving)
	_drive_bones(theta, moving, swing_sweep)


## True leg/arm swing for skeleton-without-clips models
## (Quaternius witch/adventurers/guards/NPCs): hip swing,
## knee flexion on swing-through, ankle roll, arm
## counter-swing, chest counter-yaw. Base pose captured in
## setup() (arms-down) is composed, never overwritten.
func _drive_bones(theta: float, moving: float,
		swing_sweep: float) -> void:
	if _skel == null or _bones.is_empty():
		return
	var amp := moving
	var hip := sin(theta) * 0.55 * amp
	var knee_l := maxf(0.0, sin(theta - 0.9)) * 0.85 * amp
	var knee_r := maxf(0.0, sin(theta + PI - 0.9)) * 0.85 * amp
	var arm := sin(theta) * 0.42 * amp
	var seated := _seated
	_set_bone("UpperLeg.L", Vector3(hip - seated * 1.35, 0, 0.03 * amp))
	_set_bone("UpperLeg.R", Vector3(-hip - seated * 1.35, 0, -0.03 * amp))
	_set_bone("LowerLeg.L", Vector3(-knee_l - seated * 1.25, 0, 0))
	_set_bone("LowerLeg.R", Vector3(-knee_r - seated * 1.25, 0, 0))
	_set_bone("Foot.L", Vector3(sin(theta + 0.6) * 0.30 * amp, 0, 0))
	_set_bone("Foot.R", Vector3(sin(theta + PI + 0.6) * 0.30 * amp, 0, 0))
	var aim_raise := 0.85 if _aiming else 0.0
	_set_bone("UpperArm.L", Vector3(-arm + aim_raise, 0, 0))
	_set_bone("UpperArm.R", Vector3(arm + aim_raise
		+ swing_sweep * 1.6, 0, 0))
	_set_bone("LowerArm.L", Vector3(0.25 * amp
		+ maxf(0.0, -arm) * 0.5, 0, 0))
	_set_bone("LowerArm.R", Vector3(0.25 * amp
		+ maxf(0.0, arm) * 0.5 + swing_sweep * 0.5, 0, 0))
	_set_bone("Chest", Vector3(0.03 * amp, -sin(theta) * 0.10 * amp, 0))
	_set_bone("Head", Vector3(sin(theta * 2.0) * 0.02 * amp,
		sin(theta) * 0.04 * amp, 0))


func _set_bone(bone_name: String, euler: Vector3) -> void:
	var entry: Array = _bones.get(bone_name, [])
	if entry.is_empty():
		return
	var q := Quaternion.from_euler(euler)
	_skel.set_bone_pose_rotation(int(entry[0]),
		(entry[1] as Quaternion) * q)
