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
    "walk": ["walk", "move", "walk_loop", "walking_a", "walking_b", "walking_c", "walking", "locomotion_walk_forward"],
    "run": ["run", "run_loop", "running_a", "running_b", "running_c", "running", "gallop", "sprint", "sprint_loop", "jog_fwd_loop", "jog_forward", "jog"],
    "attack": ["2h_melee_attack_slice", "sword_slash", "sword_attack", "sword_regular_a", "attack", "bite_front", "melee_attack", "attack_melee", "1h_melee_attack_slice_diagonal", "1h_melee_attack_slice_horizontal", "2h_melee_attack_chop", "weapon", "punch", "unarmed_melee_attack_punch_a", "melee_attack_01", "attack_1"],
    "heavy": ["2h_melee_attack_chop", "2h_melee_attack_spin", "1h_melee_attack_chop", "sword_slash", "sword_heavy_combo", "attack_hard", "attack", "weapon", "punch"],
    "guard": ["blocking", "block", "idle_shield_loop", "sword_idle", "2h_melee_idle", "idle_sword", "idle_combat", "idle"],
    "parry": ["block_hit", "block_attack", "sword_block", "block", "hitreact", "hit_a"],
    "dodge": ["dodge_forward", "dodge_backward", "roll", "roll_forward", "dodge_left", "jump"],
    "hit": ["hit", "hit_receive", "hitrecieve", "hitreact", "hit_react", "hit_chest", "hit_a", "hit_b", "hitrecieve_2"],
    "death": ["death_a", "death", "death01", "death_1", "death_b", "dead"],
    "interact": ["interact", "interact_loop", "wave", "use_item", "pickup", "talk", "talk_loop"],
    "talk": ["talk", "talk_loop", "wave", "interact", "idle_neutral", "idle"],
    "spell": ["spellcast_shoot", "spell_simple_shoot", "spellcast_long", "spellcast_raise", "spellcasting", "spellcast_summon", "cast_spell", "cast", "gun_shoot", "attack", "bite_front", "weapon"],
    "ranged": ["2h_ranged_shoot", "1h_ranged_shoot", "gun_shoot", "ranged_attack", "attack", "weapon"],
    "jump": ["jump_full_short", "jump_start", "jump", "jump_loop"],
    "mount": ["mounted_idle", "mounted_loop", "horse_riding", "riding_loop", "ride", "driving_loop", "sitting_idle_loop", "sit_chair_idle"],
    "rest": ["campfire_rest", "sit_floor_idle", "idle_eating", "sit_chair_idle", "idle"]
}
const LOOPS: PackedStringArray = ["idle", "walk", "run", "guard", "talk", "rest", "mount", "fly", "ready"]
var player: AnimationPlayer
var skeleton: Skeleton3D
var root: Node
var role: String = "humanoid"
var clips: Dictionary = {}
var current_state: String = ""
var action_locked: bool = false
var available: PackedStringArray = PackedStringArray()
var dragon_airborne:=false
var authored_dragon_flight:=false
var dragon_attack_start_phase:=0.0
var dragon_resume_phase:=-1.0
# Reuse immutable pre-baked flight libraries for identical native rig and
# source animation resources. Each AnimationPlayer retains independent time,
# state, blends and skeleton poses; no enemy shares mutable playback state.
static var _dragon_library_cache:Dictionary={}
static var _dragon_library_order:Array[String]=[]
static var dragon_cache_hits:int=0
const DRAGON_LIBRARY_CACHE_LIMIT:=8
static var _actor_material_cache:Dictionary={}
var _dragon_surface_materials:Array=[]
var _actor_lod_target:bool=false
var _large_dragon_lod:bool=false
var _dragon_art_tier:String=""
var _dragon_lod_next_usec:int=0
var winged_flight_runtime:=false
var gait_walk_reference:=1.4
var gait_run_reference:=3.0
var frame_dt:=1.0/60.0
## Approximate stance speeds (m/s) measured from the actual imported GLBs:
## median horizontal foot velocity during ground-contact at normal actor
## scale, both ankles, 120 samples of each source motion.
const GAIT:Dictionary={
    "hero_rigged":[1.43,3.04],"fallen_knight":[1.43,3.04],"mage":[1.04,2.37],"elf":[1.1,2.51],
    "dwarf":[1.13,2.39],"monster":[1.61,3.41],"companion_aldric":[1.37,2.91],
    "companion_bram":[1.01,2.14],"companion_seren":[1.07,2.45],"companion_riel":[1.02,2.34],
    "royal_sentinel":[1.40,2.97],"royal_captain":[1.47,3.11],"royal_pikeman":[1.49,3.16],"royal_archer":[1.06,2.42],
    "villager":[1.32,2.79],"gnome":[.79,1.67],"demon_knight":[1.78,3.77],
    "pilot_goblin_scout":[1.25,2.12],"goblin_lv1":[.80,2.17],"goblin_lv2":[.99,2.68],"goblin_lv3":[1.20,3.24],"goblin_lv4":[1.43,3.87],
    "goblin_king":[1.92,5.19],"warlock":[1.09,2.49],"witch":[1.0,2.29],"troll":[1.65,3.49],
    "b04_19_shadow_dire_wolf":[1.82,10.01],"b06_33_hellhound":[1.989,10.942],"b05_31_black_onyx_dragon":[1.027,4.518]
}

