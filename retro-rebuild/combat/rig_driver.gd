class_name RigDriver
extends RefCounted
## Resolves actual imported AnimationPlayer clips instead of inventing procedural
## movement. Integrators retain the authoritative CharacterBody3D movement/physics.
## Usage: var rig := RigDriver.new().bind(model, "humanoid")
##        rig.locomotion(velocity.length(), 2.35, 5.2)
##        rig.trigger("attack")  # lock on non-looping clip until animation finishes
##        rig.play_state("guard", 0.0)
## All names resolved are exact imported StringNames (including library prefixes).

const ALIASES: Dictionary = {
    "idle": ["idle_neutral", "idle", "idle_loop", "idle_a", "unarmed_idle", "idle_b"],
    "walk": ["walk", "walk_loop", "walking_a", "walking_b", "walking_c", "walking", "locomotion_walk_forward"],
    "run": ["run", "run_loop", "running_a", "running_b", "running_c", "running", "gallop", "sprint", "sprint_loop", "jog_fwd_loop", "jog_forward", "jog"],
    "attack": ["2h_melee_attack_slice", "sword_slash", "sword_attack", "sword_regular_a", "attack", "bite_front", "melee_attack", "attack_melee", "1h_melee_attack_slice_diagonal", "1h_melee_attack_slice_horizontal", "2h_melee_attack_chop", "weapon", "punch", "unarmed_melee_attack_punch_a", "melee_attack_01", "attack_1"],
    "heavy": ["2h_melee_attack_chop", "2h_melee_attack_spin", "1h_melee_attack_chop", "sword_slash", "sword_heavy_combo", "attack_hard", "attack", "weapon", "punch"],
    "guard": ["blocking", "block", "idle_shield_loop", "sword_idle", "2h_melee_idle", "idle_sword", "idle_combat", "idle"],
    "parry": ["block_hit", "block_attack", "sword_block", "block", "hitreact", "hit_a"],
    "dodge": ["dodge_forward", "dodge_backward", "roll", "roll_forward", "dodge_left", "jump"],
    "hit": ["hit_receive", "hitrecieve", "hitreact", "hit_react", "hit_chest", "hit_a", "hit_b", "hitrecieve_2"],
    "death": ["death_a", "death", "death01", "death_1", "death_b", "dead"],
    "interact": ["interact", "interact_loop", "wave", "use_item", "pickup", "talk", "talk_loop"],
    "talk": ["talk", "talk_loop", "wave", "interact", "idle_neutral", "idle"],
    "spell": ["spellcast_shoot", "spell_simple_shoot", "spellcast_long", "spellcast_raise", "spellcasting", "spellcast_summon", "cast_spell", "cast", "gun_shoot", "attack", "bite_front", "weapon"],
    "ranged": ["2h_ranged_shoot", "1h_ranged_shoot", "gun_shoot", "ranged_attack", "attack", "weapon"],
    "jump": ["jump_full_short", "jump_start", "jump", "jump_loop"],
    "mount": ["mounted_idle", "mounted_loop", "horse_riding", "riding_loop", "ride", "driving_loop", "sitting_idle_loop", "sit_chair_idle"],
    "rest": ["sit_floor_idle", "idle_eating", "sit_chair_idle", "idle"]
}
const LOOPS: PackedStringArray = ["idle", "walk", "run", "guard", "talk", "rest", "mount"]
var player: AnimationPlayer
var skeleton: Skeleton3D
var root: Node
var role: String = "humanoid"
var clips: Dictionary = {}
var current_state: String = ""
var action_locked: bool = false
var available: PackedStringArray = PackedStringArray()