func set_gait_reference(model_path:String,actor_scale:float=1.0)->void:
    var ref:Array=GAIT.get(model_path.get_file().get_basename(),[1.4,3.0])
    gait_walk_reference=float(ref[0])*maxf(.25,actor_scale)
    gait_run_reference=float(ref[1])*maxf(.25,actor_scale)

func bind(model: Node, actor_role: String = "humanoid") -> RigDriver:
    root = model
    role = actor_role
    player = _find_animation_player(model)
    skeleton = _find_skeleton(model)
    authored_dragon_flight=actor_role=="dragon" and is_instance_valid(skeleton) and skeleton.find_bone("WingMem11L")>=0 and skeleton.find_bone("Motion")>=0
    clips.clear()
    current_state = ""
    action_locked = false
    available = PackedStringArray()
    if not is_instance_valid(player):
        return self
    available = player.get_animation_list()
    var model_file:=root.scene_file_path.get_file()
    _large_dragon_lod=model_file.left(6) in ["b05_29","b05_30","b05_31","b08_48"]
    _actor_lod_target=_large_dragon_lod or model_file.begins_with("pilot_") or model_file.left(4) in ["b02_","b03_","b04_","b05_","b06_","b07_","b08_"]
    _dragon_surface_materials.clear()
    _dragon_art_tier=""
    _dragon_lod_next_usec=0
    for state in ALIASES:
        var resolved := _resolve(ALIASES[state])
        if not resolved.is_empty():
            clips[state] = StringName(resolved)
    if role=="humanoid" and model_file=="fallen_knight.glb":
        var ready:=_resolve(["idle_sword","sword_idle"])
        if not ready.is_empty():clips["ready"]=StringName(ready)
    if role == "humanoid" and clips.has("mount"):
        _install_mounted_clips()
    if role == "dragon":
        _preserve_dragon_palette()
        var flying := _resolve(["fly","dragon_flying","flying_idle","fast_flying"])
        var attack := _resolve(["dragon_attack","attack","headbutt","dragon_attack2","punch"])
        var death := _resolve(["dragon_death","death"])
        var stand := _resolve(["idle","stand","idle_neutral"])
        if not stand.is_empty():clips["idle"]=StringName(stand)
        if not flying.is_empty():clips["fly"]=StringName(flying)
        if not attack.is_empty():clips["attack"]=StringName(attack)
        if not death.is_empty():clips["death"]=StringName(death)
        if clips.has("fly"):
            _bind_dragon_flight_libraries()
    if role == "horse":
        var horse_attack := _resolve(["attack_headbutt", "headbutt", "attack", "attack_kick", "kick"])
        if not horse_attack.is_empty():
            clips["attack"] = StringName(horse_attack)
        var horse_jump := _resolve(["gallop_jump","jump_toidle","jump"])
        if not horse_jump.is_empty():
            clips["jump"] = StringName(horse_jump)
    if not player.animation_finished.is_connected(_on_finished):
        player.animation_finished.connect(_on_finished)
    return self

func _dragon_library_key()->String:
    if not is_instance_valid(skeleton) or not clips.has("fly"):return ""
    var source:Animation=player.get_animation(clips["fly"])
    if not is_instance_valid(source):return ""
    var attack:Animation=player.get_animation(clips["attack"]) if clips.has("attack") else null
    # Source assets are immutable during a game session. Some imported scenes
    # duplicate their Animation resource objects, so object IDs differ even
    # though paths and exact track data are identical. Use the source path,
    # clips' structural signature, rest transforms, and quantized local axes.
    if root.scene_file_path.is_empty():return ""
    var rest:Array=[]
    for i in range(skeleton.get_bone_count()):
        rest.append([skeleton.get_bone_name(i),skeleton.get_bone_parent(i),skeleton.get_bone_rest(i)])
    var relative:Basis=(skeleton.global_transform.basis.inverse()*(root as Node3D).global_transform.basis).orthonormalized()
    var axes:Array=[]
    for axis in [relative.x,relative.y,relative.z]:
        axes.append(Vector3(snappedf(axis.x,.0001),snappedf(axis.y,.0001),snappedf(axis.z,.0001)))
    var tracks:Array=[]
    for clip in [source,attack]:
        if not is_instance_valid(clip):continue
        tracks.append([clip.length,clip.get_track_count()])
        for i in range(clip.get_track_count()):
            var count:int=clip.track_get_key_count(i)
            tracks.append([clip.track_get_path(i),clip.track_get_type(i),count])
            if count>0:tracks.append([clip.track_get_key_value(i,0),clip.track_get_key_value(i,count-1)])
    return "%s:%s:%s:%s"%[root.scene_file_path,hash(rest),hash(axes),hash(tracks)]

func _bind_dragon_flight_libraries()->void:
    var key:=_dragon_library_key()
    if not key.is_empty() and _dragon_library_cache.has(key):
        var saved:Dictionary=_dragon_library_cache[key]
        if player.has_animation_library("dragon_pose_runtime"):player.remove_animation_library("dragon_pose_runtime")
        player.add_animation_library("dragon_pose_runtime",saved.pose)
        clips["fly"]=&"dragon_pose_runtime/tucked_powered_flight"
        if saved.has("air"):
            if player.has_animation_library("dragon_air_runtime"):player.remove_animation_library("dragon_air_runtime")
            player.add_animation_library("dragon_air_runtime",saved.air)
            clips["fly_attack"]=&"dragon_air_runtime/breath_in_flight_0"
        _dragon_library_order.erase(key);_dragon_library_order.append(key);dragon_cache_hits+=1
        return
    _install_dragon_tucked_flight()
    if clips.has("fly") and clips.has("attack"):_install_dragon_air_attack()
    if key.is_empty() or not player.has_animation_library("dragon_pose_runtime"):return
    var saved:Dictionary={"pose":player.get_animation_library("dragon_pose_runtime")}
    if player.has_animation_library("dragon_air_runtime"):saved.air=player.get_animation_library("dragon_air_runtime")
    _dragon_library_cache[key]=saved;_dragon_library_order.append(key)
    while _dragon_library_order.size()>DRAGON_LIBRARY_CACHE_LIMIT:
        _dragon_library_cache.erase(_dragon_library_order.pop_front())

func _capture_dragon_materials()->void:
    _dragon_surface_materials.clear()
    _dragon_art_tier=""
    for node in root.find_children("*","MeshInstance3D",true,false):
        var mesh:=node as MeshInstance3D
        if not is_instance_valid(mesh.mesh) or is_instance_valid(mesh.material_override):continue
        for surface in range(mesh.mesh.get_surface_count()):
            var material:=mesh.get_active_material(surface) as StandardMaterial3D
            if is_instance_valid(material):
                _dragon_surface_materials.append({"mesh":mesh,"surface":surface,"full":material,"applied":material})

# Close high-quality texture detail stays fully intact. Far/low quality
# variants reuse the same albedo, emissive textures and native geometry but
# avoid extra micro-normal/roughness texture lookups that are invisible at
# distance. Shared original resources are never edited by a single actor.
# Surface layout mutations must occur only after restoring the authored
# material tier. A cached surface index belongs to the OLD mesh layout.
# Call before replacing the mesh, then the next animation update will
# capture the new surface list from its original full-detail overrides.
func begin_surface_layout_change()->void:
    if not _actor_lod_target:return
    if not _dragon_surface_materials.is_empty():
        apply_actor_material_lod("high",0.0)
    _dragon_surface_materials.clear()
    _dragon_art_tier=""
    _dragon_lod_next_usec=0

func apply_dragon_material_lod(quality:String,distance:float)->void:
    apply_actor_material_lod(quality,distance)

func apply_actor_material_lod(quality:String,distance:float)->void:
    if not _actor_lod_target:return
    if _dragon_surface_materials.is_empty():_capture_dragon_materials()
    if _dragon_surface_materials.is_empty():return
    var tier:="full"
    # Downshift at the outer threshold, restore only at the inner threshold.
    # No toggling when the actor is between thresholds on successive checks.
    if quality=="low":
        var threshold:float=(12.0 if _large_dragon_lod else 8.0) if _dragon_art_tier=="distant" else (16.0 if _large_dragon_lod else 12.0)
        tier="lite" if distance<threshold else "distant"
    elif quality=="medium":
        var threshold:float=(30.0 if _large_dragon_lod else 18.0) if _dragon_art_tier=="distant" else (36.0 if _large_dragon_lod else 22.0)
        tier="distant" if distance>threshold else "medium"
    var changed:=tier!=_dragon_art_tier
    _dragon_art_tier=tier
    for entry in _dragon_surface_materials:
        var mesh:MeshInstance3D=entry.mesh
        if not is_instance_valid(mesh) or is_instance_valid(mesh.material_override):continue
        var current:=mesh.get_active_material(entry.surface) as StandardMaterial3D
        if not is_instance_valid(current):continue
        var replaced:bool=current!=entry.applied and current!=entry.full
        if replaced:entry.full=current
        if not changed and not replaced:continue
        var full:StandardMaterial3D=entry.full
        mesh.lod_bias=1.0 if tier in ["full","medium"] else (.84 if tier=="lite" else .64)
        if tier=="full":
            mesh.set_surface_override_material(entry.surface,full)
            entry.applied=full
            continue
        var key:="%s:%s"%[full.get_instance_id(),tier]
        if not _actor_material_cache.has(key):
            var reduced:=full.duplicate() as StandardMaterial3D
            if tier=="distant":
                reduced.normal_enabled=false
                reduced.normal_texture=null
            elif tier=="lite" and reduced.normal_enabled:reduced.normal_scale*=.6
            var material_name:=full.resource_name.to_lower()
            # Medium retains full-scale normal maps close. Keratin, cloth and
            # forged surfaces use representative scalar material response to
            # avoid extra metallic/roughness texture fetches. Special crystal,
            # eyes and emissive effects retain their authored material mapping.
            var special:bool=("crystal" in material_name or "eye" in material_name or "glass" in material_name or "flame" in material_name or "energy" in material_name)
            if not special:
                var rough_scalar:=.69
                var metal_scalar:=.065
                if "wing" in material_name or "leather" in material_name or "cloth" in material_name or "fabric" in material_name:
                    rough_scalar=.78;metal_scalar=.025
                elif "scale" in material_name or "skin" in material_name or "hide" in material_name or "belly" in material_name or "chitin" in material_name:
                    rough_scalar=.72;metal_scalar=.035
                elif "horn" in material_name or "tooth" in material_name or "fang" in material_name or "bone" in material_name:
                    rough_scalar=.66;metal_scalar=.065
                elif "iron" in material_name or "steel" in material_name or "metal" in material_name or "forged" in material_name or "plate" in material_name:
                    rough_scalar=.53;metal_scalar=.45
                if is_instance_valid(reduced.roughness_texture):
                    reduced.roughness_texture=null
                    reduced.roughness=rough_scalar
                if is_instance_valid(reduced.metallic_texture):
                    reduced.metallic_texture=null
                    reduced.metallic=metal_scalar
            if _actor_material_cache.size()>=256:_actor_material_cache.clear()
            _actor_material_cache[key]=reduced
        mesh.set_surface_override_material(entry.surface,_actor_material_cache[key])
        entry.applied=_actor_material_cache[key]