func bind(model: Node, actor_role: String = "humanoid") -> RigDriver:
    root = model
    role = actor_role
    player = _find_animation_player(model)
    skeleton = _find_skeleton(model)
    clips.clear()
    current_state = ""
    action_locked = false
    available = PackedStringArray()
    if not is_instance_valid(player):
        return self
    available = player.get_animation_list()
    for state in ALIASES:
        var resolved := _resolve(ALIASES[state])
        if not resolved.is_empty():
            clips[state] = StringName(resolved)
    if role == "horse":
        var horse_attack := _resolve(["attack_headbutt", "headbutt", "attack", "attack_kick", "kick"])
        if not horse_attack.is_empty():
            clips["attack"] = StringName(horse_attack)
    if not player.animation_finished.is_connected(_on_finished):
        player.animation_finished.connect(_on_finished)
    return self

func _find_animation_player(n: Node) -> AnimationPlayer:
    if n is AnimationPlayer:
        return n as AnimationPlayer
    for child in n.get_children():
        var found := _find_animation_player(child)
        if is_instance_valid(found):
            return found
    return null

func _find_skeleton(n: Node) -> Skeleton3D:
    if n is Skeleton3D:
        return n as Skeleton3D
    for child in n.get_children():
        var found := _find_skeleton(child)
        if is_instance_valid(found):
            return found
    return null

func _normal(s: String) -> String:
    var out := s.to_lower()
    for sep in ["|", "/", ":", " ", "-", ".", "@"]:
        out = out.replace(sep, "_")
    while out.contains("__"):
        out = out.replace("__", "_")
    return out

func _resolve(wanted: Array) -> String:
    # Prefer exact leaf names, then imported prefixes. Never choose random clips.
    for name in wanted:
        var target := _normal(String(name))
        for clip in available:
            if _normal(clip) == target:
                return clip
        for clip in available:
            if _normal(clip).ends_with("_" + target):
                return clip
    return ""

func has(state: String) -> bool:
    return clips.has(state)

func animation_for(state: String) -> StringName:
    return clips.get(state, &"")

func play_state(state: String, ground_speed: float = 0.0, blend: float = 0.20, force: bool = false) -> bool:
    if not is_instance_valid(player):
        return false
    if action_locked and not force:
        return false
    if not clips.has(state):
        return false
    var clip: StringName = clips[state]
    var anim := player.get_animation(clip)
    if not is_instance_valid(anim):
        return false
    var looped := state in LOOPS
    anim.loop_mode = Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE
    var rate := 1.0
    if state == "walk" and ground_speed > 0.0:
        rate = clampf(ground_speed / 2.35, 0.68, 0.86)
    elif state == "run" and ground_speed > 0.0:
        rate = clampf(ground_speed / 5.2, 0.85, 1.15)
    if current_state == state and player.current_animation == clip and player.is_playing() and not force:
        player.speed_scale = rate
        return true
    current_state = state
    # Use speed_scale rather than custom_speed, since same-state playback changes speed.
    player.speed_scale = rate
    player.play(clip, blend, 1.0)
    action_locked = not looped
    return true

func locomotion(ground_speed: float, walk_speed: float = 2.35, run_speed: float = 5.2) -> bool:
    if action_locked:
        return false
    if ground_speed < 0.08:
        return play_state("idle")
    var run_now := ground_speed >= (walk_speed + run_speed) * 0.5 and has("run")
    var state: String = "run" if run_now else ("walk" if has("walk") else "run")
    return play_state(state, ground_speed)

func trigger(state: String, blend: float = 0.18) -> bool:
    return play_state(state, 0.0, blend, true)

func mounted_pose(ground_speed: float = 0.0) -> bool:
    # Explicit mounted action is a sustained seated pose, never a walking/standing fallback.
    if not has("mount"):
        return false
    if current_state != "mount":
        action_locked = false
        return play_state("mount", ground_speed, 0.2, true)
    return play_state("mount", ground_speed, 0.2)

func release_action() -> void:
    action_locked = false

func _on_finished(_name: StringName) -> void:
    # Preserve death's final frame. Caller may intentionally reset it.
    if current_state != "death":
        action_locked = false

func is_skeletal() -> bool:
    return is_instance_valid(skeleton) and is_instance_valid(player) and not available.is_empty()