func _tick_dragon_material_lod()->void:
    if not _actor_lod_target or not is_instance_valid(root):return
    var now:=Time.get_ticks_usec()
    if now<_dragon_lod_next_usec:return
    _dragon_lod_next_usec=now+350000
    var cam:=root.get_viewport().get_camera_3d()
    if not is_instance_valid(cam):return
    var quality:="high" # isolated scenes retain exact authored material
    var ancestor:Node=root.get_parent()
    for i in range(6):
        if not is_instance_valid(ancestor):break
        if "realm" in ancestor and is_instance_valid(ancestor.realm) and "quality" in ancestor.realm:
            quality=str(ancestor.realm.quality);break
        if "quality" in ancestor:
            quality=str(ancestor.quality);break
        ancestor=ancestor.get_parent()
    apply_dragon_material_lod(quality,cam.global_position.distance_to((root as Node3D).global_position))

func _preserve_dragon_palette()->void:
    # The original world keeps its day/night distance fog, but the three
    # owner-approved hero dragons must retain distinct crimson/silver/black
    # silhouettes even from the castle bonfire. Local PBR only: directional
    # and ambient lighting, texture detail, normal maps and shadows remain.
    if root.scene_file_path.get_file().left(6) not in ["b05_29","b05_30","b05_31"]:return
    for child in root.find_children("*","MeshInstance3D",true,false):
        var mesh:=child as MeshInstance3D
        if not is_instance_valid(mesh.mesh):continue
        for surface in range(mesh.mesh.get_surface_count()):
            var material:=mesh.get_active_material(surface) as StandardMaterial3D
            if is_instance_valid(material):material.disable_fog=true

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
    if _actor_lod_target:_tick_dragon_material_lod()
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
    if state == "fly":
        rate=1.0 if role=="dragon" else clampf(.93+ground_speed*.023,.93,1.3)
    elif state == "walk" and ground_speed > 0.0:
        rate = clampf(ground_speed / (3.4 if role=="horse" else gait_walk_reference), 0.30, 1.12 if role=="horse" else 2.4)
    elif state == "run" and ground_speed > 0.0:
        rate = clampf(ground_speed / (8.8 if role=="horse" else gait_run_reference), 0.60, 1.5 if role=="horse" else 2.75)
    if current_state == state and player.current_animation == clip and player.is_playing() and not force:
        player.speed_scale = lerpf(player.speed_scale,rate,1.0-exp(-maxf(frame_dt,.001)*23.1)) if state in ["walk","run"] else rate
        return true
    current_state = state
    # Re-triggering a currently playing one-shot must restart at frame zero.
    # AnimationPlayer.play(same_name) normally resumes the current time.
    var restart_same:=force and player.current_animation==clip
    player.speed_scale = rate
    player.play(clip, blend, 1.0)
    if restart_same:player.seek(0.0,true)
    action_locked = not looped
    return true

func locomotion(ground_speed: float, walk_speed: float = 2.35, run_speed: float = 5.2) -> bool:
    if action_locked:
        return false
    if ground_speed < 0.08:
        return play_state("idle")
    var threshold:=5.0 if role=="horse" else (walk_speed+run_speed)*.5
    if current_state=="run":threshold-=.40
    var run_now := ground_speed >= threshold and has("run")
    var state: String = "run" if run_now else ("walk" if has("walk") else "run")
    return play_state(state, ground_speed)

func trigger(state: String, blend: float = 0.18) -> bool:
    if ((role=="dragon" and dragon_airborne) or winged_flight_runtime) and state=="attack" and has("fly_attack"):
        if role=="dragon":
            var phase:=player.current_animation_position if current_state=="fly" else 0.0
            var bucket:=posmod(roundi(phase/.7),8)
            dragon_attack_start_phase=float(bucket)*.7
            clips["fly_attack"]=StringName("dragon_air_runtime/breath_in_flight_%d"%bucket)
        return play_state("fly_attack",0.0,.12,true)
    return play_state(state, 0.0, blend, true)

func dragon_locomotion(airborne:bool, ground_speed:float=0.0)->bool:
    # The ground walk contains only 2-degree wing motion. Drive the actual
    # imported flight animation whenever the root is clear of the floor.
    # Do not interrupt damage/death; blend a constrained transition at landing.
    if airborne!=dragon_airborne:
        dragon_airborne=airborne
        if action_locked and current_state in ["attack","fly_attack"]:release_action()
    if action_locked:return false
    if airborne and has("fly"):
        var played:=play_state("fly",ground_speed,.28 if current_state!="fly" else .17)
        if played and dragon_resume_phase>=0.0:
            player.seek(dragon_resume_phase,true)
            dragon_resume_phase=-1.0
        return played
    return locomotion(ground_speed,1.85,5.5)

func _dragon_leg_bone(bone:String,wyvern:bool)->bool:
    # Frost has no front leg: its wing-forearm/wing-wrist track labels
    # still say leg_front, so never fold them as if they were paws.
    return bone.begins_with("leg_back_") or (not wyvern and bone.begins_with("leg_front_"))

# Heavy dragon gait: two deliberate power strokes separated by true
# outstretched glide holds. Downstroke accelerates, recovery is slower.
# A complete stroke takes 2.20 s, then .60 s glide, with alternate
# effort and a small left/right phase offset; no rapid bird-like cycling.
func _heavy_wing(t:float)->float:
    var cycle:=fposmod(t,5.6)
    var strength:=1.0 if cycle<2.8 else .90
    var f:=fposmod(cycle,2.8)
    var angle:=.37
    if f<.55:angle=lerpf(.37,-.58,smoothstep(0.,.55,f))
    elif f<1.18:angle=lerpf(-.58,.78,smoothstep(.55,1.18,f))
    elif f<2.20:angle=lerpf(.78,.37,smoothstep(1.18,2.2,f))
    return .37+(angle-.37)*strength

func _install_dragon_tucked_flight()->void:
    if not is_instance_valid(skeleton):return
    var source:Animation=player.get_animation(clips["fly"])
    var flight:Animation=source.duplicate(true)
    if authored_dragon_flight:
        # Actual source 102-bone dragon already has powered wing membrane,
        # tucked paws and tail articulation. Preserve every sampled pose.
        flight.loop_mode=Animation.LOOP_LINEAR
        var authored_lib:=AnimationLibrary.new()
        authored_lib.add_animation("tucked_powered_flight",flight)
        if player.has_animation_library("dragon_pose_runtime"):player.remove_animation_library("dragon_pose_runtime")
        player.add_animation_library("dragon_pose_runtime",authored_lib)
        clips["fly"]=&"dragon_pose_runtime/tucked_powered_flight"
        return
    flight.length=5.6
    flight.loop_mode=Animation.LOOP_LINEAR
    var basis_to_skeleton:Basis=skeleton.global_transform.basis.inverse()*(root as Node3D).global_transform.basis
    var right:Vector3=(basis_to_skeleton*Vector3.RIGHT).normalized()
    var forward:Vector3=(basis_to_skeleton*Vector3.FORWARD).normalized()
    var up:Vector3=(basis_to_skeleton*Vector3.UP).normalized()
    var wyvern:=skeleton.find_bone("wing_lower.L")<0
    for track in range(flight.get_track_count()):
        var kind:=flight.track_get_type(track)
        if kind!=Animation.TYPE_ROTATION_3D and kind!=Animation.TYPE_POSITION_3D:continue
        var bone_name:=str(flight.track_get_path(track)).get_slice(":",1)
        var bone:=bone_name.to_lower()
        var bi:=skeleton.find_bone(bone_name)
        if bi<0:continue
        var pi:=skeleton.get_bone_parent(bi)
        var parent_basis:=Basis.IDENTITY if pi<0 else skeleton.get_bone_global_rest(pi).basis
        var x:Vector3=(parent_basis.inverse()*right).normalized()
        var z:Vector3=(parent_basis.inverse()*forward).normalized()
        var y:Vector3=(parent_basis.inverse()*up).normalized()
        var side:=1.0 if bone.ends_with(".l") else -1.0
        var rest:=skeleton.get_bone_rest(bi)
        var original:Quaternion=source.rotation_track_interpolate(track,0.) if kind==Animation.TYPE_ROTATION_3D else Quaternion.IDENTITY
        var samples:=112
        for k in range(flight.track_get_key_count(track)-1,-1,-1):flight.track_remove_key(track,k)
        for i in range(samples+1):
            var t:=float(i)*flight.length/float(samples)
            var phase:=t*TAU/2.8
            var wing:=_heavy_wing(t+side*.055)
            if kind==Animation.TYPE_POSITION_3D:
                var pos:Vector3=rest.origin
                if bone=="base":pos+=y*(.035*sin(phase-.7))
                flight.track_insert_key(track,t,pos)
                continue
            var q:Quaternion=rest.basis.get_rotation_quaternion()
            if bone.begins_with("wing_upper"):
                # Power from the shoulder around the body's longitudinal
                # axis, plus a small rearward sweep on recovery.
                q=Quaternion(y,side*.075*sin(phase-.45))*Quaternion(z,side*wing)*q
            elif bone.begins_with("wing_lower") or (wyvern and bone.begins_with("leg_front_lower")):
                var delayed:=_heavy_wing(t-.13+side*.055)
                q=Quaternion(z,side*(.24*(delayed-.37)-.06))*Quaternion(y,side*.09*sin(phase-.5))*q
            elif bone.begins_with("wing_hand") or (wyvern and bone.begins_with("leg_front_foot")):
                var delayed:=_heavy_wing(t-.25+side*.055)
                q=Quaternion(z,side*(.27*(delayed-.37)-.04))*Quaternion(x,.115*sin(phase-.75))*q
            elif bone.begins_with("wing_finger"):
                var digit:=int(bone.trim_prefix("wing_finger").get_slice(".",0))
                var lag:=.22+float(digit)*.05
                # A subtle spreading/cupping of each actual wing ray creates a
                # continuous membrane curl at the end of every power stroke.
                q=Quaternion(y,side*.022*float(digit)*sin(phase-lag-.2))*Quaternion(z,side*.043*(1.0+float(digit)*.5)*sin(phase-lag))*q
            elif _dragon_leg_bone(bone,wyvern):
                # Preserve the accepted compact paw pose (never fold the
                # Frost wyvern's forelimbs, which form its wing).
                var angle:=0.0
                if "_upper." in bone:angle=(-.94 if "back" in bone else -.84)+.04*sin(phase)
                elif "_lower." in bone:angle=(-.35 if "back" in bone else -.38)+.04*sin(phase-.40)
                elif "_foot." in bone:angle=.36+.03*sin(phase-.65)
                q=Quaternion(x,angle)*original
            elif bone=="neck1":
                q=Quaternion(x,-.62+.06*sin(phase-.45))*q
            elif bone=="neck2":
                q=Quaternion(x,-.13+.04*sin(phase-.82))*q
            elif bone=="head":
                # Neck stretches far forward instead of the upright
                # ground silhouette. Rotate the head back to eye level.
                q=Quaternion(x,.52+.04*sin(phase-1.0))*q
            elif bone.begins_with("tail"):
                var seg:=int(bone.trim_prefix("tail"))
                # Long sequential tail lag; each segment follows the
                # previous one, never stiff or wagged as a single rod.
                var delay:=float(seg)*.34
                q=Quaternion(y,.07*sin(t*TAU/5.6-delay)+.035*sin(phase-delay))*Quaternion(x,(-.17 if seg==1 else -.045)+.05*sin(phase-delay))*q
            elif bone=="base":
                q=Quaternion(x,.045*sin(phase-.9))*q
            elif bone=="jaw_lower":
                q=Quaternion(x,.035+.025*sin(phase))*q
            flight.track_insert_key(track,t,q.normalized())
    var lib:=AnimationLibrary.new()
    lib.add_animation("tucked_powered_flight",flight)
    if player.has_animation_library("dragon_pose_runtime"):player.remove_animation_library("dragon_pose_runtime")
    player.add_animation_library("dragon_pose_runtime",lib)
    clips["fly"]=&"dragon_pose_runtime/tucked_powered_flight"

func _install_dragon_air_attack()->void:
    # Keep the authored jaw, neck and body attack while wings continue their
    # genuine flight cycle; previously the whole dragon paused mid-air for
    # each breath. Wings and tucked-limb rotation tracks are copied from air flight.
    var source:Animation=player.get_animation(clips["attack"])
    var flying:Animation=player.get_animation(clips["fly"])
    var lib:=AnimationLibrary.new()
    # Pre-bake eight phase bins during bind; replacing a library under a
    # running AnimationMixer invalidates active blend cache and can crash.
    # Nearest phase differs by at most .35 s and is cross-faded.
    for bucket in range(8):
        var air:Animation=source.duplicate(true)
        air.loop_mode=Animation.LOOP_NONE
        for track in range(air.get_track_count()):
            var kind:=air.track_get_type(track)
            if kind!=Animation.TYPE_ROTATION_3D and kind!=Animation.TYPE_POSITION_3D:continue
            var path:NodePath=air.track_get_path(track)
            var bone:=str(path).get_slice(":",1).to_lower()
            if bone=="jaw_lower":continue
            var ftrack:=flying.find_track(path,kind)
            if ftrack<0:continue
            if authored_dragon_flight and source.track_get_key_count(track)<=2 and flying.track_get_key_count(ftrack)<=2:
                var va=source.track_get_key_value(track,0)
                var vb=flying.track_get_key_value(ftrack,0)
                if va==vb and source.track_get_key_value(track,source.track_get_key_count(track)-1)==va and flying.track_get_key_value(ftrack,flying.track_get_key_count(ftrack)-1)==vb:continue
            for k in range(air.track_get_key_count(track)-1,-1,-1):air.track_remove_key(track,k)
            var sample_count:=maxi(12,ceili(air.length*16.0))
            for i in range(sample_count+1):
                var t:=float(i)*air.length/float(sample_count)
                var phase:=fposmod(t+float(bucket)*.7,flying.length)
                if kind==Animation.TYPE_POSITION_3D:
                    air.track_insert_key(track,t,flying.position_track_interpolate(ftrack,phase))
                    continue
                var q:=flying.rotation_track_interpolate(ftrack,phase)
                if bone in ["neck1","neck2","head"] or (authored_dragon_flight and bone.begins_with("neck")):
                    var original:Quaternion=source.rotation_track_interpolate(track,0.)
                    var current:Quaternion=source.rotation_track_interpolate(track,t)
                    q=(q*(original.inverse()*current).normalized()).normalized()
                air.track_insert_key(track,t,q)
        lib.add_animation("breath_in_flight_%d"%bucket,air)
    if player.has_animation_library("dragon_air_runtime"):player.remove_animation_library("dragon_air_runtime")
    player.add_animation_library("dragon_air_runtime",lib)
    clips["fly_attack"]=&"dragon_air_runtime/breath_in_flight_0"

func install_sky_knight_flight()->bool:
    # The owner-approved Hollow Winged Knight has a real wing skeleton,
    # plate armor and halberd. Author a short local flight cycle from its
    # imported idle poses; never duplicate the mesh or attach fake wings.
    if not is_skeletal() or not has("idle") or (skeleton.find_bone("WingUpper.L")<0 and skeleton.find_bone("wing.L")<0):return false
    var source:Animation=player.get_animation(clips["idle"])
    var flight:Animation=source.duplicate(true)
    flight.loop_mode=Animation.LOOP_LINEAR
    var length_:=flight.length
    var basis_to_skeleton:Basis=skeleton.global_transform.basis.inverse()*(root as Node3D).global_transform.basis
    var real_forward:Vector3=(basis_to_skeleton*Vector3.FORWARD).normalized()
    var real_right:Vector3=(basis_to_skeleton*Vector3.RIGHT).normalized()
    for track in range(flight.get_track_count()):
        if flight.track_get_type(track)!=Animation.TYPE_ROTATION_3D or flight.track_get_key_count(track)==0:continue
        var bone_name:=str(flight.track_get_path(track)).get_slice(":",1)
        var bone:=bone_name.to_lower()
        var is_wing:=bone.begins_with("wing")
        var is_leg:=bone.begins_with("upperleg") or bone.begins_with("lowerleg") or bone.begins_with("thigh") or bone.begins_with("shin") or bone.begins_with("foot")
        if not is_wing and not is_leg:continue
        var bi:=skeleton.find_bone(bone_name)
        if bi<0:continue
        var pi:=skeleton.get_bone_parent(bi)
        var parent_basis:=Basis.IDENTITY if pi<0 else skeleton.get_bone_global_rest(pi).basis
        var axis:Vector3=(parent_basis.inverse()*(real_forward if is_wing else real_right)).normalized()
        var rest:Quaternion=flight.track_get_key_value(track,0)
        var side:=1.0 if bone_name.ends_with(".L") else -1.0
        for k in range(flight.track_get_key_count(track)-1,-1,-1):flight.track_remove_key(track,k)
        for i in range(33):
            var frac:=float(i)/32.
            var t:=frac*length_
            var phase:=frac*TAU
            var angle:=0.0
            if bone.begins_with("wingupper") or bone in ["wing.l","wing.r"]:
                # ~80-degree complete down/up stroke about real body axis.
                angle=side*(.67*sin(phase)-.14)
            elif bone.begins_with("wingfore") or bone.begins_with("wingtip"):
                angle=side*.21*sin(phase-.55)
            elif is_wing:
                angle=side*.085*sin(phase-.85)
            elif bone.begins_with("upperleg") or bone.begins_with("thigh"):
                angle=-.39+.045*sin(phase+side*.35)
            elif bone.begins_with("lowerleg") or bone.begins_with("shin"):
                angle=-.48+.06*sin(phase+.32)
            elif bone.begins_with("foot"):
                angle=.15
            flight.track_insert_key(track,t,(Quaternion(axis,angle)*rest).normalized())
    var lib:=AnimationLibrary.new()
    lib.add_animation("armored_flight",flight)
    if player.has_animation_library("sky_runtime"):player.remove_animation_library("sky_runtime")
    player.add_animation_library("sky_runtime",lib)
    clips["fly"]=&"sky_runtime/armored_flight"
    winged_flight_runtime=true
    # For the actual airborne Obsidian Gargoyle (legacy winged demon
    # knight), keep the authored strike on torso/arms but do not stop its
    # skinned wings and tucked legs during attack. Sky knights never attack.
    if has("attack"):
        var air_attack:Animation=player.get_animation(clips["attack"]).duplicate(true)
        for track in range(air_attack.get_track_count()):
            if air_attack.track_get_type(track)!=Animation.TYPE_ROTATION_3D:continue
            var path:NodePath=air_attack.track_get_path(track)
            var bone:=str(path).get_slice(":",1).to_lower()
            if not (bone.begins_with("wing") or bone.begins_with("upperleg") or bone.begins_with("lowerleg") or bone.begins_with("thigh") or bone.begins_with("shin") or bone.begins_with("foot")):continue
            var src:=flight.find_track(path,Animation.TYPE_ROTATION_3D)
            if src<0:continue
            for k in range(air_attack.track_get_key_count(track)-1,-1,-1):air_attack.track_remove_key(track,k)
            var samples:=maxi(16,ceili(air_attack.length*24.0))
            for i in range(samples+1):
                var t:=float(i)*air_attack.length/float(samples)
                var q:=flight.rotation_track_interpolate(src,fmod(t*1.2+flight.length*.17,flight.length))
                air_attack.track_insert_key(track,t,q)
        air_attack.loop_mode=Animation.LOOP_NONE
        lib.add_animation("armored_air_attack",air_attack)
        clips["fly_attack"]=&"sky_runtime/armored_air_attack"
    return true

func _mount_bone(path:NodePath)->String:
    return str(path).get_slice(":",1).to_lower().replace(".","_")

func _install_mounted_clips()->void:
    # Preserve the imported leg pose and planted stirrups. Animate upper
    # spine/rein arms at actual pace, not two identical static keyframes.
    var source:Animation=player.get_animation(clips["mount"])
    if not is_instance_valid(source):return
    var ride:Animation=source.duplicate(true)
    ride.length=1.0
    ride.loop_mode=Animation.LOOP_LINEAR
    for track in range(ride.get_track_count()):
        if ride.track_get_type(track)!=Animation.TYPE_ROTATION_3D or ride.track_get_key_count(track)==0:continue
        var bone:=_mount_bone(ride.track_get_path(track))
        var amplitude:float=.085 if bone=="hips" else (.06 if bone=="chest" else (.045 if "head" in bone else (.04 if "arm" in bone else 0.0)))
        if amplitude==0.0:continue
        var rest:Quaternion=ride.track_get_key_value(track,0)
        for k in range(ride.track_get_key_count(track)-1,-1,-1):ride.track_remove_key(track,k)
        for i in range(5):
            var fraction:float=float(i)/4.0
            var phase:float=fraction*TAU
            var offset:=Quaternion(Vector3.RIGHT,amplitude*sin(phase))*Quaternion(Vector3.FORWARD,amplitude*.5*cos(phase))
            ride.track_insert_key(track,fraction,(rest*offset).normalized())
    var lib:=AnimationLibrary.new()
    lib.add_animation("seated_stride",ride)
    # Copy real imported attack pose curves only on the sword-side upper
    # body; the legs and left rein hand keep their actual riding pose.
    if clips.has("attack"):
        var attack:Animation=player.get_animation(clips["attack"])
        var swing:Animation=source.duplicate(true)
        swing.length=.86
        swing.loop_mode=Animation.LOOP_NONE
        for track in range(swing.get_track_count()):
            if swing.track_get_key_count(track)==0:continue
            var value:Variant=swing.track_get_key_value(track,0)
            var path:NodePath=swing.track_get_path(track)
            var bone:=_mount_bone(path)
            var right:bool=("arm_r" in bone or "wrist_r" in bone or "shoulder_r" in bone)
            var source_track:=attack.find_track(path,Animation.TYPE_ROTATION_3D)
            var can_blend:bool=right and swing.track_get_type(track)==Animation.TYPE_ROTATION_3D and source_track>=0
            for k in range(swing.track_get_key_count(track)-1,-1,-1):swing.track_remove_key(track,k)
            for i in range(7):
                var f:=float(i)/6.0
                var v:Variant=value
                if can_blend:
                    var shoulder:Quaternion=attack.rotation_track_interpolate(source_track,f*attack.length)
                    var blend:=sin(f*PI)
                    var rest_rotation:Quaternion=value
                    v=rest_rotation.slerp(shoulder,blend).normalized()
                swing.track_insert_key(track,f*swing.length,v)
        lib.add_animation("seated_slash",swing)
    if player.has_animation_library("mounted_runtime"):player.remove_animation_library("mounted_runtime")
    player.add_animation_library("mounted_runtime",lib)
    clips["mount"]=&"mounted_runtime/seated_stride"
    if lib.has_animation("seated_slash"):clips["mounted_attack"]=&"mounted_runtime/seated_slash"

func mounted_pose(ground_speed: float = 0.0) -> bool:
    if action_locked and current_state=="mounted_attack":return true
    if not has("mount"):return false
    if current_state != "mount":
        action_locked = false
        play_state("mount", ground_speed, 0.2, true)
    else:play_state("mount", ground_speed, 0.2)
    if is_instance_valid(player):player.speed_scale=clampf(ground_speed/6.0,.22,2.2)
    return true

func use_demon_phase2()->bool:
    # Owner-authored Demon King has persistent unfolded-wing variants. Swap
    # the runtime aliases so locomotion, attacks, and hits never fold the wings again.
    var transition:=_resolve(["phase2"])
    var idle:=_resolve(["phase2_idle"])
    var move:=_resolve(["phase2_move"])
    var attack:=_resolve(["phase2_attack"])
    var hit:=_resolve(["phase2_hit"])
    if transition.is_empty() or idle.is_empty() or move.is_empty() or attack.is_empty() or hit.is_empty():return false
    clips["phase2"]=StringName(transition)
    for key in ["idle","guard"]:clips[key]=StringName(idle)
    for key in ["walk","run"]:clips[key]=StringName(move)
    for key in ["attack","heavy","spell","ranged"]:clips[key]=StringName(attack)
    clips["hit"]=StringName(hit)
    release_action()
    return play_state("phase2",0.0,.08,true)

func release_action() -> void:
    action_locked = false

func _on_finished(_name: StringName) -> void:
    # Preserve death's final frame. Caller may intentionally reset it.
    if current_state != "death":
        if role=="dragon" and current_state=="fly_attack":
            dragon_resume_phase=fposmod(dragon_attack_start_phase+player.get_animation(clips["fly_attack"]).length,player.get_animation(clips["fly"]).length)
        action_locked = false

func is_skeletal() -> bool:
    return is_instance_valid(skeleton) and is_instance_valid(player) and not available.is_empty()
