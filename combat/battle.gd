extends Node3D
const Roster = preload("res://world/monster_roster_v13.gd")
const BOSS_KINDS = ["abyssal_wyrm", "giant_king_slime", "cave_spider_queen", "demon_general_ignis", "demon_king", "dragon_emerald", "fiend", "warden", "vespera", "marrow", "kaelen", "regent", "goblin_king", "dragon", "dragon_frost", "dragon_onyx"]
const Actor = preload("res://combat/actor.gd")
const PowerFX = preload("res://combat/class_power_fx.gd")
const GoldenSweep=preload("res://combat/story_golden_sweep_v120.gd")
const FactionWar = preload("res://world/faction_war.gd")
const AstralWings = preload("res://world/astral_wings.gd")
const DragonBreath = preload("res://world/dragon_breath.gd")
const DragonWings = preload("res://world/dragon_wings.gd")
const DragonFlight = preload("res://world/dragon_flight.gd")
const CreatorDragonFlight = preload("res://world/creator_dragon_flight.gd")
var faction_war: Node3D
var visual_modules: Dictionary = {}
var demon_realm: Node3D
var demon_active: = false
var demon_groups: Array[Dictionary] = []
var demon_loaded: Dictionary = {}
var demon_clock: = 0.0
var demon_boss: Node3D
var demon_stage_id: = ""
var encounter_clock: = 0.0
var economy: Node3D
var survival_mode: = false
var survival: Node3D
var infected_materials: Dictionary = {}
var survival_readable_materials: Dictionary = {}
const SURVIVAL_PLAYER_CLEARANCE: = 1.55
const SURVIVAL_CROWD_CLEARANCE: = 1.1
var enemies: Array[Node3D] = []
const ACTIVE_AI_LIMIT: = 10
var active_ai: Dictionary = {}
var ai_budget_ready: = false
var ai_source: Node3D
var invasion_controller: Node3D
var active_ai_reserved: = 0
const AI_SELECTION_INTERVAL:=0.10
var ai_selection_clock:=1.0
var ai_selection_pos:=Vector3.INF
var ai_selection_state:Vector4i=Vector4i(-1,-1,-1,-1)
var ai_selection_count:=-1
var ai_selection_dirty:=true
var ai_selection_runs:=0
func invalidate_ai_selection()->void:
	ai_selection_dirty=true


var spawned_bosses: Dictionary = {}
var shots: Array[Dictionary] = []
var effects: Array[Dictionary] = []
var flash_texture:ImageTexture
var flash_mesh:QuadMesh
var flash_pool:Array[MeshInstance3D]=[]
var impact_pool:Array[Node3D]=[]
const MAX_FLASH_POOL:=38
const MAX_IMPACT_POOL:=5
var dragon_breaths: Array[Dictionary] = []
var breath_hits: = 0
var coins: = 0
var health: = 100.0
var curse_time: = 0.0
var max_health: = 100.0
var melee_multiplier: = 1.0
var experience: = 0
var player_level: = 1
var creator_allowed: = false
var creator_one_hit: = false
var stamina: = 100.0
var mana: = 100.0
var max_mana: = 100.0
var flasks: = 3
const FIELD_FLASKS: = 3
const FLASK_RECHARGE: = 18.0
const ULTIMATE_COST: = 30.0
const ULTIMATE_COOLDOWN: = 10.0
var flask_recharge: = 0.0
var recovery_delay: = 0.0
var dwarf_slam_wait: = -1.0
var weapon_level: = 0
var armor_level: = 0
var skills_unlocked: = false
var skill_cd: Array[float] = [0.0, 0.0, 0.0]
const SKILL_MAX: Array[float] = [4.0, 5.0, 7.0]
var damage_labels: Array[Dictionary] = []
var cool: = 0.0
var guard: = false
var guard_input:=false
var guard_break_time:=0.
var player_stagger:=0.
var stamina_delay:=0.
var dodge_remaining:=0.
var dodge_elapsed:=0.
var roll_queue: String=""
var enemy_telegraphs_started:=0
var enemy_telegraphs_landed:=0
var enemy_telegraphs_missed:=0
const DODGE_DURATION:=.44
const DODGE_START:=.045
const DODGE_END:=.32
const MAX_MELEE_PRESSURE:=2
var invulnerability: = 0.0
var shake: = 0.0
var hitstop: = 0.0
var feedback: = ""
var feedback_time: = 0.0
var realm
var castle: Node3D
var villages: Node3D
var arenas: Node3D
var palace: Node3D
var dark_fortress: Node3D
var lairs: Node3D
var wild_camps: Array = []
var wild_active: Dictionary = {}
var wild_clock: = 0.0
var wild_spawn_queue:Array[Dictionary]=[]
var sound
var campaign
var hero: Node3D
var arc_timer: = 0.0
const MeleeSwing = preload("res://combat/melee_swing_v19.gd")
var melee_fx: Node3D
var melee_elapsed:=-1.0
var melee_duration:=.58
var melee_impact:=.135
var melee_heavy:=false
var melee_side:=1.0
var melee_connected:=false
var melee_start:=Vector3.ZERO
var melee_demon:=false
var melee_hit_count:=0
var melee_total_contacts:=0
# Native QA metric for actual player-deflected projectile damage contacts.
var reflected_total_contacts:=0
var melee_queue: String = ""
var melee_mode:=0
var melee_combo_index:=0
var melee_chain_timer:=0.0
var melee_freeze:=0.0
var melee_hits:Dictionary={}
var melee_previous:=PackedVector3Array()
var melee_live:=false
var melee_contact_position:=Vector3.ZERO
var melee_swish_played:=false
var melee_attack_serial:=0
var ranged_action: String=""
var ranged_elapsed:=-1.
var ranged_duration:=.68
var ranged_release:=.36
var ranged_heading:=Vector3.FORWARD
var aim_target:=Vector3.INF
var ranged_target:=Vector3.INF
var ranged_start:=Vector3.ZERO
var ranged_demon:=false
var ranged_released:=false
var ranged_live:=false
var ranged_serial:=0
var ranged_queue: String=""
var visual_sky: Dictionary={}
const VISUAL_SKY_LIMIT:=3
var ultimate_cd: = 0.0
var aim_direction: = Vector3.ZERO
func setup(w, s, c, h, room: Node3D = null) -> void :
	realm = w
	sound = s
	campaign = c
	hero = h
	castle = room

	var outer: Array = realm.exploration_spawn_points("outer forest")
	var deep: Array = realm.exploration_spawn_points("deep forest")
	var cave: Array = realm.exploration_spawn_points("cave")
	for i in range(mini(outer.size(), 3)):
		var p: Vector3 = outer[int(float(i) * maxi(0, outer.size() - 1) / 2.0)]
		_spawn_story_patrol("goblin_scout", p, "scout:%d"%i)
	for i in range(mini(deep.size(), 3)):
		var p: Vector3 = deep[int(float(i) * maxi(0, deep.size() - 1) / 2.0)]
		_spawn_story_patrol("armored_hobgoblin" if i < 2 else "goblin_shaman", p, "warrior:%d"%i)
	for i in range(mini(cave.size(), 4)):
		var q: Vector3 = cave[int(float(i) * maxi(0, cave.size() - 1) / 3.0)]
		var key:String="undead:%d"%i if i<2 else "elite:%d"%(i-2)
		_spawn_story_patrol(["risen_skeleton_warrior", "risen_skeleton_warrior", "bone_knight", "necromancer"][i],q,key)

func _spawn_story_patrol(id:String,p:Vector3,key:String)->void:
	var actor:Node3D=spawn_roster(id,p)
	if is_instance_valid(actor):
		actor.set_meta("story_patrol",key)
		actor.set_meta("story_objective",true)
		if key.begins_with("scout:"):actor.set_meta("original_scout_home",actor.home)
		if key in ["warrior:0","warrior:1"]:actor.set_meta("original_warrior_home",actor.home)

# The guided opening leads the player down the physical old bridge.
# Its three story patrol scouts must be inside the walkable forest road,
# not separated by a valid rail collision. Keep legacy forest homes,
# actual actor identity, health, patrol IDs and completed saves intact.
var astra_simple_visuals:=false
func configure_astra_goblin_meshes(enabled:bool)->void:
	astra_simple_visuals=enabled
	for actor in enemies:
		if is_instance_valid(actor):preload("res://combat/astra_goblin_mesh_v163.gd").apply(actor,enabled)

func configure_story_patrol_approach(enabled:bool)->void:
	var zs:Array[float]=[-80.8,-85.0,-89.1]
	var offsets:Array[float]=[.65,-.70,.65]
	for a in enemies:
		if not is_instance_valid(a) or a.dead or not a.has_meta("original_scout_home"):continue
		if bool(a.get_meta("guided_scout_route",false))==enabled:continue
		var home:Vector3=a.get_meta("original_scout_home")
		if enabled:
			var key:String=str(a.get_meta("story_patrol",""))
			var i:int=clampi(int(key.get_slice(":",1)),0,2)
			var z:float=zs[i]
			var x:float=realm.path_x(z)+offsets[i]
			var candidate:=Vector3(x,_floor(Vector3(x,0,z)),z)
			if not _legal(candidate) or _safe(candidate):continue
			home=candidate
		a.set_meta("guided_scout_route",enabled)
		preload("res://combat/story_scout_finish_v111.gd").apply(a,enabled)
		a.home=home;a.position=home;a.base_y=home.y
	# Only the two required original guided Deep Forest warriors use the
	# dry southern bridge approach. The third shaman and legacy homes stay
	# unchanged. Never relocate a defeated patrol or modify its combat stats.
	for a in enemies:
		if not is_instance_valid(a) or a.dead or not a.has_meta("original_warrior_home"):continue
		if bool(a.get_meta("guided_warrior_route",false))==enabled:continue
		var home:Vector3=a.get_meta("original_warrior_home")
		if enabled:
			var index:int=int(str(a.get_meta("story_patrol","warrior:0")).get_slice(":",1))
			var z:float=-98.0 if index==0 else -108.5
			var x:float=realm.path_x(z)+(-.85 if index==0 else .85)
			var candidate:=Vector3(x,_floor(Vector3(x,0,z)),z)
			if not _legal(candidate) or _safe(candidate) or is_finite(realm.water_surface_at(x,z)):continue
			home=candidate
		a.set_meta("guided_warrior_route",enabled)
		a.home=home;a.position=home;a.base_y=home.y
	ai_selection_dirty=true

func restore_story_patrols()->void:
	if survival_mode:return
	for actor in enemies:
		if not is_instance_valid(actor) or not actor.has_meta("story_patrol"):continue
		if campaign.story_patrols.has(str(actor.get_meta("story_patrol"))):
			actor.dead=true
			actor.health=0
			actor.hide()
			active_ai.erase(actor.get_instance_id())

func _safe(p: Vector3) -> bool:
	if demon_active and is_instance_valid(demon_realm): return not demon_realm.contains(p) or demon_realm.safe_zone(p)
	if survival_mode: return absf(p.x) > 7900.0
	return absf(p.x) > 7900.0 or (p.z > -43.0 and p.z < 64.0 and absf(p.x - realm.path_x(p.z)) < 34.0) or (is_instance_valid(villages) and villages.safe_zone(p)) or (is_instance_valid(palace) and palace.safe_zone(p)) or (is_instance_valid(castle) and castle.contains_point(p)) or (realm.has_method("lake_safe_zone") and realm.lake_safe_zone(p))

func _floor(p: Vector3) -> float:
	if is_instance_valid(castle) and castle.contains_point(p): return castle.height_at(p.x, p.z)
	return realm.height_at(p.x, p.z)
func _legal(p: Vector3) -> bool:
	if demon_active and is_instance_valid(demon_realm):return demon_realm.enemy_walkable(p)
	if is_instance_valid(castle) and castle.contains_point(p): return castle.legal_position(p)
	return realm.legal_position(p)
func spawn_at(kind: String, p: Vector3, hp: float, s: float) -> void :
	spawn(kind, p.x, p.z, hp, s, p.y)

func objective_enemy() -> Node3D:
	if campaign.chill or survival_mode:return null
	var step:String=campaign.quest_id()
	var tags:Dictionary={"scouts":"scout","warriors":"warrior","watcher":"fiend","dead":"undead","guards":"elite","warden":"warden","banshee":"vespera","plague":"marrow","reaper":"kaelen","archangel":"regent","general":"demon_general_ignis","demon_king":"demon_king"}
	var tag:String=str(tags.get(step,""))
	if tag.is_empty():return null
	var patrol:bool=step in ["scouts","warriors","dead","guards"]
	var best:Node3D
	var nearest:float=INF
	for actor in enemies:
		if not is_instance_valid(actor) or actor.dead or actor.get_meta("creator_actor",false):continue
		if bool(actor.get_meta("demon_actor",false))!=demon_active:continue
		if patrol:
			if not actor.has_meta("story_patrol") or campaign.story_patrols.has(str(actor.get_meta("story_patrol"))) or campaign.patrol_family(actor.kind)!=tag:continue
		elif actor.kind!=tag or not actor.get_meta("story_objective",false):continue
		var distance:float=actor.position.distance_to(hero.position)
		if distance<nearest:best=actor;nearest=distance
	return best

func _spawn_boss_once(kind: String, z: float, hp: float, s: float, defeated: bool = false) -> void :
	if defeated or spawned_bosses.has(kind): return
	var r: = Roster.by_legacy(kind)
	var p: = Vector3(realm.path_x(z), 0, z);p.y = _floor(p)
	var a: = spawn_roster(str(r.id), p) if not r.is_empty() else spawn(kind, p.x, p.z, hp, s, p.y)
	if is_instance_valid(a):
		spawned_bosses[kind] = true
		a.set_meta("story_objective", true)
		a.set_meta("boss_subtitle",campaign.boss_epithet(kind))

func sync_encounters() -> void :
	if campaign.chill or survival_mode: return
	if demon_active:
		_sync_demon_boss()
		return
	if campaign.quest_id()=="watcher":
		_spawn_boss_once("fiend", -68, 120, 0.42, campaign.fiend)
	if campaign.quest_id()=="warden":
		_spawn_lord("warden", 0, 340, 1.8)

func _spawn_lord(kind: String, index: int, hp: float, size: float) -> void :
	if spawned_bosses.has(kind): return
	var points: Array = arenas.boss_points() if is_instance_valid(arenas) else realm.exploration_spawn_points("lords")
	if index < points.size():
		var record: = Roster.by_legacy(kind)
		if record.is_empty():
			var before: = enemies.size()
			spawn_at(kind, points[index], hp, size)
			if enemies.size() > before: spawned_bosses[kind] = true
		else:
			var actor:Node3D=spawn_roster(str(record.id),points[index])
			if is_instance_valid(actor):
				spawned_bosses[kind]=true
				actor.set_meta("story_objective",true)
				actor.set_meta("boss_subtitle",campaign.boss_epithet(kind))

func _citadel_position(p: Vector3) -> bool:
	if not is_instance_valid(arenas): return false
	var center: Vector3 = arenas.boss_point("vespera")
	return Vector2(p.x, p.z).distance_to(Vector2(center.x, center.z)) < 38.0

func can_spawn_roster(id: String, p: Vector3) -> bool:
	var rec: = Roster.get_record(id)
	if rec.is_empty() or _safe(p): return false
	if rec.realm == "demon": return demon_active and is_instance_valid(demon_realm) and demon_realm.contains(p) and _legal(p)
	if demon_active: return false
	if survival_mode: return rec.id in ["risen_skeleton_warrior", "crypt_zombie"]
	if rec.biome == "witch_citadel": return _citadel_position(p)
	if _citadel_position(p): return false
	return true

func _can_enemy_step(a: Node3D, p: Vector3) -> bool:
	if a.get_meta("creator_actor",false): return _creator_position_allowed(p) and _legal(p)
	if _safe(p) or not _legal(p): return false
	if a.get_meta("guided_scout_route",false):
		# Patrol wandering must stay on the same physical side of the
		# bridge rail as the player. Other wild and legacy foes roam freely.
		if absf(p.x-realm.path_x(p.z))>1.55 or p.z>-79.5 or p.z<-90.5:return false
	# Large native wolves/hounds must stop with their real muzzle outside
	# the player's capsule. They can still retreat from a preexisting overlap.
	if _long_ground_beast(a) and is_instance_valid(hero) and absf(hero.position.y-p.y)<1.45:
		var box:AABB=_camera_actor_envelope(a)
		var front:float=clampf(maxf(0.,-box.position.z)*a.global_basis.get_scale().z+.22,.9,2.03)
		var after:float=_planar_distance(p,hero.position)
		if after<front and after+.002<_planar_distance(a.position,hero.position):return false
	var record: Dictionary = a.get_meta("roster_record", {})
	if not record.is_empty() and record.biome == "witch_citadel": return _citadel_position(p)
	return not _citadel_position(p) if not demon_active else true

func spawn_invasion(id: String, p: Vector3) -> Node3D:

	var rec: = Roster.get_record(id)
	if rec.is_empty() or rec.realm != "demon" or demon_active or survival_mode or campaign.chill or _safe(p) or _citadel_position(p) or not _legal(p): return null
	var a: = spawn(str(rec.legacy_kind), p.x, p.z, float(rec.hp), float(rec.scale), p.y, id)
	if is_instance_valid(a): a.set_meta("invasion_actor", true);a.set_meta("demon_actor", false)
	return a

func spawn_pilot_grunt(p: Vector3) -> Node3D:
	return spawn_roster("abyssal_demon_grunt", p)

func spawn_roster(id: String, p: Vector3) -> Node3D:
	var rec: = Roster.get_record(id)
	if not can_spawn_roster(id, p): return null
	var a: = spawn(str(rec.legacy_kind), p.x, p.z, float(rec.hp), float(rec.scale), p.y, str(rec.id))
	if is_instance_valid(a) and rec.realm == "demon": a.set_meta("demon_actor", true)
	return a

func _creator_position_allowed(p:Vector3)->bool:
	if not p.is_finite():return false
	if demon_active and is_instance_valid(demon_realm):return demon_realm.contains(p)
	var extent:float=realm.world_extent()-2.0
	return absf(p.x)<extent and absf(p.z)<extent

func spawn_creator_monster(id:String,object_id:String,t:Transform3D,realm_id:String)->Node3D:
	if not creator_allowed or not t.origin.is_finite():return null
	var rec:=Roster.get_record(id)
	if rec.is_empty() or not rec.get("authored",false):return null
	var a:=spawn(str(rec.legacy_kind),t.origin.x,t.origin.z,float(rec.hp),float(rec.scale),t.origin.y,str(rec.id))
	if not is_instance_valid(a):return null
	a.name=object_id
	a.set_meta("creator_id",object_id)
	a.set_meta("creator_actor",true)
	a.set_meta("creator_realm",realm_id)
	a.set_meta("demon_actor",realm_id=="demon")
	a.set_meta("wild_patrol",true)
	a.set_meta("spawn_phase",float(a.get_instance_id()%100)*.07)
	# Selection only: Area on layer 8 never blocks walking, arrows or physics.
	var picker:=Area3D.new()
	picker.name="CreatorSelection"
	picker.collision_layer=8;picker.collision_mask=0;picker.monitoring=false
	var shape:=CollisionShape3D.new()
	var sphere:=SphereShape3D.new()
	var height:float=clampf(float(a.get_meta("visual_height",2.0)),1.0,18.0)
	sphere.radius=clampf(height*.43,.65,4.5);shape.shape=sphere;shape.position.y=height*.55
	picker.add_child(shape);a.add_child(picker)
	# The imported model is proportioned exactly as the normal roster actor.
	# The saved basis is applied to the actor root, so scaling/rotation survives.
	a.global_transform=t
	a.home=a.position
	a.base_y=a.position.y
	if _is_dragon(a):
		var flight:=CreatorDragonFlight.new()
		flight.setup_placed(realm,a,float(a.get_instance_id()%100)*.15,func(p):return not _creator_position_allowed(p))
		a.set_meta("flight",flight)
	return a

func creator_relocate(a:Node3D)->void:
	if not is_instance_valid(a) or not a.get_meta("creator_actor",false):return
	a.home=a.position;a.base_y=a.position.y
	if a.has_meta("flight") and a.get_meta("flight").has_method("relocate"):a.get_meta("flight").relocate(a)

func remove_creator_actor(a:Node3D)->void:
	if not is_instance_valid(a) or not a.get_meta("creator_actor",false):return
	enemies.erase(a);active_ai.erase(a.get_instance_id())
	a.hide();a.queue_free()

func spawn(kind: String, x: float, z: float, hp: float, s: float, y_override: float = INF, roster_id: String = "", record_override: Dictionary = {}) -> Node3D:
	var a: = Actor.new()
	add_child(a)
	var source: = "res://assets/actors/enemy.glb"
	var record: = record_override if not record_override.is_empty() else (Roster.get_record(roster_id) if not roster_id.is_empty() else (Roster.get_record("risen_skeleton_warrior") if kind == "skeleton" else Roster.by_legacy(kind)))

	var variants: Dictionary = {"troll": "troll", "iron_guardian": "guardian", "fiendling": "enemy", "scout": "goblin_lv1", "warrior": "goblin_lv2", "goblin3": "goblin_lv3", "goblin4": "goblin_lv4", "goblin_king": "goblin_king", "dragon": "dragon_hydra", "dragon_frost": "dragon_ivory", "dragon_onyx": "dragon_onyx", "winged_knight": "demon_knight", "shaman": "shaman", "undead": "undead", "zombie": "villager", "skeleton": "undead", "elite": "demon_knight", "necromancer": "necromancer", "regent": "fallen_falcon", "warden": "hollow_sage", "witch": "witch", "warlock": "warlock", "marrow": "necromancer", "kaelen": "demon_knight", "vespera": "witch"}
	var candidate: = "res://assets/actors/" + str(variants.get(kind, "enemy")) + ".glb"
	if ResourceLoader.exists(candidate): source = candidate
	if kind == "fiend": source = "res://assets/cosmic/hybrid.glb"
	elif kind in ["warden", "shaman", "necromancer"] and source.ends_with("enemy.glb"): source = "res://assets/actors/wizard.glb"
	if not record.is_empty(): source = str(record.model)
	var is_air: bool = kind in ["fiend", "witch", "warlock", "vespera", "winged_knight", "blood_bat_fiend"]
	var y: float = (y_override if is_finite(y_override) else _floor(Vector3(x, 0, z))) + (0.25 if kind in ["dragon", "dragon_frost", "dragon_onyx", "dragon_emerald"] else (2.45 if is_air else 0.0))
	a.configure(source, kind, hp, Vector3(x, y, z), s)
	a.set_meta("model_source", source)
	if not record.is_empty():
		if record.get("pilot_bonus", false): a.set_meta("pilot_id", record.id)
		else: a.set_meta("roster_id", record.id)
		a.set_meta("roster_record", record)
		a.set_meta("attack_power", record.atk);a.set_meta("move_speed", record.speed)
		if str(record.id) == "obsidian_gargoyle" and a.rig and a.rig.install_sky_knight_flight():
			a.set_meta("authored_winged_flight", true)
	if kind == "troll" and not record.get("authored", false): _troll_appearance(a)
	if survival_mode and record.get("authored", false) and str(record.id) in ["crypt_zombie", "risen_skeleton_warrior"]:
		_survival_appearance(a)
	if kind == "zombie":
		if not record.get("authored", false): _infected_appearance(a)
		if a.rig and a.rig.is_skeletal():
			var claw: String = a.rig._resolve(["punch_left", "punch_right", "punch"])
			if not claw.is_empty(): a.rig.clips["attack"] = StringName(claw)
	if _is_dragon(a) and not record.get("authored", false): a.set_meta("wings", DragonWings.attach(a, kind, s))
	if kind == "winged_knight" and not record.get("authored", false):
		var m: = ShaderMaterial.new();m.shader = preload("res://world/colossus_galaxy.gdshader");m.set_shader_parameter("astral_atlas", load("res://assets/actors/astral_galaxy_atlas.png"));m.set_shader_parameter("tint", Color(0.13, 0.05, 0.48));m.set_shader_parameter("hot_tint", Color(0.26, 0.55, 1.0))
		var wings: = AstralWings.new();a.add_child(wings);wings.build(2.45 * s, m);a.set_meta("wings", wings)
	if (kind == "witch" or kind == "warlock") and not record.get("authored", false):

		var broom: = MeshInstance3D.new(); var rod: = CylinderMesh.new();rod.height = 1.7 * s;rod.top_radius = 0.045 * s;rod.bottom_radius = 0.12 * s;rod.radial_segments = 7;broom.mesh = rod
		var wood: = StandardMaterial3D.new();wood.albedo_color = Color(0.18, 0.1, 0.07);broom.material_override = wood;a.add_child(broom);broom.position = Vector3(0, 0.46 * s, 0.14 * s);broom.rotation.x = PI * 0.5;a.set_meta("broom", broom);a.set_meta("broom_scale", s)
	a.cooldown = 1.5
	var level: int = {"troll": 2, "fiendling": 2, "iron_guardian": 4, "scout": 1, "warrior": 2, "shaman": 2, "undead": 3, "zombie": 1, "skeleton": 2, "elite": 4, "necromancer": 4, "fiend": 5, "warden": 5, "regent": 5, "witch": 5, "warlock": 5, "goblin3": 3, "goblin4": 4, "goblin_king": 5, "dragon": 6, "dragon_frost": 6, "dragon_onyx": 7, "winged_knight": 5, "marrow": 5, "kaelen": 5, "vespera": 5}.get(kind, 1)
	if not record.is_empty(): level = int(record.tier)
	a.set_meta("level", level)
	if kind in BOSS_KINDS:
		a.set_meta("boss_phase", 1)
		a.set_meta("boss_subtitle", {"warden": "First Lord of the Eclipse", "vespera": "Witch of the Ravine Citadel", "marrow": "Third Lord of the Eclipse", "kaelen": "Fourth Lord of the Eclipse", "regent": "Pale Sovereign of the Eclipse Throne", "fiend": "Watcher of the Valley", "goblin_king": "King of the Goblin Den", "dragon": "Flame of the Ancient Hollow", "dragon_frost": "Keeper of the Frost Hollow", "dragon_onyx": "The Black Eclipse Dragon"}.get(kind, "Lord of the Eclipse"))
		a.set_meta("windup", -1.0)
		a.set_meta("pattern", 0)
	var tag: = Label3D.new()
	tag.text = "Lv.%d · %s" % [level, {"troll": "Forest Troll", "iron_guardian": "Iron Guardian", "fiendling": "Clawed Fiend", "scout": "Goblin Scout", "warrior": "Goblin Warrior", "shaman": "Shaman", "undead": "Dark Undead", "zombie": "Infected Villager", "skeleton": "Grave Skeleton", "elite": "Elite Guardian", "necromancer": "Necromancer", "fiend": "Umbral Heliac", "warden": "Hollow Sage", "regent": "Fallen Falcon", "witch": "Flying Witch", "warlock": "Flying Warlock", "marrow": "Marrow, Plague Weaver", "kaelen": "Kaelen, Mirror Mask", "vespera": "Vespera, Rift Mistress", "goblin3": "Goblin Berserker", "goblin4": "Goblin Champion", "goblin_king": "The Goblin King", "dragon": "Ancient Ember Hydra", "dragon_frost": "Ancient Ivory Dragon", "dragon_onyx": "Ancient Onyx Dragon", "winged_knight": "Winged Eclipse Sentinel"}.get(kind, kind)]
	if not record.is_empty(): tag.text = "Lv.%d · %s" % [level, record.name]
	tag.position.y = (10.8 * s if _is_dragon(a) else (3.2 * s if kind == "goblin_king" else 2.25 * s)) if kind != "fiend" else 1.6
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.fixed_size=true
	tag.pixel_size = .0018
	tag.font_size = 25
	tag.modulate = Color(.89,.83,.70,.86)
	tag.outline_size = 4
	tag.no_depth_test = false
	tag.visible=false
	a.add_child(tag)
	a.set_meta("combat_nameplate",tag)
	a.set_meta("combat_name",tag.text)
	enemies.append(a)
	if kind == "fiend" and a.visual and not record.get("authored", false): realm.animate_flame(a.visual)
	if not record.is_empty():
		_apply_roster_visual(a, record)
		tag.position.y = float(a.get_meta("visual_height", tag.position.y)) + 0.22
	if astra_simple_visuals:preload("res://combat/astra_goblin_mesh_v163.gd").apply(a,true)
	return a

func _visual_module(record: Dictionary):
	var id: String = str(record.get("prototype_id", record.id))
	var file: String = "res://world/monster_demon_visual_v13.gd" if record.realm == "demon" else ("res://world/monster_beast_visual_v13.gd" if id in ["water_slime", "forest_slime", "poison_slime", "fire_slime", "golden_slime", "giant_king_slime", "shadow_wolf", "cave_spider_queen", "moss_treant", "stone_gargoyle", "horned_minotaur", "emerald_cave_wyvern", "three_headed_ember_hydra", "black_onyx_dragon"] else "res://world/monster_main_visual_v13.gd")
	if not visual_modules.has(file) and ResourceLoader.exists(file): visual_modules[file] = load(file)
	return visual_modules.get(file)

func _apply_roster_visual(a: Node3D, record: Dictionary) -> void :


	if record.get("pilot", false): return
	var mod = _visual_module(record)
	if mod != null:
		var proxy: = record.duplicate();proxy.id = record.get("prototype_id", record.id)
		mod.apply(a, proxy)

func _animate_roster(a: Node3D, dt: float, moving: bool) -> void :
	var r: Dictionary = a.get_meta("roster_record", {})
	if r.is_empty() or r.get("pilot", false): return
	var mod = _visual_module(r)
	if mod == null: return
	var proxy: = r.duplicate();proxy.id = r.get("prototype_id", r.id)
	if r.realm == "demon" or str(proxy.id) in ["water_slime", "forest_slime", "poison_slime", "fire_slime", "golden_slime", "giant_king_slime", "shadow_wolf", "cave_spider_queen", "moss_treant", "stone_gargoyle", "horned_minotaur", "emerald_cave_wyvern", "three_headed_ember_hydra", "black_onyx_dragon"]:
		mod.animate(a, dt, moving, a.attack > 0.0 or float(a.get_meta("windup", -1.0)) >= 0.0)
	else: mod.animate(a, proxy, dt, moving)

func _role(a: Node3D) -> String: return str(a.get_meta("roster_record", {}).get("role", ""))
func _atk(a: Node3D, default_: float) -> float: return float(a.get_meta("attack_power", default_))
func _speed(a: Node3D, default_: float) -> float: return float(a.get_meta("move_speed", default_))

func _ensure_flash_resources()->void:
	if is_instance_valid(flash_texture):return
	var im:=Image.create(64,64,false,Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var radius:=Vector2((float(x)+.5)/32.-1.,(float(y)+.5)/32.-1.).length()
			var falloff:float=maxf(0.,1.-radius)
			var alpha:float=pow(falloff,2.5)*.78+pow(falloff,9.)*.18
			im.set_pixel(x,y,Color(1.,1.,1.,alpha))
	flash_texture=ImageTexture.create_from_image(im)
	flash_mesh=QuadMesh.new();flash_mesh.size=Vector2.ONE

func _soft_material(color:Color)->StandardMaterial3D:
	_ensure_flash_resources()
	var mat:=StandardMaterial3D.new();mat.albedo_texture=flash_texture;mat.albedo_color=color
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	mat.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	return mat

func flash(p:Vector3,color:Color,s:float=.2)->void:
	_ensure_flash_resources()
	var glow:MeshInstance3D=null
	for n in flash_pool:
		if is_instance_valid(n) and not n.visible:glow=n;break
	if not is_instance_valid(glow):
		if flash_pool.size()>=MAX_FLASH_POOL:return
		glow=MeshInstance3D.new();glow.name="SoftTransientGlow";glow.mesh=flash_mesh
		glow.material_override=_soft_material(color)
		glow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(glow);flash_pool.append(glow)
	glow.global_position=p;glow.scale=Vector3.ONE*maxf(s*1.65,.035)
	glow.material_override.albedo_color=Color(color.r,color.g,color.b,minf(.7,color.a*.63))
	glow.show()
	effects.append({"node":glow,"time":.18,"size":s,"glow":true,"color":color})

func _contact_sparks(p:Vector3,direction:Vector3,heavy:bool)->void:
	var burst:Node3D=null
	for n in impact_pool:
		if is_instance_valid(n) and not n.active_burst:burst=n;break
	if burst==null:
		if impact_pool.size()>=MAX_IMPACT_POOL:return
		burst=preload("res://combat/impact_sparks_v22.gd").new();add_child(burst);impact_pool.append(burst)
	burst.burst(p,direction,heavy,Color(1.,.68,.28))

func _guided_golden_sweep()->bool:
	return campaign.story.guided_start and not campaign.chill and not survival_mode

func launch(p: Vector3, d: Vector3, friendly: bool, power: float, kind: String, source_actor:Node3D=null) -> void :
	var ball: = MeshInstance3D.new()
	var guided_gold:bool=kind=="golden_slash" and _guided_golden_sweep()
	var exact_arrow:bool=false
	var m: = SphereMesh.new()
	m.radius = 0.18 if kind == "bomb" else (0.13 if kind in ["poison","slime_bolt"] else (.065 if kind=="magic" else (.13 if kind!="bolt" else .055)))
	m.height = m.radius * 2
	m.radial_segments = 12
	m.rings = 8
	if guided_gold:
		ball.mesh=GoldenSweep.wave_mesh()
	elif kind in ["slash", "golden_slash"]:
		var surf: = SurfaceTool.new()
		surf.begin(Mesh.PRIMITIVE_TRIANGLES)
		for idx in range(14):
			var a: float = -0.95 + float(idx) / 14.0 * 1.9
			var b: float = -0.95 + float(idx + 1) / 14.0 * 1.9
			var va: = Vector3(sin(a) * 0.92, 0, - cos(a) * 0.92)
			var vb: = Vector3(sin(b) * 0.92, 0, - cos(b) * 0.92)
			var vc: = Vector3(sin(a) * 1.12, 0.02, - cos(a) * 1.12)
			var vd: = Vector3(sin(b) * 1.12, 0.02, - cos(b) * 1.12)
			for v in [va, vb, vc, vc, vb, vd]: surf.add_vertex(v)
		surf.generate_normals()
		ball.mesh = surf.commit()
	elif kind in ["arrow", "arrow_rain"]:
		var archer:Node3D=source_actor if is_instance_valid(source_actor) else hero
		if kind=="arrow" and friendly and is_instance_valid(archer) and archer.ranged_motion!=null and is_instance_valid(archer.ranged_motion.arrow_mesh):
			ball.mesh=archer.ranged_motion.arrow_mesh;exact_arrow=true
		else:
			var shaft: = CylinderMesh.new()
			shaft.top_radius = 0.006
			shaft.bottom_radius = 0.010
			shaft.height = 1.0 if kind == "arrow_rain" else 0.52
			shaft.radial_segments = 7
			ball.mesh = shaft
	else: ball.mesh = m
	var material: = StandardMaterial3D.new()
	material.albedo_color = Color(0.12, 1.0, 0.58) if kind == "shadow_spell" else (Color(0.78, 0.33, 1.0) if kind in ["rune", "slash"] else (Color(1.0, 0.37, 0.04) if not friendly else Color(0.45, 0.86, 1.0)))
	if kind == "golden_slash": material.albedo_color = Color(1.0, 0.8, 0.15)
	if kind == "arrow_rain": material.albedo_color = Color(0.28, 1.0, 0.48)
	if kind == "poison": material.albedo_color = Color(0.42, 0.92, 0.08)
	if kind == "slime_bolt": material.albedo_color = Color(0.22, 0.65, 1.0)
	if kind == "bomb": material.albedo_color = Color(0.95, 0.33, 0.06)
	material.emission_enabled = true
	material.emission = material.albedo_color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if kind in ["magic","shadow_spell","fire","poison","slime_bolt","bolt"]:
		material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
		material.albedo_color.a=.55
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if guided_gold:material=GoldenSweep.material()
	if not exact_arrow:ball.material_override = material
	ball.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	ball.position = p
	if kind in ["slash", "golden_slash"]:
		ball.rotation.y = atan2( - d.x, - d.z)
		if kind == "golden_slash": ball.scale = Vector3.ONE * 2.3
	elif kind in ["arrow", "arrow_rain"]:
		ball.basis=Basis(Quaternion(Vector3.UP,d.normalized()))
	if kind in ["magic","shadow_spell","fire","poison","slime_bolt","bolt"]:
		_ensure_flash_resources()
		var spell_color:Color=material.albedo_color
		if kind=="magic":spell_color=Color(.31,.72,1.,.78)
		# No opaque spherical surface: an airy gradient core and a tiny
		# tapered directional streak show energy traveling through space.
		ball.mesh=flash_mesh;ball.material_override=_soft_material(spell_color)
		ball.scale=Vector3.ONE*(.24 if kind=="magic" else .27)
		var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var travel:Vector3=d.normalized()
		var view:Vector3=Vector3.BACK
		var cam:=get_viewport().get_camera_3d()
		if is_instance_valid(cam):view=(cam.global_position-p).normalized()
		var side:Vector3=travel.cross(view).normalized()*.072
		if side.length_squared()<.0001:side=Vector3.RIGHT*.072
		var nose:Vector3=travel*.18;var tail:Vector3=-travel*.92
		for v in [[nose,.15],[side,.76],[tail,0.],[nose,.15],[tail,0.],[-side,.76]]:
			st.set_color(Color(spell_color.r,spell_color.g,spell_color.b,float(v[1])))
			st.add_vertex(v[0])
		var streak:=MeshInstance3D.new();streak.mesh=st.commit()
		var streak_mat:=StandardMaterial3D.new();streak_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		streak_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;streak_mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
		streak_mat.vertex_color_use_as_albedo=true;streak_mat.cull_mode=BaseMaterial3D.CULL_DISABLED;streak_mat.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
		streak.material_override=streak_mat;streak.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ball.add_child(streak)
	shots.append({"trail_cd":0.,"node": ball, "velocity": d.normalized() * (8.0 if not friendly else 18.0), "friendly": friendly, "life": 6.0, "damage": power, "kind": kind, "friendly_source":source_actor, "attacker_id": ai_source.get_instance_id() if not friendly and is_instance_valid(ai_source) else 0, "creator_shot":not friendly and is_instance_valid(ai_source) and ai_source.get_meta("creator_actor",false)})
func _spend_stamina(amount:float)->bool:
	if creator_allowed:return true
	if stamina+0.001<amount:return false
	stamina=maxf(0.,stamina-amount)
	stamina_delay=maxf(stamina_delay,.26)
	return true

func _guard_front(origin:Vector3)->bool:
	if not origin.is_finite():return true
	var delta:=origin-hero.position;delta.y=0.
	if delta.length_squared()<.05:return true
	return -hero.global_basis.z.dot(delta.normalized())>.12

func set_guard_input(held:bool)->void:
	guard_input=held
	var able:bool=held and health>0. and guard_break_time<=0. and dodge_remaining<=0. and (melee_elapsed<0.0 or melee_phase()>=.80) and (ranged_elapsed<0. or ranged_phase()>=.80)
	if able and (not guard or (hero.rig and not hero.rig.action_locked and hero.rig.current_state!="guard")):
		if melee_elapsed>=0.:_cancel_melee()
		if ranged_elapsed>=0.:_cancel_ranged()
		hero.trigger_anim("guard")
	guard=able
	if not guard and hero.rig and hero.rig.current_state=="guard":
		hero.rig.release_action()

func begin_roll()->bool:
	if health<=0. or dodge_remaining>0. or guard_break_time>0. or player_stagger>0.:return false
	# Committed windup/swing cannot be cancelled into invulnerability;
	# dodge can take over the final recovery, where it reads naturally.
	if melee_elapsed>=0. and melee_phase()<.70:return false
	if ranged_elapsed>=0. and ranged_phase()<.70:return false
	if not _spend_stamina(12.):return false
	if melee_elapsed>=0.:_cancel_melee()
	if ranged_elapsed>=0.:_cancel_ranged()
	guard=false;dodge_remaining=DODGE_DURATION;dodge_elapsed=0.
	hero.trigger_anim("dodge")
	return true

func hurt(n:float,status:String="",origin:Vector3=Vector3.INF)->void:
	if creator_allowed:
		health=max_health
		return
	if invulnerability>0 or campaign.chill or _safe(hero.position):return
	# A physical, finite dodge window with both startup and recovery.
	if dodge_remaining>0. and dodge_elapsed>=DODGE_START and dodge_elapsed<=DODGE_END:
		feedback="DODGED";feedback_time=.42
		return
	if not origin.is_finite() and is_instance_valid(ai_source):origin=ai_source.position
	recovery_delay=3.2
	var elemental:float=1.
	if status=="dragon_fire" and is_instance_valid(economy) and economy.has_method("damage_multiplier"):
		elemental=clampf(float(economy.damage_multiplier(status)),.35,1.)
	var guarded:bool=guard and guard_break_time<=0. and _guard_front(origin)
	var broken:=false
	var fraction:=1.0
	if guarded:
		var cost:float=clampf(n*.55+3.,8.,36.)
		if _spend_stamina(cost):
			fraction=.33 if status in ["dragon_fire","poison","shadow_spell"] else .16
			hero.trigger_anim("parry")
			shake=.22;hitstop=maxf(hitstop,.055)
			sound.cue("parry",hero.position,-3)
		else:
			stamina=0.;stamina_delay=.60;guard_break_time=.52;guard=false
			guarded=false;broken=true;fraction=.68
			if melee_elapsed>=0.:_cancel_melee()
			hero.trigger_anim("hit")
			shake=.39;sound.cue("parry",hero.position,-3)
	else:
		if melee_elapsed>=0.:_cancel_melee()
		if ranged_elapsed>=0.:_cancel_ranged()
		player_stagger=maxf(player_stagger,.17)
		if dodge_remaining<=0.:hero.trigger_anim("hit")
		shake=.34;sound.cue("heartbeat",hero.position,-5)
	health=maxf(0.,health-n*fraction*pow(.92,armor_level)*elemental)
	if status in ["shadow_spell","poison"] and not guarded:curse_time=maxf(curse_time,12.)
	feedback="GUARD BROKEN" if broken else ("GUARDED" if guarded else "HIT")
	feedback_time=.65;invulnerability=.24

func priestess_restore(amount: float, origin: Vector3) -> bool:
	if health <= 0.0: return false
	var changed: bool = health < max_health or curse_time > 0.0
	var cleansed: bool = curse_time > 0.0
	health = minf(max_health, health + amount)
	curse_time = 0.0
	if changed:
		flash(hero.position + Vector3.UP * 1.0, Color(0.92, 1.0, 0.65), 0.44)
		flash(origin + Vector3.UP * 1.1, Color(1.0, 0.73, 0.28), 0.32)
		sound.cue("heal", hero.position, -8)
		feedback = "RIEL · HEALED + CLEANSED" if cleansed else "RIEL · HEALED"
		feedback_time = 2.4
	return changed

func damage_enemy(a:Node3D,n:float,impact_origin:Vector3=Vector3.INF)->void:
	if not is_instance_valid(a) or a.get_meta("ai_suspended", false) or a.get_meta("creator_hidden",false) or a.get_meta("creator_edit_hold",false): return
	if a.dead or (campaign.chill and not a.get_meta("creator_actor",false)): return
	n *= 1.0 + weapon_level * 0.12
	if creator_allowed and creator_one_hit: n = maxf(n, a.health + 1.0)
	var point:Vector3=impact_origin if impact_origin.is_finite() else a.position+Vector3.UP*1.0
	_damage_number(a.position+Vector3.UP*minf(1.70,float(a.get_meta("visual_height",1.8))*.80),n)
	flash(point,Color(1.,.66,.30),.11)
	_contact_sparks(point,point-hero.position,n>=60.)

	shake = 0.22
	hitstop = 0.045
	if a.damage(n):
		if a.get_meta("creator_actor",false):
			feedback="CREATOR · Test monster defeated";feedback_time=1.0;return
		if survival_mode and a.has_meta("survival_id"): _survival_death(a)
		else:_normal_death(a)
		var reward: int = 800 if str(a.get_meta("roster_id", "")) == "golden_slime" else (60 if int(a.get_meta("level", 1)) == 5 else 10 * int(a.get_meta("level", 1)))
		if is_instance_valid(economy): economy.register_defeat(a, reward)
		else: coins += reward
		var prior_level: = player_level
		experience += int(a.get_meta("level", 1)) * 35
		player_level = level_for_experience(experience)
		if a.has_meta("roster_id"): campaign.roster_defeats[str(a.get_meta("roster_id"))] = true
		if a.get_meta("pilot_bonus", false): pass
		elif a.has_meta("story_patrol"):
			campaign.defeat(a.kind,str(a.get_meta("story_patrol")))
		elif not campaign.survival and (a.get_meta("invasion_actor", false) or not campaign.patrol_family(a.kind).is_empty() or (a.kind in ["fiend","warden","vespera","marrow","kaelen","regent","demon_general_ignis","demon_king"] and not a.get_meta("story_objective",false))):campaign.kills+=1
		else: campaign.defeat(a.kind)
		if is_instance_valid(survival): survival.on_defeat(a)
		sound.cue("coin", a.position)
		feedback = "LEVEL UP · %d" % player_level if player_level > prior_level else "Ash reclaimed · Lv.%s" % a.get_meta("level", 1)
		feedback_time = 1.0
	elif survival_mode and a.has_meta("survival_id"):

		a.set_meta("survival_windup", -1.0)
		a.set_meta("enemy_melee_active",false)
		a.set_meta("enemy_cast_active",false)
		if a.rig and a.rig.has("hit"):
			a.rig.release_action();a.rig.trigger("hit", 0.08)
	elif not a.kind in BOSS_KINDS and not _is_sky_actor(a):
		a.set_meta("enemy_melee_active",false)
		a.set_meta("enemy_cast_active",false)
		a.poise=maxf(a.poise,.20);a.cooldown=maxf(a.cooldown,.24)
		if a.rig and a.rig.has("hit"):
			a.rig.trigger("hit",.06)
	elif a.kind == "demon_king" and a.health <= a.max_health * 0.22 and int(a.get_meta("boss_phase", 1)) < 3:
		a.set_meta("boss_phase", 3);a.set_meta("windup", -1.0);a.cooldown = 0.5
		if a.rig and not a.get_meta("wings_unfolded", false): a.set_meta("wings_unfolded", a.rig.use_demon_phase2())
		feedback = "PHASE III · THE DEMON KING UNBOUND";feedback_time = 3.0
		flash(a.position + Vector3.UP * 2.0, Color(1, 0.08, 0.2), 0.8)
	elif a.kind in BOSS_KINDS and a.health <= a.max_health * 0.5 and int(a.get_meta("boss_phase", 1)) == 1:
		a.set_meta("boss_phase", 2)
		if a.kind == "demon_king" and a.rig: a.set_meta("wings_unfolded", a.rig.use_demon_phase2())
		a.set_meta("windup", -1.0)
		a.cooldown = 1.0
		feedback = "PHASE II · THE ECLIPSE DEEPENS"
		feedback_time = 2.0
		flash(a.position + Vector3.UP * 1.3, Color(1, 0.18, 0.37), 0.5)
		sound.cue("thunder", a.position, -7)

func _is_dragon(a: Node3D) -> bool:
	return a.kind in ["dragon", "dragon_frost", "dragon_onyx", "dragon_emerald"] or (a.kind=="abyssal_wyrm" and a.get_meta("creator_actor",false))

func _dragon_bone(a: Node3D, bone: String, fallback: Vector3) -> Vector3:
	if a.rig and is_instance_valid(a.rig.skeleton):
		var sk: Skeleton3D = a.rig.skeleton
		var idx: = sk.find_bone(bone)
		if idx >= 0: return sk.global_transform * sk.get_bone_global_pose(idx).origin
	return fallback

func _dragon_mouth_offset(a:Node3D)->float:
	# All three B05 lair models have a tip/snout bone at the mouth.
	# A legacy .8m root-forward offset creates a visible detached flame.
	var source:String=str(a.get_meta("model_source",""))
	var tip_socket:bool=source.get_file() in ["b05_29_frost_wyvern_ice_dragon.glb","b05_30_ember_dragon_fire_dragon.glb","b05_31_black_onyx_dragon.glb"]
	return 0.0 if tip_socket or (a.rig and a.rig.authored_dragon_flight) else .8

func _dragon_mouth(a: Node3D) -> Vector3:
	return _dragon_bone(a, "jaw_upper", a.position + Vector3.UP * 7.0 - a.transform.basis.z * 3.5) - a.transform.basis.z * _dragon_mouth_offset(a)

func _emit_dragon_breath(a: Node3D) -> void :
	var heads: Array = ["jaw_upper", "jaw_upper_l", "jaw_upper_r"] if a.kind == "dragon" and not a.get_meta("roster_record", {}).get("authored", false) else ["jaw_upper"]
	for head in heads:
		var mouth: = _dragon_bone(a, head, _dragon_mouth(a)) - a.transform.basis.z * _dragon_mouth_offset(a)
		var direction: Vector3 = (hero.position + Vector3.UP * 0.95 - mouth).normalized()
		var fx: = DragonBreath.new();add_child(fx);fx.configure(a.kind, 30.0)
		if fx.has_method("bind_jaw"): fx.bind_jaw(a, str(head), -_dragon_mouth_offset(a))
		fx.step(0.01, mouth, direction)
		dragon_breaths.append({"actor": a, "fx": fx, "head": head, "direction": direction, "hit_cd": 0.0})
	sound.cue("thunder", _dragon_mouth(a), -7)
	sound.cue("crackle", _dragon_mouth(a), -3)

func _update_dragon_breaths(dt: float) -> void :
	for entry in dragon_breaths:
		var a: Node3D = entry.actor; var fx: Node3D = entry.fx
		if not is_instance_valid(a) or a.dead or (campaign.chill and not a.get_meta("creator_actor",false)) or not is_active_enemy(a):
			if is_instance_valid(fx): fx.queue_free()
			entry.fx = null;continue
		var mouth: = _dragon_bone(a, str(entry.head), _dragon_mouth(a)) - a.transform.basis.z * _dragon_mouth_offset(a)
		var direction: Vector3 = entry.direction
		if not fx.step(dt, mouth, direction): entry.fx = null;continue
		entry.hit_cd = maxf(0.0, float(entry.hit_cd) - dt)
		var delta: Vector3 = hero.position + Vector3.UP * 0.95 - mouth
		var along: float = delta.dot(direction)
		var radius: float = 0.65 + along * 0.1
		if along > 0.0 and along <= fx.reach * clampf(fx.age / 0.23, 0.08, 1.0) and (delta - direction * along).length() <= radius and float(entry.hit_cd) <= 0.0 and (not _safe(hero.position) or a.get_meta("creator_actor",false)):
			entry.hit_cd = 0.4;breath_hits += 1;hurt(_atk(a, 36.0) * 0.225, "dragon_fire")
	dragon_breaths = dragon_breaths.filter( func(r): return is_instance_valid(r.fx))

func _dragon_hit_points(a: Node3D) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	for n in ["leg_front_foot.L", "leg_front_foot.R", "leg_back_foot.L", "leg_back_foot.R", "leg_front_lower.L", "leg_front_lower.R", "base", "neck1", "neck2", "jaw_upper", "tail1", "tail2"]:
		var p: = _dragon_bone(a, n, a.position + Vector3.UP * 1.0)
		pts.append(p)
	return pts

func _nearest_dragon_point(a: Node3D, p: Vector3) -> Vector3:
	var nearest: = a.position
	var dist: = INF
	for x in _dragon_hit_points(a):
		var d: float = x.distance_squared_to(p)
		if d < dist: dist = d;nearest = x
	return nearest

func creator_combat_near(radius:float=32.0)->bool:
	if not creator_allowed:return false
	for a in enemies:
		if is_instance_valid(a) and a.get_meta("creator_actor",false) and is_active_enemy(a) and a.position.distance_to(hero.position)<radius:return true
	return false

func nearest_boss(max_distance: float = 20.0) -> Node3D:
	if (campaign.chill or _safe(hero.position)) and not creator_combat_near(max_distance): return null
	var picked: Node3D
	var dist: = max_distance
	for a in enemies:
		if not is_active_enemy(a) or not a.kind in BOSS_KINDS: continue
		var d: float = a.position.distance_to(hero.position)
		if d < dist: picked = a;dist = d
	return picked

func nearest(max_distance: float = 20.0) -> Node3D:
	if (campaign.chill or _safe(hero.position)) and not creator_combat_near(max_distance): return null
	var picked: Node3D
	var md: = max_distance
	for a in enemies:
		if not is_active_enemy(a): continue
		var d: float = hero.position.distance_to(a.position)
		if d < md:
			picked = a
			md = d
	return picked
# Both HUD indicators are refreshed in the same physics tick with the
# same actor roster, current player point and sanctuary state. Share the
# exact active-enemy traversal; retain the two original strict radii,
# creator exceptions, boss kinds and first-in-roster tie behavior.
func nearest_hud_pair(target_range:float=18.0,boss_range:float=16.0)->Array[Node3D]:
	var sanctuary:bool=campaign.chill or _safe(hero.position)
	var target_allowed:bool=not sanctuary or creator_combat_near(target_range)
	var boss_allowed:bool=not sanctuary or creator_combat_near(boss_range)
	var target:Node3D;var boss:Node3D
	if not target_allowed and not boss_allowed:return [boss,target]
	var td:float=target_range;var bd:float=boss_range
	var position:Vector3=hero.position
	for a in enemies:
		if not is_active_enemy(a):continue
		var d:float=position.distance_to(a.position)
		if target_allowed and d<td:target=a;td=d
		if boss_allowed and d<bd and a.kind in BOSS_KINDS:boss=a;bd=d
	return [boss,target]

# A mobile lock should select the enemy the player is looking toward,
# not a closer monster behind the camera. Evaluate only on the lock
# button press, using existing active/visible enemies and solid walls.
func facing_lock_target(forward:Vector3,max_distance:float=25.0)->Node3D:
	if (campaign.chill or _safe(hero.position)) and not creator_combat_near(max_distance):return null
	forward.y=0.0
	if forward.length_squared()<.001:return nearest(max_distance)
	forward=forward.normalized()
	var best:Node3D
	var best_score:float=INF
	var eye:Vector3=hero.position+Vector3.UP*1.35
	var space:PhysicsDirectSpaceState3D=get_world_3d().direct_space_state
	for a in enemies:
		if not is_active_enemy(a) or not a.visible or bool(a.get_meta("demon_actor",false))!=demon_active:continue
		var d:Vector3=a.position-hero.position
		var dist:float=d.length()
		if dist>max_distance:continue
		d.y=0.0
		if d.length_squared()<.01:continue
		var alignment:float=d.normalized().dot(forward)
		if alignment<.28:continue
		var aim:Vector3=a.position+Vector3.UP*(1.0 if not _is_dragon(a) else 3.0)
		var hit:Dictionary=space.intersect_ray(PhysicsRayQueryParameters3D.create(eye,aim,2))
		if not hit.is_empty() and eye.distance_to(hit.position)<eye.distance_to(aim)-.35:continue
		var score:float=dist+8.0*(1.0-alignment)
		if score<best_score:best_score=score;best=a
	return best if is_instance_valid(best) else nearest(max_distance)

func nearest_active_enemy_name(max_distance: float = 20.0) -> String:


	if (campaign.chill or _safe(hero.position)) and not creator_combat_near(max_distance): return ""
	var picked: Node3D
	var md: = max_distance
	for a in enemies:
		if not is_active_enemy(a) or not a.visible or bool(a.get_meta("demon_actor", false)) != demon_active: continue
		var d: float = hero.position.distance_to(a.position)
		if d < md: md = d;picked = a
	if not is_instance_valid(picked): return ""
	var record: Dictionary = picked.get_meta("roster_record", {})
	if not record.is_empty(): return str(record.get("name", ""))
	for child in picked.get_children():
		if child is Label3D: return child.text.get_slice(" · ", 1)
	return ""
func melee_phase()->float:
	return clampf(melee_elapsed/maxf(melee_duration,.01),0.0,1.0) if melee_elapsed>=0.0 else -1.0

func strike(action: String) -> void:
	var melee:bool = action in ["strike","heavy"]
	var ranged:bool=action in ["magic","arrow"]
	var may_hit:bool = not (campaign.chill or _safe(hero.position)) or creator_combat_near()
	if health<=0.0 or (not may_hit and not (melee and creator_allowed)):return
	if (melee or ranged) and dodge_remaining>0.0:
		if roll_queue.is_empty():roll_queue=action
		return
	if guard_break_time>0. or player_stagger>0.:return
	if ranged and ranged_elapsed>=0.:
		if ranged_queue.is_empty():ranged_queue=action
		return
	if melee and melee_elapsed>=0.0:
		# Exactly one buffered input. Never lose a fast tap in recovery or
		# create an unbounded attack backlog from a held touch control.
		if melee_queue.is_empty():melee_queue=action
		return
	if cool>0.0:return
	var p:Vector3=hero.position+Vector3.UP*.98
	var facing:Vector3=-hero.global_basis.z.normalized()
	var cost:float=14.0 if action=="heavy" else (7.0 if action=="strike" else (14.0 if action=="cannon" else (4.0 if action=="arrow" else 0.0)))
	if action=="magic" and not creator_allowed and mana<5.:feedback="RECOVER MANA";feedback_time=.55;return
	# The Simple Story Knight is a story-first mode: ordinary sword slashes
	# stay available without stamina or mana, as requested by the owner.
	# Heavy attacks, rolls, guard and original other modes keep their costs.
	var free_basic:bool=action=="strike" and campaign.story.simple_knight and campaign.story.guided_start and hero.fallen_ready_visual
	if not free_basic and not _spend_stamina(cost):
		feedback="RECOVER STAMINA";feedback_time=.55;return
	guard=false
	hero.sword_sheathed=false
	if ranged:
		if action=="magic" and not creator_allowed:mana-=5.
		_start_ranged(action,p,facing)
		return
	if melee:
		melee_heavy=action=="heavy"
		melee_mode=2 if melee_heavy else melee_combo_index
		if not melee_heavy:melee_combo_index=1-melee_combo_index
		else:melee_combo_index=0
		melee_duration=[.58,.64,.90][melee_mode]
		if not hero.using_mount_pose and hero.weighted_melee!=null and hero.weighted_melee.valid:melee_duration=hero.weighted_melee.duration_for(melee_mode)
		melee_impact=melee_duration*.49
		melee_elapsed=0.0;melee_connected=false;melee_hit_count=0
		melee_hits.clear();melee_previous.clear();melee_freeze=0.
		melee_side=1.0 if melee_mode!=1 else -1.0
		melee_start=hero.global_position;melee_demon=demon_active
		cool=melee_duration;hero.attack=1.0;hero.last_attack=1.0
		melee_live=not hero.using_mount_pose and hero.weighted_melee!=null and hero.weighted_melee.start(melee_mode)
		if not melee_live:hero.trigger_anim("heavy" if melee_heavy else "attack")
		hero._update_weapon_visibility(hero.using_mount_pose)
		arc_timer=0.;melee_swish_played=false;melee_attack_serial+=1
		if not is_instance_valid(melee_fx):
			melee_fx=MeleeSwing.new();add_child(melee_fx);melee_fx.setup()
		melee_fx.clear_blade()
		if sound.has_method("combat_cue"):sound.combat_cue("blade_ready",melee_heavy,melee_attack_serial)
		else:sound.cue("sword",p,-7)
	else:
		cool = 0.46 if action in ["bolt", "arrow", "magic"] else 1.2
		var e: = nearest(18)
		var d: = facing
		if aim_direction.length() > 0.1:
			d = aim_direction.normalized()
			aim_direction = Vector3.ZERO
		elif e: d = (e.position + Vector3.UP * (0.0 if e.kind == "fiend" else 1.0) - p).normalized()
		if action in ["arrow", "magic"]: hero.trigger_anim("ranged" if action == "arrow" else "spell")
		launch(p + d * 0.8, d, true, 27 if action == "magic" else (22 if action in ["bolt", "arrow"] else 80), action)
		sound.cue("spell" if action == "magic" else ("parry" if action in ["arrow", "bolt"] else "cannon"), p)
		flash(p + d * 0.8, Color(1, 0.56, 0.14), 0.28 if action == "cannon" else 0.1)

func ranged_phase()->float:
	return clampf(ranged_elapsed/maxf(ranged_duration,.01),0.,1.) if ranged_elapsed>=0. else -1.

func _start_ranged(action:String,p:Vector3,facing:Vector3)->void:
	ranged_action=action;ranged_duration=.72 if action=="arrow" else .68
	ranged_release=ranged_duration*.49
	ranged_elapsed=0.;ranged_released=false;ranged_start=hero.global_position;ranged_demon=demon_active
	ranged_heading=facing
	ranged_target=aim_target;aim_target=Vector3.INF
	if aim_direction.length_squared()>.01:ranged_heading=aim_direction.normalized();aim_direction=Vector3.ZERO
	else:
		var e:Node3D=nearest(18.)
		if is_instance_valid(e):
			ranged_target=e.position+Vector3.UP*.95
			ranged_heading=(ranged_target-p).normalized()
	# Align the body with shot heading so TPP pose and projectile agree.
	var flat:=Vector3(ranged_heading.x,0.,ranged_heading.z)
	if flat.length_squared()>.01:hero.rotation.y=atan2(-flat.x,-flat.z)
	cool=ranged_duration;ranged_serial+=1
	ranged_live=not hero.using_mount_pose and hero.ranged_motion!=null and hero.ranged_motion.start()
	if not ranged_live:
		hero.trigger_anim("ranged" if action=="arrow" else "spell")
		if hero.rig and not hero.rig.player.current_animation.is_empty():
			var clip:Animation=hero.rig.player.get_animation(hero.rig.player.current_animation)
			if is_instance_valid(clip):hero.rig.player.speed_scale=clampf(clip.length/ranged_duration,.7,2.8)
	sound.cue("sword" if action=="arrow" else "wind",p,-16)

func _cancel_ranged()->void:
	ranged_elapsed=-1.;ranged_queue="";ranged_action="";cool=0.
	if is_instance_valid(hero) and hero.ranged_motion!=null:hero.ranged_motion.finish()

func _ranged_tick(dt:float)->void:
	if ranged_elapsed<0.:return
	if not is_instance_valid(hero) or health<=0. or ranged_demon!=demon_active or hero.global_position.distance_to(ranged_start)>6.:
		_cancel_ranged();return
	if ranged_live and (hero.ranged_motion==null or hero.rig.current_state!="class_cast" or hero.using_mount_pose):
		_cancel_ranged();return
	ranged_elapsed+=dt
	if ranged_live:hero.ranged_motion.seek(ranged_elapsed,ranged_released)
	if not ranged_released and ranged_elapsed>=ranged_release:
		ranged_released=true
		var p:Vector3=hero.position+Vector3.UP*.98+ranged_heading*.28
		if ranged_live:
			p=hero.ranged_motion.origin()
			hero.ranged_motion.seek(ranged_elapsed,true)
		var heading:=ranged_heading
		if ranged_target.is_finite() and p.distance_to(ranged_target)>.15:heading=(ranged_target-p).normalized()
		launch(p,heading,true,27 if ranged_action=="magic" else 22,ranged_action)
		sound.cue("spell" if ranged_action=="magic" else "parry",p,-3)
		flash(p,Color(.59,.78,1.) if ranged_action=="magic" else Color(.96,.75,.32),.13)
	if ranged_elapsed>=ranged_duration:
		var next:=ranged_queue;ranged_queue="";ranged_elapsed=-1.;cool=0.
		if hero.ranged_motion!=null:hero.ranged_motion.finish()
		if not next.is_empty():strike(next)

func melee_movement_scale()->float:
	if melee_elapsed<0.0:
		if ranged_elapsed>=0.:return .60 if ranged_phase()<.65 else .87
		return .60 if player_stagger>0. or guard_break_time>0. else 1.0
	var phase:float=melee_phase()
	if melee_freeze>0.0:return 0.0
	return (.42 if melee_heavy else .68) if phase<.40 else (.27 if melee_heavy else .52) if phase<.70 else .82

func _cancel_melee()->void:
	melee_elapsed=-1.0;melee_queue="";melee_previous.clear();melee_freeze=0.0
	if is_instance_valid(hero):
		if hero.weighted_melee!=null:hero.weighted_melee.finish()
		hero.attack=0.;hero.last_attack=0.
	cool=0.
	if is_instance_valid(melee_fx):melee_fx.clear_blade();melee_fx.hide()

func _blade_distance(a:Vector3,b:Vector3,p:Vector3)->float:
	var delta:=b-a
	return p.distance_to(a+delta*clampf((p-a).dot(delta)/maxf(delta.length_squared(),.000001),0.,1.))

func _blade_contact(line:PackedVector3Array,previous:PackedVector3Array,p:Vector3,radius:float)->bool:
	if line.size()!=2:return false
	if _blade_distance(line[0],line[1],p)<=radius:return true
	if previous.size()==2:
		# Sweep the blade length between physics frames, avoiding tunnelling
		# even when running at low mobile refresh rates.
		for k in range(4):
			var f:float=float(k)/3.
			if _blade_distance(previous[0].lerp(previous[1],f),line[0].lerp(line[1],f),p)<=radius:return true
	return false

func _long_beast_blade_contact(a:Node3D,line:PackedVector3Array,previous:PackedVector3Array)->Vector3:
	# The long body's center is inaccessible at its physical muzzle boundary.
	# Contact the actual animated head, neck, shoulders and torso, not a
	# height-only upright cylinder. No expanded range or imaginary tail hit.
	if a.rig==null or not is_instance_valid(a.rig.skeleton):return Vector3.INF
	var sk:Skeleton3D=a.rig.skeleton
	var radii:Dictionary={"Socket_Mouth":.23,"Head":.30,"Jaw":.27,"Neck2":.31,"Neck1":.34,"Chest":.39,"Spine2":.38,"Spine1":.36,"Hips":.36}
	for bone in radii:
		var bi:int=sk.find_bone(bone)
		if bi<0:continue
		var v:Vector3=sk.global_transform*sk.get_bone_global_pose(bi).origin
		var radius:float=float(radii[bone])+.08
		if _blade_contact(line,previous,v,radius):return v
	return Vector3.INF

func _melee_tick(dt:float)->void:
	# Use bounded sweep steps even on long rendered frames. The 60Hz
	# physics path normally supplies one step; delayed frames cannot skip
	# through the blade contact window or hitstop.
	var remaining:=maxf(0.,dt)
	while remaining>.000001:
		var step:=minf(remaining,1./60.)
		_melee_step(step);remaining-=step

func _melee_step(dt:float)->void:
	if melee_elapsed<0.0:
		melee_chain_timer=maxf(0.,melee_chain_timer-dt)
		if melee_chain_timer<=0.:melee_combo_index=0
		return
	if not is_instance_valid(hero) or health<=0.0 or melee_demon!=demon_active or hero.global_position.distance_to(melee_start)>6.0:
		_cancel_melee();return
	if melee_live and (hero.using_mount_pose or hero.weighted_melee==null or not hero.rig.current_state.begins_with("melee_")):
		_cancel_melee();return
	if melee_freeze>0.:
		melee_freeze=maxf(0.,melee_freeze-dt);return
	var previous_phase:float=melee_phase()
	melee_elapsed+=dt
	var phase:float=melee_phase()
	var p:Vector3=hero.global_position+Vector3.UP*1.10
	var galaxy:bool=hero.has_meta("galaxy_mantle_count") and int(hero.get_meta("galaxy_mantle_count",0))>0
	var line:=PackedVector3Array()
	if melee_live:
		hero.weighted_melee.seek(minf(melee_elapsed,melee_duration))
		line=hero.weighted_melee.line()
		hero.attack=maxf(.05,1.-phase)
		if phase>=.34 and phase<=.80:
			melee_fx.show_blade(line,galaxy,melee_heavy)
		else:melee_fx.fade_blade(dt)
	elif is_instance_valid(melee_fx):melee_fx.show_swing(p,hero.global_rotation.y,melee_elapsed,melee_impact,melee_heavy,melee_side,galaxy)
	if phase>=.35 and not melee_swish_played:
		melee_swish_played=true
		if sound.has_method("combat_cue"):sound.combat_cue("blade_swing",melee_heavy,melee_attack_serial)
		else:sound.cue("sword",p,-4)
	if phase>=.40 and previous_phase<.70:
		var reach:=3.45 if melee_heavy else 3.15
		if hero.using_mount_pose:reach+=.45
		var facing:Vector3=-hero.global_basis.z.normalized()
		var safe:bool=campaign.chill or _safe(hero.position)
		for id in active_ai:
			var a:=instance_from_id(int(id)) as Node3D
			if not is_active_enemy(a) or melee_hits.has(a.get_instance_id()):continue
			if safe and not a.get_meta("creator_actor",false):continue
			if bool(a.get_meta("demon_actor",false))!=demon_active:continue
			var hit_pos:Vector3=_nearest_dragon_point(a,p) if _is_dragon(a) else a.position+Vector3.UP*.85
			var delta:Vector3=hit_pos-p
			if absf(delta.y)>(3.0 if _is_dragon(a) else 1.85):continue
			var flat:=Vector3(delta.x,0.,delta.z)
			if flat.length()>=reach or (flat.length()>=1.25 and flat.normalized().dot(facing)<-.25):continue
			var contact:=false
			if line.size()==2:
				var h:float=clampf(float(a.get_meta("visual_height",2.0)),.65,4.5)
				var radius:float=clampf(h*.26,.38,.90)+.22
				for level in [.30,.56,.78]:
					var point:Vector3=a.position+Vector3.UP*h*float(level)
					if _blade_contact(line,melee_previous,point,radius):contact=true;hit_pos=point;break
				if _long_ground_beast(a):
					var anatomical:=_long_beast_blade_contact(a,line,melee_previous)
					contact=anatomical.is_finite()
					if contact:hit_pos=anatomical
				if _is_dragon(a):contact=_blade_contact(line,melee_previous,hit_pos,1.2)
			else:contact=phase>=.48 and previous_phase<.52
			if not contact:continue
			var ray:=PhysicsRayQueryParameters3D.create(p,hit_pos,1)
			var blockage:Dictionary=get_world_3d().direct_space_state.intersect_ray(ray)
			if not blockage.is_empty() and is_instance_valid(blockage.get("collider")) and blockage.collider.name!="RiderAndWarhorsePhysics":continue
			melee_hits[a.get_instance_id()]=true
			var prior_hp:float=a.health
			damage_enemy(a,(68.0 if melee_heavy else (42.0 if melee_mode==1 else 38.0))*melee_multiplier,hit_pos)
			if a.health>=prior_hp:continue
			melee_connected=true;melee_hit_count+=1;melee_total_contacts+=1
			melee_contact_position=hit_pos
			flash(hit_pos,Color(.85,.91,1.),.11 if melee_heavy else .06)
			if not a.dead and not _is_dragon(a) and not a.kind in BOSS_KINDS:
				a.poise=maxf(a.poise,.47 if melee_heavy else .28)
				a.cooldown=maxf(a.cooldown,.53 if melee_heavy else .30)
				a.set_meta("windup",-1.);a.set_meta("survival_windup",-1.);a.set_meta("enemy_melee_active",false)
				if a.rig and a.rig.has("hit") and a.rig.current_state!="hit":a.rig.trigger("hit",.045)
				# Small grounded recoil only, never launch or teleport an enemy.
				if not _is_sky_actor(a) and not flat.is_zero_approx():
					var knock:Vector3=a.position+flat.normalized()*(.36 if melee_heavy else .19)
					if _can_enemy_step(a,knock):knock.y=_floor(knock);a.position=knock
			var weightier:bool=hero.weighted_melee!=null and hero.weighted_melee.knight_long_blade
			melee_freeze=maxf(melee_freeze,(.105 if melee_heavy else .058) if weightier else (.085 if melee_heavy else .045))
			hitstop=maxf(hitstop,(.125 if melee_heavy else .078) if weightier else (.105 if melee_heavy else .065))
			shake=maxf(shake,(.46 if melee_heavy else .31) if weightier else (.43 if melee_heavy else .27))
			if sound.has_method("combat_cue"):sound.combat_cue("blade_contact",melee_heavy,melee_attack_serial)
			else:sound.cue("parry",p,-4)
			if feedback_time<.9:feedback="HEAVY HIT" if melee_heavy else "BLADE HIT";feedback_time=.60
	if not melee_connected and phase>=.54 and previous_phase<.54:parry()
	melee_previous=line
	if melee_elapsed>=melee_duration:
		var next:=melee_queue
		melee_queue="";melee_elapsed=-1.;melee_chain_timer=.45
		if hero.weighted_melee!=null:hero.weighted_melee.finish()
		if is_instance_valid(melee_fx):melee_fx.clear_blade();melee_fx.hide()
		cool=0.
		if not next.is_empty():strike(next)

func parry() -> bool:
	if campaign.chill or _safe(hero.position): return false
	var p: = hero.position + Vector3.UP * 1.05
	var facing: Vector3 = - hero.transform.basis.z
	var returned: = false
	for shot in shots:
		var n: Node3D = shot.node
		if not shot.friendly and (int(shot.get("attacker_id", 0)) == 0 or active_ai.has(int(shot.attacker_id))) and n.position.distance_to(p) < 3.6:
			if not _guard_front(n.position) or not _spend_stamina(5.):continue
			shot.friendly = true
			shot.kind = "reflected"
			shot.damage = 85
			var f: = nearest(30.0)
			for foe in enemies:
				if foe.kind == "fiend" and is_active_enemy(foe) and foe.position.distance_to(n.position) < 30:
					f = foe
					break
			var direction: = facing
			if f: direction = (f.position + Vector3.UP * (0.1 if f.kind == "fiend" else 0.9) - n.position).normalized()
			shot.velocity = direction * 19
			sound.cue("parry", n.position, 3)
			feedback = "FIREBALL DEFLECTED"
			feedback_time = 1.0
			hitstop = 0.05
			shake = 0.25
			flash(n.position, Color(1, 0.8, 0.3), 0.45)
			returned = true
	return returned

func is_active_enemy(a: Node3D) -> bool:
	return is_instance_valid(a) and not a.dead and ( not ai_budget_ready or active_ai.has(a.get_instance_id()))

func _planar_distance(a:Vector3,b:Vector3)->float:
	return Vector2(a.x,a.z).distance_to(Vector2(b.x,b.z))

func _is_sky_actor(a:Node3D)->bool:
	return _is_dragon(a) or _role(a) in ["fly","fly_spell"] or a.kind in ["winged_knight","witch","warlock","vespera","fiend"]

func _visual_sky_tick(a:Node3D,dt:float)->void:
	# Animation-only patrol: no boss phases, attack windups or damage.
	if _is_dragon(a) and a.has_meta("flight"):
		var flight:RefCounted=a.get_meta("flight")
		flight.update(a,hero.position,dt,false)
		if a.rig:a.rig.dragon_locomotion(flight.airborne,flight.motion_speed)
		var flap:Node3D=a.get_meta("wings") if a.has_meta("wings") else null
		if is_instance_valid(flap):flap.animate(Time.get_ticks_msec()*.001,1.28 if flight.airborne else .2)
		_animate_roster(a,dt,flight.airborne or flight.motion_speed>.2)
		return
	var theta:float=Time.get_ticks_msec()*.00052+float(a.get_instance_id()%71)
	var radius:float=5.5
	var next:Vector3=a.home+Vector3(cos(theta)*radius,0.0,sin(theta)*radius)
	if _can_enemy_step(a,next):
		var d:Vector3=next-a.position
		d.y=0
		a.rotation.y=lerp_angle(a.rotation.y,atan2(-d.x,-d.z),minf(1.0,dt*2.6))
		a.position.x=move_toward(a.position.x,next.x,dt*2.8)
		a.position.z=move_toward(a.position.z,next.z,dt*2.8)
	a.position.y=move_toward(a.position.y,_floor(a.position)+7.5+sin(theta*1.5)*.8,dt*3.0)
	if a.rig and a.rig.has("fly"):a.rig.play_state("fly",2.8,.18)
	else:a.anim(dt,true,1.0,false,2.0)
	var wing:Node3D=a.get_meta("wings") if a.has_meta("wings") else null
	if is_instance_valid(wing):wing.animate(Time.get_ticks_msec()*.001)
	_animate_roster(a,dt,true)

func _refresh_active_ai(sanctuary: bool) -> void :
	ai_selection_clock=0.0
	ai_selection_pos=hero.position
	ai_selection_state=Vector4i(int(sanctuary),int(campaign.chill),int(demon_active),int(creator_allowed))
	ai_selection_count=enemies.size()
	ai_selection_dirty=false
	ai_selection_runs+=1
	var prior: = active_ai
	active_ai = {};ai_budget_ready = true
	var candidates: Array[Dictionary] = []
	active_ai_reserved = 0
	if is_instance_valid(invasion_controller):
		active_ai_reserved = clampi(invasion_controller.reserved_ai_slots(), 0, ACTIVE_AI_LIMIT)
		for id in invasion_controller.active_demon_ids(): active_ai[int(id)] = true
	if not campaign.chill and not sanctuary or creator_allowed:
		var quest: Node3D = objective_enemy()
		for a in enemies:
			if not is_instance_valid(a) or a.dead or a.get_meta("invasion_actor", false): continue
			var placed:bool=a.get_meta("creator_actor",false)
			if bool(a.get_meta("demon_actor", false)) != demon_active: continue
			if placed and (not creator_allowed or a.get_meta("creator_hidden",false) or a.get_meta("creator_edit_hold",false)):continue
			if not placed and (campaign.chill or sanctuary):continue
			var planar:bool=placed or (survival_mode and a.has_meta("survival_id")) or _is_sky_actor(a)
			var dist:float=_planar_distance(a.position,hero.position) if planar else a.position.distance_to(hero.position)
			var limit: = 32.0
			if _is_dragon(a) and a.has_meta("flight"):
				var flight: RefCounted = a.get_meta("flight")
				dist = minf(dist, Vector2(hero.position.x,hero.position.z).distance_to(Vector2(flight.entrance.x,flight.entrance.z)) if planar else hero.position.distance_to(flight.entrance));limit = flight.VISIBILITY
			if dist > limit: continue
			# Sanctuary polygon/terrain checks can be expensive. Far candidates
			# cannot enter the AI budget, so perform these only for nearby actors.
			if not placed and _safe(a.position): continue
			var rank: int = -1 if placed else (0 if a.kind in BOSS_KINDS and dist < 45.0 else (1 if a == quest or a.get_meta("story_objective", false) or ( not a.get_meta("wild_patrol", false) and a.kind in ["scout", "warrior", "shaman", "undead", "elite", "necromancer"]) else 2))
			var score: float = rank * 1000.0 + dist - (2.5 if prior.has(a.get_instance_id()) else 0.0)
			candidates.append({"actor": a, "score": score})
		candidates.sort_custom( func(x, y): return x.score < y.score)
		for i in range(mini(maxi(0, ACTIVE_AI_LIMIT - active_ai_reserved), candidates.size())):
			var a: Node3D = candidates[i].actor;active_ai[a.get_instance_id()] = true
	# Outside the combat budget, retain at most three nearby skyline actors.
	# They animate/patrol without attacking or participating in combat.
	visual_sky.clear()
	var visual_candidates:Array[Dictionary]=[]
	for a in enemies:
		if not is_instance_valid(a) or a.dead or a.get_meta("invasion_actor",false) or active_ai.has(a.get_instance_id()):continue
		if not _is_sky_actor(a) or bool(a.get_meta("demon_actor",false))!=demon_active:continue
		var placed:bool=a.get_meta("creator_actor",false)
		if (campaign.chill and not placed) or (placed and (a.get_meta("creator_hidden",false) or a.get_meta("creator_edit_hold",false))):continue
		var dist:float=_planar_distance(a.position,hero.position)
		# A crowded nearby encounter is not part of the skyline. Ordinary
		# flyers (e.g. Ash Imp) beyond the combat cap must stay inactive,
		# not move visibly into the player's melee space. Keep the original
		# large dragons and designated sky patrols visible/animated.
		if dist<=32.0 and not _is_dragon(a) and a.kind not in ["winged_knight","witch","warlock","vespera","fiend"]:continue
		var reach:=85.0
		if _is_dragon(a) and a.has_meta("flight"):
			var flight:RefCounted=a.get_meta("flight")
			dist=minf(dist,_planar_distance(flight.entrance,hero.position))
			reach=flight.VISIBILITY
		if dist<reach:visual_candidates.append({"actor":a,"distance":dist})
	visual_candidates.sort_custom(func(x,y):return x.distance<y.distance)
	for i in range(mini(visual_candidates.size(),VISUAL_SKY_LIMIT)):
		var a:Node3D=visual_candidates[i].actor
		visual_sky[a.get_instance_id()]=true
	for a in enemies:
		if not is_instance_valid(a) or a.dead or a.get_meta("invasion_actor", false): continue
		var enabled: bool = active_ai.has(a.get_instance_id())
		var skyline:bool=visual_sky.has(a.get_instance_id())
		# State transitions only: avoid redundantly notifying the scene tree
		# and animation subsystem for every distant actor on every physics tick.
		if not a.has_meta("ai_suspended") or bool(a.get_meta("ai_suspended")) == enabled:
			a.set_meta("ai_suspended", not enabled)
		var show_actor:bool = enabled or skyline or (a.get_meta("creator_actor",false) and not a.get_meta("creator_hidden",false) and bool(a.get_meta("demon_actor",false))==demon_active and Vector2(a.position.x,a.position.z).distance_squared_to(Vector2(hero.position.x,hero.position.z))<3025.0)
		if a.visible != show_actor: a.visible = show_actor
		if a.rig and is_instance_valid(a.rig.player):
			if not enabled and prior.has(a.get_instance_id()) and a.rig.has("idle"):
				a.rig.release_action();a.rig.play_state("idle", 0.0, 0.0, true)
			var animate_actor:bool = enabled or skyline
			if a.rig.player.active != animate_actor: a.rig.player.active = animate_actor
		var process_setting:int = Node.PROCESS_MODE_INHERIT if enabled or skyline else Node.PROCESS_MODE_DISABLED
		if a.process_mode != process_setting: a.process_mode = process_setting
		if not enabled:
			a.attack = 0.0
			if a.has_meta("windup"): a.set_meta("windup", -1.0)
			a.set_meta("enemy_melee_active",false)
			a.set_meta("enemy_cast_active",false)
			a.set_meta("flight_windup",-1.)
			a.cooldown = maxf(0.35, a.cooldown)

func update(dt: float) -> void :
	if is_instance_valid(faction_war) and not survival_mode and not demon_active: faction_war.update(dt, hero.position)
	wild_clock += dt
	if wild_clock >= 0.45:
		wild_clock = 0.0
		_sync_wilderness(true)
	_tick_wild_spawn()
	sync_encounters()
	if demon_active:
		demon_clock += dt
		if demon_clock >= 0.35: demon_clock = 0.0;_sync_demon_groups()
	cool = maxf(0, cool - dt)
	arc_timer = maxf(0, arc_timer - dt)
	curse_time = maxf(0.0, curse_time - dt)
	if campaign.chill or creator_allowed: curse_time = 0.0
	update_resources(dt)
	if dwarf_slam_wait >= 0.0:
		dwarf_slam_wait -= dt
		if dwarf_slam_wait <= 0.0:
			dwarf_slam_wait = -1.0
			var landing: = Vector3(hero.position.x, _floor(hero.position), hero.position.z)
			hero.trigger_anim("heavy")
			_power_fx("dwarf", landing, - hero.transform.basis.z)
			_ultimate_area(landing, 7.0, 138.0)
			shake = 0.48
			sound.cue("thunder", landing, -5)
	for i in range(3): skill_cd[i] = maxf(0, skill_cd[i] - dt)
	ultimate_cd = maxf(0.0, ultimate_cd - dt)
	for item in damage_labels:
		item.life -= dt
		item.node.position.y += dt * 0.75
		item.node.modulate.a = clampf(item.life / 0.45, 0, 1)
		if item.life <= 0: item.node.queue_free()
	damage_labels = damage_labels.filter( func(d): return d.life > 0)
	shake = maxf(0, shake - dt * 1.7)
	hitstop = maxf(0, hitstop - dt)
	feedback_time = maxf(0, feedback_time - dt)
	invulnerability = maxf(0, invulnerability - dt)
	var sanctuary: bool = _safe(hero.position)
	if is_instance_valid(invasion_controller): invasion_controller.update_event(dt)
	# Combat, flight and hit timing still run every physics tick. Ranking distant
	# actors is a separate 10Hz job with immediate invalidation for scene state,
	# new enemies, player motion/teleport, Creator edit, and invasion budget.
	ai_selection_clock+=dt
	var state:=Vector4i(int(sanctuary),int(campaign.chill),int(demon_active),int(creator_allowed))
	var invasion_now:bool=is_instance_valid(invasion_controller) and invasion_controller.active()
	if not ai_budget_ready or ai_selection_dirty or ai_selection_count!=enemies.size() or state!=ai_selection_state or hero.position.distance_squared_to(ai_selection_pos)>0.81 or ai_selection_clock>=AI_SELECTION_INTERVAL or invasion_now or active_ai_reserved>0:
		_refresh_active_ai(sanctuary)
	_melee_tick(dt)
	_ranged_tick(dt)
	if guard: parry()
	ai_source = null
	for a in enemies:
		if not is_instance_valid(a):continue
		var placed:bool=a.get_meta("creator_actor",false)
		if a.dead:
			if survival_mode and a.has_meta("survival_death_remaining"): _survival_corpse_tick(a, dt)
			elif a.has_meta("normal_death_remaining"):_normal_corpse_tick(a,dt)
			continue
		if bool(a.get_meta("invasion_actor", false)): continue
		if not is_active_enemy(a):
			if visual_sky.has(a.get_instance_id()):
				_visual_sky_tick(a,dt)
				continue
			if not placed and not campaign.chill and not demon_active and _is_dragon(a) and a.has_meta("flight") and (sanctuary or a.position.distance_to(hero.position) > 145.0):
				var flight: RefCounted = a.get_meta("flight")
				if flight.state != "rest": flight.update(a, hero.position, dt, true)
			continue
		ai_source = a
		var in_demon: bool = bool(a.get_meta("demon_actor", false))
		if demon_active != in_demon:
			a.hide()
			if a.rig and is_instance_valid(a.rig.player): a.rig.player.active = false
			continue
		if _is_dragon(a) and a.has_meta("flight"):
			var flight: RefCounted = a.get_meta("flight")
			if campaign.chill and not placed:
				a.hide()
				if a.rig and is_instance_valid(a.rig.player): a.rig.player.active = false
				continue
			var can_attack: bool = flight.update(a, hero.position, dt, sanctuary and not placed)
			var distance: float = a.position.distance_to(hero.position)
			a.visible = _planar_distance(a.position,hero.position)<flight.VISIBILITY
			if a.rig and is_instance_valid(a.rig.player): a.rig.player.active = a.visible
			if not a.visible: continue
			a.cooldown -= dt
			if a.rig: a.rig.dragon_locomotion(flight.airborne, flight.motion_speed)
			var flap: Node3D = a.get_meta("wings") if a.has_meta("wings") else null
			if is_instance_valid(flap): flap.animate(Time.get_ticks_msec() * 0.001, 1.28 if flight.airborne else 0.2)
			_animate_roster(a, dt, flight.airborne or flight.motion_speed > 0.2)
			if can_attack and (not sanctuary or placed) and _dragon_mouth(a).distance_to(hero.position + Vector3.UP * 0.95) < 29.5:
				_boss_tick(a, dt, distance)
			else: a.set_meta("windup", -1.0)
			continue
		if (campaign.chill or sanctuary) and not placed:
			a.visible = false
			if a.rig and is_instance_valid(a.rig.player): a.rig.player.active = false
			continue
		var dist: float = a.position.distance_to(hero.position)
		var visibility_dist:float=_planar_distance(a.position,hero.position) if (survival_mode and a.has_meta("survival_id")) or _is_sky_actor(a) else dist
		if not placed and visibility_dist > (72.0 if _is_dragon(a) else 32.0):
			a.visible = false
			if a.rig and is_instance_valid(a.rig.player): a.rig.player.active = false
			continue
		a.visible = true
		_survival_nameplate(a)
		if a.rig and is_instance_valid(a.rig.player): a.rig.player.active = true
		a.cooldown -= dt
		var role: String = _role(a)
		var movement_origin:Vector3=a.position
		if survival_mode and a.has_meta("survival_id") and a.get_meta("survival_melee",true):
			_survival_melee_tick(a, dt)
			continue
		if role in ["archer", "bomber", "fire", "poison", "spell"] and a.kind not in BOSS_KINDS:
			if _roster_ranged_tick(a, dt, dist, role): continue
		if role == "rare":
			_roster_rare_tick(a, dt, dist)
			continue
		if role in ["fly", "fly_spell"] and a.kind not in BOSS_KINDS and a.kind not in ["witch", "warlock"]:
			_roster_flight_tick(a, dt, dist)
			continue
		if a.kind in ["fiend", "witch", "warlock", "vespera", "winged_knight", "dragon", "dragon_frost", "dragon_onyx", "dragon_emerald"]:
			a.position.y = a.base_y + sin(Time.get_ticks_msec() * 0.0017) * (0.22 if _is_dragon(a) else 0.5)
			if _is_dragon(a) and a.rig:
				a.rig.locomotion(0.0, 1.85, 5.5)
				var wing: Node3D = a.get_meta("wings") if a.has_meta("wings") else null
				if is_instance_valid(wing): wing.animate(Time.get_ticks_msec() * 0.001, 1.28)
			if a.kind in ["witch", "warlock", "winged_knight"]:
				var theta: float = Time.get_ticks_msec() * 0.00042 + float(a.get_meta("spawn_phase", 0.0))
				var radius: float = 4.7 if dist > 12.0 else 1.8
				var aerial: = Vector3(a.home.x + cos(theta) * radius, a.position.y, a.home.z + sin(theta) * radius)
				if _can_enemy_step(a, aerial): a.position = aerial
				var wings: Node3D = a.get_meta("wings") if a.has_meta("wings") else null
				if is_instance_valid(wings): wings.animate(Time.get_ticks_msec() * 0.001)
				a.anim(dt, false)
			_animate_roster(a, dt, true)
			a.rotation.y = atan2(a.position.x - hero.position.x, a.position.z - hero.position.z) if _is_dragon(a) else atan2(hero.position.x - a.position.x, hero.position.z - a.position.z)
			if a.visual:
				var blink: float = 1.0 - 0.95 * pow(maxf(0.0, sin(Time.get_ticks_msec() * 0.0007)), 40)
				for en in ["EyeLeft", "EyeRight"]:
					var eye = a.visual.find_child(en, true, false)
					if eye is Node3D: eye.scale.y = blink
			if a.kind in BOSS_KINDS:
				_boss_tick(a, dt, dist)
				continue
			if dist < 23 and a.cooldown < 0 and (not campaign.chill or placed):
				a.cooldown = 2.8
				var p: Vector3 = a.position
				launch(p, (hero.position + Vector3.UP * 1.1 - p), false, _atk(a, 20), "fire" if a.kind == "fiend" else "shadow_spell")
			continue
		var delta: Vector3 = hero.position - a.position
		delta.y = 0
		if a.kind in BOSS_KINDS:
			_boss_tick(a, dt, dist)
			if delta.length() > 0.1: a.rotation.y = atan2( - delta.x, - delta.z)
			var walk: bool = false
			if dist > 4.2 and dist < 22.0 and float(a.get_meta("windup", -1.0)) < 0.0 and a.poise <= 0 and (a.kind in ["regent", "marrow", "goblin_king"] or role in ["boss", "boss_slime", "boss_beast", "final_boss"]):
				var proposed: Vector3 = a.position + delta.normalized() * dt * _speed(a, 1.65) * (1.2 if int(a.get_meta("boss_phase", 1)) >= 2 else 1.0)
				if proposed.distance_to(a.home) < 18.0 and _can_enemy_step(a, proposed):
					var ray: = PhysicsRayQueryParameters3D.create(a.position + Vector3.UP * 0.75, proposed + Vector3.UP * 0.75, 1)
					if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
						a.position = proposed
						a.position.y = _floor(a.position)
						walk = true
			a.anim(dt,walk,1.0,false,_planar_distance(movement_origin,a.position)/maxf(.001,dt))
			_animate_roster(a, dt, walk)
			continue
		var moving: = false
		if a.get_meta("wild_patrol", false) and dist > 10.0 and a.poise <= 0.0:
			var t: = Time.get_ticks_msec() * 0.00032 + float(a.get_meta("spawn_phase", 0.0))
			var goal: Vector3 = a.home + Vector3(cos(t) * 4.0, 0, sin(t) * 4.0)
			var walk: = goal - a.position;walk.y = 0.0
			if walk.length() > 0.3:
				var proposed: Vector3 = a.position + walk.normalized() * dt * 0.95
				if _can_enemy_step(a, proposed):
					var ray: = PhysicsRayQueryParameters3D.create(a.position + Vector3.UP * 0.6, proposed + Vector3.UP * 0.6, 1)
					if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
						a.position = proposed;a.position.y = _floor(a.position);a.rotation.y = atan2( - walk.x, - walk.z);moving = true
			a.anim(dt,moving,1.0,false,_planar_distance(movement_origin,a.position)/maxf(.001,dt))
			_animate_roster(a, dt, moving)
			continue
		if a.kind in ["shaman","necromancer","marrow"] and (dist<15. or a.get_meta("enemy_cast_active",false)):
			if _roster_ranged_tick(a,dt,dist,"spell"):continue
		var melee_reach: float = 2.8 if a.kind == "troll" or role in ["heavy", "spear", "charge"] else 2.45 if a.kind in ["iron_guardian", "fiendling"] else 2.15
		if _enemy_melee_tick(a,dt,dist,melee_reach,role):
			_animate_roster(a,dt,false)
			continue
		# Spaced guided scouts commit to the nearest traveller instead
		# of chasing from the entire forest. All other enemies retain
		# the original pursuit range and patrol route.
		var guided_scout:bool=a.get_meta("guided_scout_route",false)
		var guided_warrior:bool=a.get_meta("guided_warrior_route",false)
		var pursuit_range:float=4.7 if guided_scout else (6.0 if guided_warrior else 12.0)
		if dist < pursuit_range and dist > melee_reach - 0.45 and a.poise <= 0 and (not _safe(hero.position) or placed):
			var direction:Vector3=delta.normalized()
			var stride:float=dt*_speed(a,2.0 if a.kind=="fiendling" else (.92 if a.kind=="troll" else 1.3))
			for turn in [0.,.55,-.55]:
				var step_dir:Vector3=direction.rotated(Vector3.UP,turn)
				var proposed:Vector3=a.position+step_dir*stride
				if proposed.distance_to(a.home)<(3.8 if guided_scout else (4.8 if guided_warrior else 18.0)) and _can_enemy_step(a,proposed) and _crowd_step_open(a,proposed):
					var ray:=PhysicsRayQueryParameters3D.create(a.position+Vector3.UP*.65,proposed+Vector3.UP*.65,1)
					if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
						a.position=proposed;a.position.y=_floor(a.position);moving=true
						a.rotation.y=lerp_angle(a.rotation.y,atan2(-step_dir.x,-step_dir.z),1.-exp(-dt*9.))
						break
			if not moving:a.rotation.y=lerp_angle(a.rotation.y,atan2(-direction.x,-direction.z),1.-exp(-dt*7.))
		if not moving and dist > 5.0 and dist < 30.0 and a.kind in ["scout", "warrior", "undead", "elite", "zombie", "skeleton", "troll", "iron_guardian", "fiendling"]:
			var angle: float = Time.get_ticks_msec() * 0.00024 + a.home.x * 0.31
			var patrol: Vector3 = a.home + Vector3(cos(angle) * (.55 if guided_scout else (.75 if guided_warrior else 2.15)), 0, sin(angle) * (.65 if guided_scout else (.85 if guided_warrior else 1.72)))
			var dpat: Vector3 = patrol - a.position
			dpat.y = 0
			if dpat.length() > 0.25:
				var proposed: Vector3 = a.position + dpat.normalized() * dt * 0.58
				if _can_enemy_step(a, proposed):
					a.position = proposed
					a.position.y = _floor(a.position)
					a.rotation.y = atan2( - dpat.x, - dpat.z)
					moving = true

		a.anim(dt,moving,1.0,false,_planar_distance(movement_origin,a.position)/maxf(.001,dt))
		_animate_roster(a, dt, moving)

	ai_source = null
	_update_dragon_breaths(dt)
	for shot in shots:
		var n: Node3D = shot.node
		if not shot.friendly and ((campaign.chill and not shot.get("creator_shot",false)) or (int(shot.get("attacker_id", 0)) != 0 and not active_ai.has(int(shot.attacker_id)))):
			shot.life = 0.0;n.queue_free();continue
		var previous:Vector3=n.position
		var next:Vector3=previous+shot.velocity*dt
		var blocked:=false
		if shot.kind in ["arrow","magic","shadow_spell","fire","poison","slime_bolt","bolt","bomb"] and previous.distance_squared_to(next)>.000001:
			var ray:=PhysicsRayQueryParameters3D.create(previous,next,1)
			var player_collider:Node3D=get_parent().get_node_or_null("RiderAndWarhorsePhysics")
			if shot.friendly and is_instance_valid(player_collider):ray.exclude=[player_collider.get_rid()]
			var result:Dictionary=get_world_3d().direct_space_state.intersect_ray(ray)
			if not result.is_empty() and is_instance_valid(result.get("collider")):
				next=result.position
				blocked=result.collider.name!="RiderAndWarhorsePhysics"
		n.position=next
		shot.life -= dt
		if blocked:
			flash(next,Color(.76,.80,.93,.45),.11)
			shot.life=0.;n.queue_free();continue
		if shot.kind in ["magic","shadow_spell","fire"]:
			shot.trail_cd=float(shot.get("trail_cd",0.))-dt
			if shot.trail_cd<=0.:
				shot.trail_cd=.075
				var trail_color:Color=Color(.37,.70,1.,.38) if shot.kind=="magic" else (Color(.60,.25,1.,.35) if shot.kind=="shadow_spell" else Color(1.,.45,.18,.35))
				flash(n.position-shot.velocity.normalized()*.16,trail_color,.080)
		if shot.friendly:
			for a in enemies:
				if not is_active_enemy(a): continue
				var p: Vector3 = _nearest_dragon_point(a, n.position) if _is_dragon(a) else a.position + Vector3.UP * (0.0 if a.kind in ["fiend", "witch", "warlock", "vespera", "winged_knight"] else 1.0)
				if n.position.distance_to(p) < (2.6 if shot.kind == "golden_slash" or _is_dragon(a) else 1.45):
					var hp_before:float=a.health
					damage_enemy(a, shot.damage)
					if shot.kind=="reflected" and a.health<hp_before:reflected_total_contacts+=1
					var source:Node3D=shot.get("friendly_source",null)
					if is_instance_valid(source) and a.health<hp_before and _is_dragon(a):source.set_meta("party_dragon_hits",int(source.get_meta("party_dragon_hits",0))+1)
					shot.life = 0.0
					break
		elif (campaign.chill or _safe(n.position)) and not shot.get("creator_shot",false):
			shot.life = 0.0
		elif n.position.distance_to(hero.position + Vector3.UP * 1.0) < (2.15 if shot.kind == "bomb" else 1.1):
			if shot.kind == "bomb": flash(n.position, Color(1, 0.45, 0.1), 0.7);sound.cue("thunder", n.position, -6)
			hurt(shot.damage,str(shot.kind),hero.position-shot.velocity.normalized()*3.)
			shot.life = 0.0
		if n.position.y < _floor(n.position) - 0.15: shot.life = 0.0
		if shot.life <= 0:
			if shot.kind == "reflected" or shot.kind == "cannon":
				for a in enemies:
					if is_active_enemy(a) and a.position.distance_to(n.position) < 2.8:
						var hp_before:float=a.health
						damage_enemy(a,22)
						if shot.kind=="reflected" and a.health<hp_before:reflected_total_contacts+=1
			flash(n.position, Color(1, 0.32, 0.06), 0.3)
			sound.cue("cannon", n.position, -14.0)
			n.queue_free()
	shots = shots.filter( func(s): return s.life > 0.0)
	_tick_transient_fx(dt)

func _tick_transient_fx(dt:float)->void:
	for fx in effects:
		fx.time-=dt
		if fx.get("guided_rune",false):
			preload("res://combat/story_rune_fx_v110.gd").animate(fx.node,fx.time)
			if fx.time<=0.:fx.node.queue_free()
		elif fx.get("glow",false):
			var f:float=clampf(fx.time/.18,0.,1.)
			var c:Color=fx.color;c.a*=pow(f,1.5)*.63
			fx.node.material_override.albedo_color=c
			fx.node.scale=Vector3.ONE*maxf(float(fx.size)*1.65*(1.+(1.-f)*.28),.035)
			if fx.time<=0.:fx.node.hide()
		else:
			fx.node.scale=Vector3.ONE*(1.+(.22-fx.time)*3.)
			if fx.time<=0.:fx.node.queue_free()
	effects=effects.filter(func(f):return f.time>0.)



func _boss_tick(a: Node3D, dt: float, dist: float) -> void :
	if ((campaign.chill or _safe(hero.position)) and not a.get_meta("creator_actor",false)) or dist > (39.0 if _is_dragon(a) else 24.0): return
	var phase: int = a.get_meta("boss_phase", 1)
	var role: String = _role(a)
	var power: float = _atk(a, 22.0)
	var windup: float = a.get_meta("windup", -1.0)
	if windup < 0.0:
		if a.cooldown > 0.0: return
		a.set_meta("windup", (0.9 if phase == 1 else 0.63) if _is_dragon(a) else (0.72 if phase == 1 else 0.46 if phase == 2 else 0.32))
		a.trigger_anim("attack" if _is_dragon(a) else ("spell" if a.kind not in ["regent", "goblin_king"] else "heavy"))
		if _is_dragon(a) and a.rig and a.rig.authored_dragon_flight and phase>1:a.rig.player.speed_scale=.9/.63
		flash(_dragon_mouth(a) if _is_dragon(a) else a.position + Vector3.UP * 1.3, Color(0.95, 0.3, 0.08) if a.kind == "dragon" else Color(0.32, 0.65, 1.0) if a.kind == "dragon_frost" else Color(0.68, 0.23, 0.86), 0.42 if _is_dragon(a) else 0.21)
		return
	windup -= dt
	a.set_meta("windup", maxf(windup, 0.0))
	if windup > 0.0: return
	a.set_meta("windup", -1.0)
	a.cooldown = 2.8 if phase == 1 else (1.72 if phase == 2 else 1.25)
	var pattern: int = int(a.get_meta("pattern", 0)) + 1
	a.set_meta("pattern", pattern)
	var air: bool = a.kind in ["fiend", "vespera", "dragon", "dragon_frost", "dragon_onyx"]
	var p: Vector3 = _dragon_mouth(a) if _is_dragon(a) else a.position + Vector3.UP * (0.1 if air else 1.3)
	var d: Vector3 = (hero.position + Vector3.UP * 0.95 - p).normalized()
	var col: = Color(0.92, 0.24, 0.06) if a.kind in ["fiend", "dragon"] else Color(0.68, 0.86, 1.0) if a.kind == "dragon_frost" else Color(0.5, 0.11, 0.85)
	var kind: String = "fire" if a.kind in ["fiend", "dragon", "demon_king", "demon_general_ignis"] else ("poison" if role == "boss_beast" else "slime_bolt" if role == "boss_slime" else "shadow_spell")
	if _is_dragon(a):
		a.set_meta("breath_pass", 1.35)
		_emit_dragon_breath(a)
		return
	elif (a.kind in ["regent", "marrow", "goblin_king", "demon_king", "demon_general_ignis"] or role in ["boss", "boss_slime", "boss_beast", "final_boss"]) and dist < 4.0 and pattern % 2 == 1:
		a.trigger_anim("heavy")
		hurt(power * (1.2 if phase >= 2 else 1.0))
		sound.cue("sword", p)
	elif phase >= 2 and pattern % 3 == 0 and not air:
		for i in range(8):
			var angle: float = TAU * i / 8.0
			launch(p, Vector3(cos(angle), - 0.06, sin(angle)), false, power * 0.72, kind)
		sound.cue("thunder", p, -9)
	elif phase == 2:
		for angle in [ - 0.23, 0.0, 0.23]:
			launch(p, d.rotated(Vector3.UP, angle), false, 18, kind)
	else:
		launch(p, d, false, 22, kind)
	flash(p, col, 0.27)
	sound.cue("spell", p, -6)

func _damage_number(p: Vector3, value: float) -> void :
	var l: = Label3D.new()
	l.text = str(roundi(value))
	l.font_size = 28
	l.outline_size = 4
	l.pixel_size = .00135
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size=true
	l.modulate = Color(.98,.83,.58)
	add_child(l)
	l.position = p
	damage_labels.append({"node":l,"life":.48})

func update_resources(dt: float) -> void :
	stamina_delay=maxf(0.,stamina_delay-dt)
	guard_break_time=maxf(0.,guard_break_time-dt)
	player_stagger=maxf(0.,player_stagger-dt)
	if dodge_remaining>0.:
		dodge_remaining=maxf(0.,dodge_remaining-dt);dodge_elapsed+=dt
		if dodge_remaining<=0. and not roll_queue.is_empty():
			var next:=roll_queue;roll_queue=""
			if hero.rig:hero.rig.release_action()
			cool=0.;strike(next)
	if creator_allowed:stamina=100.
	elif stamina_delay<=0. and dodge_remaining<=0.:
		var rate:float=9.0 if guard else (19. if curse_time>0. else 32.)
		stamina=minf(100.,stamina+rate*dt)
	if guard_input and not guard and melee_elapsed<0. and dodge_remaining<=0. and guard_break_time<=0.:set_guard_input(true)
	mana = minf(max_mana, mana + 18.0 * dt)
	recovery_delay = maxf(0.0, recovery_delay - dt)
	if health > 0.0 and recovery_delay <= 0.0 and not survival_mode:
		health = minf(max_health, health + (11.0 if _safe(hero.position) else 6.0) * dt)
	if flasks < FIELD_FLASKS:
		flask_recharge += dt
		if flask_recharge >= FLASK_RECHARGE:
			flasks += 1;flask_recharge = 0.0
	else: flask_recharge = 0.0

func heal_flask() -> bool:
	if flasks <= 0 or health <= 0.0 or health >= max_health: return false
	flasks -= 1
	health = minf(max_health, health + maxf(45.0, max_health * 0.48))
	flash(hero.position + Vector3.UP * 0.8, Color(0.28, 1, 0.43), 0.45)
	_ring(hero.position, Color(0.28, 1, 0.43))
	sound.cue("heal", hero.position, -8)
	feedback = "HEALED";feedback_time = 1.5
	return true

func _power_fx(kind: String, pos: Vector3, facing: Vector3) -> void :
	if kind=="swordsman" and _guided_golden_sweep():
		var sweep:=GoldenSweep.new();add_child(sweep);sweep.configure(pos,facing)
		return
	var fx: = PowerFX.new();add_child(fx);fx.configure(kind, pos, facing, realm)

func skill(index: int) -> bool:
	if index < 0 or index > 2 or not skills_unlocked or skill_cd[index] > 0: return false
	var costs: = [22.0, 25.0, 32.0]
	if mana < costs[index]: return false
	mana -= costs[index]
	skill_cd[index] = SKILL_MAX[index]
	var pos: Vector3 = hero.position + Vector3.UP * 0.9
	var facing: Vector3 = - hero.transform.basis.z
	hero.trigger_anim("spell")
	sound.cue("spell", pos)
	match index:
		0:

			for a in [-0.34, 0.0, 0.34]:
				launch(pos + facing * 0.8, facing.rotated(Vector3.UP, a), true, 46, "slash")
			arc_timer = 0.55
		1:
			invulnerability = 0.75
			hitstop = 0.05
			flash(pos, Color(0.27, 0.12, 0.6), 0.24)
		2:
			for enemy in enemies:
				if enemy.dead: continue
				var delta: Vector3 = enemy.position - hero.position
				if delta.length() < 5.0 and not campaign.chill:
					damage_enemy(enemy, 58)
					var drive: Vector3 = enemy.position + delta.normalized() * 1.8
					if realm.legal_position(drive): enemy.position = drive
			if campaign.story.guided_start and not campaign.chill and not survival_mode:
				var rune:=preload("res://combat/story_rune_fx_v110.gd").spawn(self,hero.position+Vector3.UP*.075,realm)
				effects.append({"node":rune,"time":.48,"size":1.0,"guided_rune":true})
			else:_ring(pos - Vector3.UP * 0.68, Color(0.15, 1, 0.55))
			hitstop = 0.05
	return true

func _ring(pos: Vector3, col: Color) -> void :
	var m: = MeshInstance3D.new()
	var g: = TorusMesh.new()
	g.inner_radius = 0.8
	g.outer_radius = 1.0
	g.rings = 24
	g.ring_segments = 6
	m.mesh = g
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = col
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = col
	m.material_override = mat
	add_child(m)
	m.position = pos
	effects.append({"node": m, "time": 0.22, "size": 1})

static func level_for_experience(xp: int) -> int:
	var lv: = 1
	var cost: = 90
	while xp >= cost:
		xp -= cost
		lv += 1
		cost += 40
	return lv

func party_capacity() -> int:
	return 4 if creator_allowed else clampi(int(player_level / 2), 0, 4)

func setup_lairs() -> void :
	if not is_instance_valid(lairs): return
	for i in range(lairs.goblins.size()):
		spawn_roster("goblin_wolf_rider" if i % 2 == 0 else "armored_hobgoblin", lairs.goblins[i])
	spawn_roster("giant_goblin_chief", lairs.goblin_king_point)
	# The normal Player exports the original authored roster, not the
	# obsolete Creator-era low-poly hydra/onyx fallback files. Test the
	# actual current asset for all three lairs or they can silently vanish.
	var dragon_ids:Array[String]=["ember_dragon_fire_dragon","frost_wyvern_ice_dragon","black_onyx_dragon"]
	for i in mini(dragon_ids.size(),lairs.dragon_points.size()):
		var record:Dictionary=Roster.get_record(dragon_ids[i])
		if record.get("authored",false) and ResourceLoader.exists(str(record.model)):
			spawn_roster(dragon_ids[i],lairs.dragon_points[i])
		else:push_error("Missing required authored dragon "+dragon_ids[i])
	for actor in enemies:
		if not _is_dragon(actor): continue
		var idx: int = {"dragon": 0, "dragon_frost": 2, "dragon_emerald": 4, "dragon_onyx": 3}[actor.kind]
		if idx >= lairs.entrances.size(): continue
		var flight: = DragonFlight.new()
		flight.setup(realm, actor, lairs.entrances[idx], float(idx) * 1.4, Callable(self, "_safe"))
		actor.set_meta("flight", flight)
	faction_war = FactionWar.new();add_child(faction_war);faction_war.setup(realm)

	if is_instance_valid(arenas):
		for p in arenas.caster_spawn_points():
			spawn_roster("coven_witch" if int(absf(p.x)) % 2 == 0 else "dark_warlock", p)


func setup_wilderness() -> void :
	if not realm.has_method("wilderness_camps"): return
	wild_camps = realm.wilderness_camps()


	var regions: Array = [["water_slime", "forest_slime", "goblin_scout"], ["shadow_dire_wolf", "forest_boar", "goblin_archer"], ["armored_hobgoblin", "goblin_shaman", "forest_boar"], ["giant_slime_king", "forest_slime", "goblin_wolf_rider"], ["golden_slime", "shadow_dire_wolf", "forest_slime"], ["water_slime", "poison_slime", "swamp_troll"], ["poison_slime", "crypt_zombie", "swamp_troll"], ["skeleton_crossbowman", "cursed_wraith_banshee", "bone_knight"], ["necromancer", "risen_skeleton_warrior", "bone_knight"], ["water_slime", "poison_slime", "crypt_zombie"], ["fire_magma_slime", "giant_cave_spider", "rock_golem"], ["giant_cave_spider", "fire_magma_slime", "rock_golem"], ["rock_golem", "eclipse_gargoyle", "shadow_dire_wolf"], ["bone_knight", "cursed_wraith_banshee", "crypt_zombie"], ["rock_golem", "eclipse_gargoyle", "giant_cave_spider"], ["forest_slime", "shadow_dire_wolf", "goblin_scout"], ["goblin_wolf_rider", "goblin_shaman", "forest_boar"], ["rock_golem", "eclipse_gargoyle", "shadow_dire_wolf"], ["necromancer", "cursed_wraith_banshee", "skeleton_crossbowman"], ["giant_slime_king", "forest_boar", "forest_slime"]]
	for i in range(mini(wild_camps.size(), regions.size())):
		wild_camps[i]["roster"] = regions[i]
	for entry in [{"z": 75.0, "x": 8.0, "roster": ["water_slime", "forest_slime", "goblin_scout"]}, 
		{"z": -83.0, "x": 7.0, "roster": ["forest_slime", "shadow_dire_wolf", "goblin_archer"]}, 
		{"z": -100.0, "x": -8.0, "roster": ["goblin_wolf_rider", "goblin_shaman", "shadow_dire_wolf"]}, 
		{"z": 120.0, "x": 13.0, "roster": ["rock_golem", "forest_slime", "goblin_archer"]}]:
		var z: float = entry.z
		var p: = Vector3(realm.path_x(z) + float(entry.x), 0, z);p.y = realm.height_at(p.x, p.z)
		wild_camps.append({"name": "Roadside mixed patrol", "position": p, "route": 0, "tier": 2, "roster": entry.roster})

	var shore: = Vector3(-23.5, realm.height_at(-23.5, 113.0), 113.0)
	wild_camps.append({"name": "Moon Lake shore", "position": shore, "route": 0, "tier": 1, "roster": ["water_slime", "forest_slime", "shadow_dire_wolf"]})


	if is_instance_valid(villages):
		for pin in villages.map_pins():
			var center: = Vector3(float(pin.x) + 83.0, 0, float(pin.z));center.y = realm.height_at(center.x, center.z)
			if not _safe(center): wild_camps.append({"name": "Outer graveyard", "position": center, "route": 3, "tier": 3, "roster": ["risen_skeleton_warrior", "skeleton_crossbowman", "cursed_wraith_banshee"]})

func wilderness_roster(c: Dictionary) -> Array:
	return c.get("roster", ["forest_slime", "goblin_scout", "shadow_dire_wolf"])

func _wild_spawn_point(center: Vector3, j: int) -> Vector3:
	for radius in [3.5, 5.5, 7.0]:
		for turn in range(6):
			var a: float = j * TAU / 3.0 + turn * TAU / 6.0
			var p: = center + Vector3(cos(a) * radius, 0, sin(a) * radius)
			p.y = realm.height_at(p.x, p.z)
			if not realm.legal_position(p) or _safe(p): continue
			if absf(_floor(p + Vector3.RIGHT * 0.5) - _floor(p - Vector3.RIGHT * 0.5)) > 1.0: continue
			return p
	return Vector3.INF

func _sync_wilderness(defer_spawns:bool=false) -> void :
	if wild_camps.is_empty() or campaign.chill or survival_mode or demon_active: return
	var nearby: Array[Dictionary] = []
	for i in range(wild_camps.size()):
		var c: Dictionary = wild_camps[i]
		var p: Vector3 = c.position
		var distance: float = hero.position.distance_to(p)
		if distance > 95.0 and wild_active.has(i):
			for e in wild_active[i]:
				if is_instance_valid(e): enemies.erase(e);e.queue_free()
			wild_active.erase(i)
			_cancel_wild_queue(i)
		elif distance < 68.0 and not wild_active.has(i): nearby.append({"index": i, "distance": distance})
	nearby.sort_custom( func(a, b): return a.distance < b.distance)

	for info in nearby:
		if wild_active.size() >= 2:
			var farthest: = -1
			var far_distance: = 0.0
			for active_index in wild_active:
				var active_distance: float = hero.position.distance_to(wild_camps[int(active_index)].position)
				if active_distance > far_distance: far_distance = active_distance;farthest = int(active_index)


			if farthest < 0 or far_distance < 40.0 or float(info.distance) + 12.0 >= far_distance: break
			for e in wild_active[farthest]:
				if is_instance_valid(e): enemies.erase(e);e.queue_free()
			wild_active.erase(farthest)
			_cancel_wild_queue(farthest)
		var i: int = info.index
		var c: Dictionary = wild_camps[i]
		var p: Vector3 = c.position
		wild_active[i]=[]
		var roster:Array=wilderness_roster(c)
		for j in range(roster.size()):
			var entry:Dictionary={"camp":i,"slot":j,"id":str(roster[j])}
			if defer_spawns:wild_spawn_queue.append(entry)
			else:_spawn_wild_member(entry)

func _cancel_wild_queue(camp:int)->void:
	wild_spawn_queue=wild_spawn_queue.filter(func(entry):return int(entry.camp)!=camp)

func _spawn_wild_member(entry:Dictionary)->void:
	var i:int=entry.camp
	if not wild_active.has(i):return
	var j:int=entry.slot;var id:String=entry.id
	if id in ["golden_slime","giant_slime_king"] and campaign.roster_defeats.has(id):return
	var pt:=_wild_spawn_point(wild_camps[i].position,j)
	if not pt.is_finite():return
	var actor:=spawn_roster(id,pt)
	if not is_instance_valid(actor):return
	actor.set_meta("wild_patrol",true);actor.set_meta("spawn_phase",float(i)*1.7+float(j)*2.1)
	wild_active[i].append(actor)
	ai_selection_dirty=true

func _tick_wild_spawn()->void:
	if campaign.chill or survival_mode or demon_active:return
	# One real monster instantiation per physics tick, rather than an entire
	# camp simultaneously. A full three-monster camp is ready within 50 ms.
	while not wild_spawn_queue.is_empty():
		var entry:Dictionary=wild_spawn_queue.pop_front()
		var camp:int=entry.camp
		if not wild_active.has(camp) or hero.position.distance_squared_to(wild_camps[camp].position)>95.0*95.0:continue
		_spawn_wild_member(entry)
		return


func ultimate(class_name_: String, target: Vector3) -> bool:
	if ((campaign.chill or _safe(hero.position)) and not creator_combat_near()) or ultimate_cd > 0.0 or mana < ULTIMATE_COST or health <= 0.0: return false
	mana -= ULTIMATE_COST
	ultimate_cd = ULTIMATE_COOLDOWN
	hitstop = 0.05
	sound.cue("spell", hero.position, -3)
	var facing: Vector3 = - hero.transform.basis.z
	var origin: Vector3 = hero.position
	match class_name_:
		"swordsman":
			hero.sword_sheathed = false;hero.attack = 1.0;hero.trigger_anim("heavy")
			_power_fx("swordsman", origin, facing)
			for angle in [ - 0.45, - 0.23, 0.0, 0.23, 0.45]:
				launch(origin + Vector3.UP * 1.1 + facing * 1.2, facing.rotated(Vector3.UP, angle), true, 105, "golden_slash")
			arc_timer = 0.0 if _guided_golden_sweep() else 0.65
			if not _guided_golden_sweep():_ring(origin, Color(1.0, 0.76, 0.16))
		"mage":
			hero.trigger_anim("spell")
			_power_fx("mage", target, facing)
			flash(target + Vector3.UP * 1.2, Color(0.87, 0.18, 1.0), 0.8)
			_ring(target, Color(0.92, 0.24, 0.87))
			_ultimate_area(target, 7.0, 145.0)
		"elf":
			hero.trigger_anim("ranged")
			_power_fx("elf", target, facing)
			_ring(target, Color(0.38, 1.0, 0.55))
			for i in range(24):
				var a: = float(i) * TAU / 24
				var offset: = Vector3(cos(a), 0, sin(a)) * (1.0 + float(i % 4) * 1.3)
				var arrow_pos: Vector3 = target + offset + Vector3.UP * (8.0 + float(i % 3) * 1.8)
				launch(arrow_pos, Vector3.DOWN, true, 38.0, "arrow_rain")
		"dwarf":
			hero.trigger_anim("jump")
			dwarf_slam_wait = 0.72
		_:
			hero.trigger_anim("heavy")
			_power_fx("monster", origin, facing)
			_ring(origin, Color(0.26, 0.82, 1.0))
			flash(origin + Vector3.UP * 0.8, Color(0.2, 0.32, 0.96), 1.6)
			_ultimate_area(origin, 5.5, 125.0)
	return true

func _ultimate_area(pos: Vector3, radius: float, damage: float) -> void :
	for enemy in enemies:
		if is_active_enemy(enemy) and enemy.position.distance_to(pos) < radius and not _safe(enemy.position): damage_enemy(enemy, damage)




func _survival_flat_delta(a: Vector3, b: Vector3) -> Vector3:
	return Vector3(a.x - b.x, 0.0, a.z - b.z)

func _survival_direction(a: Node3D, d: Vector3) -> Vector3:
	if d.length_squared() > 0.0001: return d.normalized()
	var angle: = float(a.get_instance_id() % 360) * PI / 180.0
	return Vector3(cos(angle), 0, sin(angle))

func _survival_separate(a: Node3D, wish: Vector3) -> Vector3:
	var p: = wish
	for n in range(3):
		for other in enemies:
			if other == a or not is_active_enemy(other) or not other.has_meta("survival_id") or absf(other.position.y - p.y) > 1.6: continue
			var d: = _survival_flat_delta(p, other.position)
			var len: = d.length()
			if len < SURVIVAL_CROWD_CLEARANCE: p += _survival_direction(a, d) * (SURVIVAL_CROWD_CLEARANCE - len) * 0.74
		var d: = _survival_flat_delta(p, hero.position)
		if d.length() < SURVIVAL_PLAYER_CLEARANCE and absf(p.y - hero.position.y) < 1.9:
			var away: = _survival_direction(a, d)
			p.x = hero.position.x + away.x * SURVIVAL_PLAYER_CLEARANCE
			p.z = hero.position.z + away.z * SURVIVAL_PLAYER_CLEARANCE

	var cam: = get_viewport().get_camera_3d()
	if is_instance_valid(cam) and _survival_flat_delta(cam.global_position, hero.position).length() > 1.0 and absf(cam.global_position.y - (p.y + 1.0)) < 1.05:
		var d: = _survival_flat_delta(p, cam.global_position)
		if d.length() < 0.68:
			var away: = _survival_direction(a, d)
			p.x = cam.global_position.x + away.x * 0.68
			p.z = cam.global_position.z + away.z * 0.68
	return p

func _survival_step_open(a: Node3D, p: Vector3) -> bool:
	if not _can_enemy_step(a, p): return false
	if _survival_flat_delta(p, a.position).length() < 0.001: return true
	var ray: = PhysicsRayQueryParameters3D.create(a.position + Vector3.UP * 0.75, p + Vector3.UP * 0.75, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _ground_body_radius(a:Node3D)->float:
	return clampf(float(a.get_meta("visual_height",2.0))*.24,.34,1.12)

func _long_ground_beast(a:Node3D)->bool:
	return str(a.get_meta("roster_id","")) in ["shadow_dire_wolf","hellhound"]

func _resolve_long_beast_step(a:Node3D,old:Vector3,proposed:Vector3)->Vector3:
	# Use the actual oriented 3D mesh envelope for the long torso, not a
	# narrow height-derived sphere. Inflated by the player's capsule radius.
	var box:AABB=_camera_actor_envelope(a)
	var inv:=a.global_transform.affine_inverse()
	var scale:=a.global_basis.get_scale()
	var center:=Vector2(box.get_center().x,box.get_center().z)
	var radii:=Vector2(box.size.x*.5+.25/maxf(.01,scale.x),box.size.z*.5+.25/maxf(.01,scale.z))
	var lold:Vector3=inv*old;var lnew:Vector3=inv*proposed
	var was:Vector2=(Vector2(lold.x,lold.z)-center)/radii
	var next:Vector2=(Vector2(lnew.x,lnew.z)-center)/radii
	var before:float=was.length();var after:float=next.length()
	if after>=1. or after>=before-.0001:return proposed
	var direction:Vector2=next.normalized() if after>.001 and next.dot(was)>0. else was.normalized()
	if direction.is_zero_approx():return old
	var clipped:Vector2=center+direction*radii*minf(1.,before)
	var corrected:Vector3=a.global_transform*Vector3(clipped.x,lnew.y,clipped.y)
	return Vector3(corrected.x,proposed.y,corrected.z)

func resolve_player_enemy_step(old:Vector3,proposed:Vector3)->Vector3:
	# Soft primitive collision for ordinary ground opponents (actual terrain
	# remains CharacterBody physics). Do not push actors through walls, and
	# permit retreat when a spawned/falling opponent overlaps the player.
	if creator_allowed:return proposed
	var result:=proposed
	for id in active_ai:
		var a:=instance_from_id(int(id)) as Node3D
		if not is_active_enemy(a) or _is_sky_actor(a) or absf(a.position.y-old.y)>1.45:continue
		if _long_ground_beast(a):
			result=_resolve_long_beast_step(a,old,result)
			continue
		var radius:float=_ground_body_radius(a)+.25
		var was:=Vector2(old.x-a.position.x,old.z-a.position.z)
		var next:=Vector2(result.x-a.position.x,result.z-a.position.z)
		var before:float=was.length();var after:float=next.length()
		if after<radius and after<before-.0001:
			var direction:Vector2=next.normalized() if after>.001 and next.dot(was)>0. else was.normalized()
			# Retain tangent sliding, but never force player outward farther
			# than its intended motion when already overlapping.
			var limit:float=minf(radius,before)
			result.x=a.position.x+direction.x*limit;result.z=a.position.z+direction.y*limit
	return result

func _camera_actor_envelope(a:Node3D)->AABB:
	# Cache a conservative actor-local visible mesh envelope once per actor.
	# Tall skeletons and long quadrupeds must not use the same height-only
	# sphere: a wolf's flank can fill the camera even with its origin clear.
	if a.has_meta("camera_body_envelope_v23"):return a.get_meta("camera_body_envelope_v23")
	var h:float=clampf(float(a.get_meta("visual_height",2.0)),.7,4.6)
	var box:=AABB(Vector3(-h*.34,0,-h*.34),Vector3(h*.68,h,h*.68))
	var id:String=str(a.get_meta("roster_id",""))
	if id in ["shadow_dire_wolf","forest_boar","hellhound","cerberus","giant_cave_spider"] and is_instance_valid(a.visual):
		var first:=true
		var bounds:=AABB()
		for mi in a.visual.find_children("*","MeshInstance3D",true,false):
			if mi.mesh==null:continue
			var local:Transform3D=a.global_transform.affine_inverse()*mi.global_transform
			var part:AABB=local*mi.mesh.get_aabb()
			if first:bounds=part;first=false
			else:bounds=bounds.merge(part)
		if not first and bounds.size.is_finite() and bounds.size.length()>.4:
			# Huge animated tails/spines shouldn't erase camera freedom: use
			# the actual conservative body volume, capped relative to height.
			var center:Vector3=bounds.get_center()
			var ext:Vector3=bounds.size.clamp(Vector3(h*.65,h*.65,h*.85),Vector3(h*2.0,h*1.65,h*2.7))
			box=AABB(center-ext*.5,ext)
	a.set_meta("camera_body_envelope_v23",box)
	return box

func camera_enemy_clearance(origin:Vector3,desired:Vector3)->float:
	# Solve an oriented inflated mesh ellipsoid, rather than just center
	# distance. Retain exact active-actor bound and ignore far/flying dragons.
	var motion:=desired-origin;var distance:=motion.length()
	if distance<.01:return distance
	var allowed:=distance
	for id in active_ai:
		var a:=instance_from_id(int(id)) as Node3D
		if not is_active_enemy(a) or not a.visible or _is_dragon(a):continue
		if a.position.distance_squared_to(origin)>pow(distance+5.0,2):continue
		var box:=_camera_actor_envelope(a)
		var inverse:=a.global_transform.affine_inverse()
		var radii:Vector3=box.size*.5+Vector3(.25,.18,.25)
		var start:Vector3=(inverse*origin-box.get_center())/radii
		var ray:Vector3=(inverse.basis*motion)/radii
		var aa:float=ray.dot(ray)
		if aa<.000001:continue
		var bb:float=start.dot(ray);var cc:float=start.dot(start)-1.0
		# If the shoulder begins inside the envelope, allow the camera to
		# escape away from the actor; don't collapse when merely facing it.
		if cc<=0.0:
			if bb<0.0:allowed=minf(allowed,.08)
			continue
		if bb>=0.0:continue
		var discriminant:float=bb*bb-aa*cc
		if discriminant<0.0:continue
		var enter:float=(-bb-sqrt(discriminant))/aa
		if enter>=0.0 and enter<=1.0:allowed=minf(allowed,maxf(.08,enter*distance-.13))
	return allowed

func _crowd_step_open(a:Node3D,p:Vector3)->bool:
	for id in active_ai:
		var other:=instance_from_id(int(id)) as Node3D
		if other==a or not is_active_enemy(other) or _is_sky_actor(other) or absf(other.position.y-p.y)>1.3:continue
		var clearance:float=(_ground_body_radius(a)+_ground_body_radius(other))*.70
		var after:float=_planar_distance(p,other.position)
		if after<clearance and after+0.002<_planar_distance(a.position,other.position):return false
	return true

func _enemy_pressure()->int:
	var count:=0
	for id in active_ai:
		var other:=instance_from_id(int(id)) as Node3D
		if is_active_enemy(other) and other.get_meta("enemy_melee_active",false):count+=1
	return count

func _enemy_melee_tick(a:Node3D,dt:float,dist:float,reach:float,role:String)->bool:
	var placed:bool=a.get_meta("creator_actor",false)
	var heavy:bool=a.kind in ["troll","iron_guardian"] or role in ["heavy","charge","spear"]
	var duration:float=1.13 if heavy else (.92 if a.kind=="zombie" else .80)
	var impact:float=.56 if heavy else (.43 if a.kind=="zombie" else .37)
	var recovery:float=.52 if heavy else .37
	var delta:Vector3=hero.position-a.position
	var flat:=Vector3(delta.x,0.,delta.z)
	if not a.get_meta("enemy_melee_active",false):
		if a.poise>0. or a.cooldown>0. or dist>reach or absf(delta.y)>1.55 or (campaign.chill and not placed) or (_safe(hero.position) and not placed) or _enemy_pressure()>=MAX_MELEE_PRESSURE:return false
		if a.rig and a.rig.action_locked:return false
		a.set_meta("enemy_melee_active",true)
		a.set_meta("enemy_melee_elapsed",0.)
		a.set_meta("enemy_melee_hit",false)
		a.set_meta("enemy_melee_duration",duration);a.set_meta("enemy_melee_impact",impact)
		a.set_meta("enemy_melee_recovery",recovery)
		a.attack=1.;a.cooldown=duration+recovery
		if flat.length_squared()>.01:a.rotation.y=atan2(-flat.x,-flat.z)
		a.trigger_anim("heavy" if heavy else "attack")
		if a.rig and not a.rig.player.current_animation.is_empty():
			var clip:Animation=a.rig.player.get_animation(a.rig.player.current_animation)
			if is_instance_valid(clip):a.rig.player.speed_scale=clampf(clip.length/duration,.48,2.1)
		enemy_telegraphs_started+=1
		# One compact cue marks the beginning; actual native raised weapon,
		# crouch or attack motion remains the primary visual telegraph.
		sound.cue("sword",a.position,-17 if not heavy else -13)
		a.anim(dt,false)
		return true
	if a.poise>0. or (a.rig and a.rig.current_state=="hit"):
		a.set_meta("enemy_melee_active",false)
		return false
	duration=float(a.get_meta("enemy_melee_duration",duration))
	impact=float(a.get_meta("enemy_melee_impact",impact))
	var elapsed:float=float(a.get_meta("enemy_melee_elapsed",0.))+dt
	a.set_meta("enemy_melee_elapsed",elapsed)
	# Track the player's location only in the opening anticipation; after
	# that the weapon commits, so stepping sideways/back or rolling works.
	if elapsed<impact*.42 and flat.length_squared()>.02:
		a.rotation.y=lerp_angle(a.rotation.y,atan2(-flat.x,-flat.z),1.-exp(-dt*11.))
	if elapsed>=impact and not a.get_meta("enemy_melee_hit",false):
		a.set_meta("enemy_melee_hit",true)
		var front:Vector3=-a.global_basis.z.normalized()
		var within:bool=flat.length()<=reach+.12 and absf(delta.y)<1.55 and (flat.length()<.55 or front.dot(flat.normalized())>.25)
		var clear:=true
		if within and is_inside_tree():
			var ray:=PhysicsRayQueryParameters3D.create(a.position+Vector3.UP*.8,hero.position+Vector3.UP*.8,1)
			var obstruction:Dictionary=get_world_3d().direct_space_state.intersect_ray(ray)
			clear=obstruction.is_empty() or (is_instance_valid(obstruction.get("collider")) and obstruction.collider.name=="RiderAndWarhorsePhysics")
		if within and clear and (placed or (not campaign.chill and not _safe(hero.position))):
			var old_hp:float=health
			hurt(_atk(a,17. if a.kind=="troll" else (19. if a.kind=="iron_guardian" else 7.+int(a.get_meta("level",1))*3.)),"",a.position)
			if health<old_hp:enemy_telegraphs_landed+=1
			else:enemy_telegraphs_missed+=1
		else:enemy_telegraphs_missed+=1
		sound.cue("thunder" if heavy else "sword",a.position,-17 if heavy else -9)
	a.attack=maxf(.04,1.-elapsed/duration)
	a.anim(dt,false)
	if elapsed>=duration:
		a.set_meta("enemy_melee_active",false);a.attack=0.;a.last_attack=0.
		if a.rig and a.rig.current_state in ["attack","heavy"]:a.rig.release_action()
		a.cooldown=maxf(a.cooldown,recovery)
	return true

func _survival_melee_tick(a: Node3D, dt: float) -> void :
	const REACH: = 2.15
	if _enemy_melee_tick(a,dt,a.position.distance_to(hero.position),REACH,_role(a)):
		_survival_nameplate(a)
		return
	var old: = a.position
	var delta: = _survival_flat_delta(hero.position, old)
	var dist: = delta.length()
	var wish: = old
	var locked: bool = a.rig and a.rig.action_locked and a.rig.current_state in ["attack", "hit"]
	if not locked and a.poise <= 0.0:
		if dist < 12.0 and dist > REACH - 0.45:
			wish = old + delta.normalized() * minf(dt * _speed(a, 1.3), dist - (REACH - 0.45))
			if wish.distance_to(a.home) >= 18.0: wish = old
		elif dist > 5.0 and dist < 30.0:
			var angle: float = Time.get_ticks_msec() * 0.00024 + a.home.x * 0.31
			var patrol: Vector3 = a.home + Vector3(cos(angle) * 2.15, 0, sin(angle) * 1.72)
			var to: = _survival_flat_delta(patrol, old)
			if to.length() > 0.25: wish = old + to.normalized() * minf(dt * 0.58, to.length())
	var proposed: = _survival_separate(a, wish)
	if _survival_step_open(a, proposed):
		a.position = proposed;a.position.y = _floor(a.position)
	elif dist < SURVIVAL_PLAYER_CLEARANCE:
		var away: = _survival_direction(a, - delta)
		for angle in [0.65, - 0.65, 1.3, -1.3, PI]:
			var offset: = away.rotated(Vector3.UP, angle) * SURVIVAL_PLAYER_CLEARANCE
			var candidate: = Vector3(hero.position.x + offset.x, old.y, hero.position.z + offset.z)
			candidate = _survival_separate(a, candidate)
			if _survival_step_open(a, candidate):
				a.position = candidate;a.position.y = _floor(a.position);break
	var facing: = _survival_flat_delta(hero.position, a.position)
	var full_dist: = a.position.distance_to(hero.position)
	var moving_speed: = _survival_flat_delta(a.position, old).length() / maxf(0.001, dt)
	if facing.length() > 0.03:
		if full_dist < 12.0: a.rotation.y = lerp_angle(a.rotation.y, atan2( - facing.x, - facing.z), 1.0 - exp( - dt * 12.0))
		elif moving_speed > 0.08:
			var travel: = _survival_flat_delta(a.position, old)
			a.rotation.y = lerp_angle(a.rotation.y, atan2( - travel.x, - travel.z), 1.0 - exp( - dt * 8.0))
	if a.rig and not a.rig.action_locked:
		a.rig.locomotion(minf(moving_speed, _speed(a, 1.3)), 1.85, 5.5)
	a.poise = maxf(0, a.poise - dt)
	a.attack = maxf(0, a.attack - dt * 2.0)
	_survival_nameplate(a)

func _survival_nameplate(a:Node3D)->void:
	# The screen-space selected target HUD owns name/HP. A fixed-size
	# world label is readable through a castle at huge distance and
	# breaks the landscape, so all combat actors keep only hidden text.
	var tag:Label3D=a.get_meta("combat_nameplate",null)
	if is_instance_valid(tag):tag.hide()
	else:
		for child in a.get_children():
			if child is Label3D:child.hide()

func _normal_death(a:Node3D)->void:
	a.set_meta("enemy_melee_active",false)
	a.set_meta("enemy_cast_active",false)
	if not a.rig or not a.rig.has("death") or a.position.distance_to(hero.position)>28.:return
	a.visible=true;a.process_mode=Node.PROCESS_MODE_INHERIT
	a.rig.player.active=true;a.rig.trigger("death",.055)
	var duration:=1.25
	# Guided realm guardians retain their actual authored defeat pose until
	# the animation finishes instead of vanishing on the next quest tick.
	if campaign.story.guided_start and a.get_meta("demon_actor",false) and a.get_meta("story_objective",false):
		var clip:Animation=a.rig.player.get_animation(a.rig.animation_for("death"))
		if is_instance_valid(clip):duration=clampf(clip.length+.18,1.25,4.5)
		# An aerial keeper descends onto the actual legal floor. Never invent
		# a solid surface over a lava gap or affect a still-living opponent.
		if _is_sky_actor(a) and is_instance_valid(demon_realm):
			var floor_point:=Vector3(a.position.x,demon_realm.height_at(a.position.x,a.position.z),a.position.z)
			if demon_realm.legal_position(floor_point) and a.position.y>floor_point.y+.25:
				a.set_meta("demon_death_origin_y",a.position.y)
				a.set_meta("demon_death_floor_y",floor_point.y)
				a.set_meta("demon_death_duration",duration)
	a.set_meta("normal_death_remaining",duration)
	for child in a.get_children():
		if child is Label3D:child.hide()

func _normal_corpse_tick(a:Node3D,dt:float)->void:
	var remaining:float=float(a.get_meta("normal_death_remaining",0.))-dt
	if a.has_meta("demon_death_duration"):
		var total:float=float(a.get_meta("demon_death_duration"))
		var t:float=clampf(1.-maxf(0.,remaining)/maxf(.01,total),0.,1.)
		a.position.y=lerpf(float(a.get_meta("demon_death_origin_y")),float(a.get_meta("demon_death_floor_y")),smoothstep(0.,.85,t))
	if remaining<=0. or a.position.distance_to(hero.position)>35.:
		a.remove_meta("normal_death_remaining");a.hide()
		if a.rig and is_instance_valid(a.rig.player):a.rig.player.active=false
		a.process_mode=Node.PROCESS_MODE_DISABLED
	else:a.set_meta("normal_death_remaining",remaining)

func _survival_death(a: Node3D) -> void :
	a.set_meta("survival_windup", -1.0)
	for child in a.get_children():
		if child is Label3D: child.hide()
	if a.rig and a.rig.has("death"):
		a.visible = true;a.process_mode = Node.PROCESS_MODE_INHERIT
		a.rig.player.active = true
		a.rig.release_action();a.rig.trigger("death", 0.08)
		var clip: Animation = a.rig.player.get_animation(a.rig.animation_for("death"))
		a.set_meta("survival_death_remaining", maxf(0.2, clip.length) + 0.2)

func _survival_corpse_tick(a: Node3D, dt: float) -> void :
	var remaining: = float(a.get_meta("survival_death_remaining")) - dt
	if remaining > 0.0: a.set_meta("survival_death_remaining", remaining);return
	a.remove_meta("survival_death_remaining");a.hide()
	if a.rig and is_instance_valid(a.rig.player): a.rig.player.active = false
	a.process_mode = Node.PROCESS_MODE_DISABLED

func _survival_appearance(a: Node3D) -> void :


	if not is_instance_valid(a.visual): return
	for mesh in a.visual.find_children("*", "MeshInstance3D", true, false):
		for i in range(mesh.mesh.get_surface_count() if mesh.mesh else 0):
			var source: = mesh.get_active_material(i) as StandardMaterial3D
			if not is_instance_valid(source): continue
			var key: = source.get_instance_id()
			if survival_readable_materials.has(key):
				mesh.set_surface_override_material(i, survival_readable_materials[key]);continue
			var label: = source.resource_name.to_lower()
			var m: = source.duplicate() as StandardMaterial3D
			if "eye" in label:
				m.emission_enabled = true;m.emission = Color(0.15, 0.48, 0.52);m.emission_energy_multiplier = 0.48
			elif "skin" in label or "bone" in label or "discoloration" in label:
				m.emission_enabled = true;m.emission_texture = source.albedo_texture;m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				m.emission = Color(0.75, 0.85, 0.68) if "zombie" in label else Color(0.73, 0.8, 0.88)
				m.emission_energy_multiplier = (0.78 if "zombie" in label else 0.62) if "skin" in label or "bone" in label else 0.35
			elif "cloth" in label or "fabric" in label or "leather" in label:
				m.emission_enabled = true;m.emission_texture = source.albedo_texture;m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				m.emission = Color(0.52, 0.6, 0.63);m.emission_energy_multiplier = 0.52
			survival_readable_materials[key] = m
			mesh.set_surface_override_material(i, m)

func _infected_appearance(a: Node3D) -> void :
	if not is_instance_valid(a.visual): return
	for mesh in a.visual.find_children("*", "MeshInstance3D", true, false):
		for i in range(mesh.mesh.get_surface_count() if mesh.mesh else 0):
			var original: = mesh.get_active_material(i) as StandardMaterial3D
			if original == null: continue
			var key: = original.get_instance_id()
			if infected_materials.has(key):
				mesh.set_surface_override_material(i, infected_materials[key]);continue
			var tint: = original.duplicate() as StandardMaterial3D
			var nm: String = original.resource_name.to_lower()
			tint.albedo_color = Color(0.46, 0.55, 0.33) if nm.contains("skin") else original.albedo_color.lerp(Color(0.18, 0.24, 0.12), 0.65)
			if nm.contains("eye") and not nm.contains("brow"):
				tint.emission_enabled = true;tint.emission = Color(0.4, 0.62, 0.09)
			infected_materials[key] = tint
			mesh.set_surface_override_material(i, tint)

func _troll_appearance(a: Node3D) -> void :
	if not is_instance_valid(a.visual): return


	a.visual.scale.x *= 1.28
	if a.rig and a.rig.is_skeletal():
		var punch: String = a.rig._resolve(["punch_right", "punch_left", "kick_right"])
		if not punch.is_empty():
			a.rig.clips["attack"] = StringName(punch);a.rig.clips["heavy"] = StringName(punch)
		var skeleton: Skeleton3D = a.rig.skeleton
		var head_idx: = skeleton.find_bone("Head")
		if head_idx >= 0:
			var bone: = BoneAttachment3D.new();skeleton.add_child(bone);bone.bone_idx = head_idx
			var mat: = StandardMaterial3D.new();mat.albedo_color = Color("#d0c4a6");mat.roughness = 0.65
			for side in [-1, 1]:
				var tusk: = MeshInstance3D.new(); var cone: = CylinderMesh.new();cone.top_radius = 0.008;cone.bottom_radius = 0.07;cone.height = 0.27;cone.radial_segments = 7
				tusk.mesh = cone;tusk.material_override = mat;bone.add_child(tusk)
				tusk.position = Vector3(side * 0.14, - 0.04, - 0.13);tusk.rotation.z = side * 0.25
	for mesh in a.visual.find_children("*", "MeshInstance3D", true, false):
		for i in range(mesh.mesh.get_surface_count() if mesh.mesh else 0):
			var mat: = mesh.get_active_material(i) as StandardMaterial3D
			if mat == null or not mat.resource_name.to_lower().contains("skin"): continue
			var recolored: = mat.duplicate() as StandardMaterial3D
			recolored.albedo_color = Color("#788a54");mesh.set_surface_override_material(i, recolored)

func _roster_ranged_tick(a:Node3D,dt:float,dist:float,role:String)->bool:
	var max_range:float=12. if role=="bomber" else (16. if role in ["archer","spell"] else 10.5)
	var active:bool=a.get_meta("enemy_cast_active",false)
	if not active and dist>max_range:return false
	var origin_pos:Vector3=a.position
	var d:Vector3=hero.position-a.position;d.y=0.
	var moving:=false
	var cast_duration:float=.94 if role=="bomber" else (.78 if role=="archer" else .84)
	var release:float=.48 if role=="bomber" else (.38 if role=="archer" else .42)
	if active and (a.poise>0. or (a.rig and a.rig.current_state=="hit")):
		a.set_meta("enemy_cast_active",false);active=false
	if not active and role=="archer" and dist<5. and d.length()>.1 and a.poise<=0.:
		var p:Vector3=a.position-d.normalized()*dt*_speed(a,1.3)
		if _can_enemy_step(a,p) and p.distance_to(a.home)<14.:
			var ray:=PhysicsRayQueryParameters3D.create(a.position+Vector3.UP*.7,p+Vector3.UP*.7,1)
			if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():a.position=p;a.position.y=_floor(p);moving=true
	if not active and dist<=max_range and a.cooldown<=0. and a.poise<=0. and (not a.rig or not a.rig.action_locked):
		active=true;a.set_meta("enemy_cast_active",true);a.set_meta("enemy_cast_elapsed",0.)
		a.set_meta("enemy_cast_released",false);a.set_meta("enemy_cast_target",hero.position+Vector3.UP)
		a.cooldown=cast_duration+(1.6 if role=="archer" else 2.1)
		a.attack=1.;a.trigger_anim("ranged" if role=="archer" else "spell")
		if a.rig and not a.rig.player.current_animation.is_empty():
			var clip:Animation=a.rig.player.get_animation(a.rig.player.current_animation)
			if is_instance_valid(clip):a.rig.player.speed_scale=clampf(clip.length/cast_duration,.48,2.1)
		sound.cue("sword" if role=="archer" else "spell",a.position,-18)
	if active:
		var elapsed:float=float(a.get_meta("enemy_cast_elapsed",0.))+dt
		a.set_meta("enemy_cast_elapsed",elapsed);a.attack=maxf(.04,1.-elapsed/cast_duration)
		if elapsed<release*.50:
			a.set_meta("enemy_cast_target",hero.position+Vector3.UP)
			if d.length_squared()>.01:a.rotation.y=lerp_angle(a.rotation.y,atan2(-d.x,-d.z),1.-exp(-dt*9.))
		if elapsed>=release and not a.get_meta("enemy_cast_released",false):
			a.set_meta("enemy_cast_released",true)
			var aim:Vector3=a.get_meta("enemy_cast_target",hero.position+Vector3.UP)
			var origin:Vector3=a.position+Vector3.UP*(1.15 if role=="archer" else .55 if role in ["poison","fire"] else 1.25)
			var projectile:String="arrow" if role=="archer" else ("bomb" if role=="bomber" else ("poison" if role=="poison" else "fire" if role=="fire" else "shadow_spell"))
			if dist<=max_range+4.:
				var ray:=PhysicsRayQueryParameters3D.create(origin,aim,1)
				var blockage:Dictionary=get_world_3d().direct_space_state.intersect_ray(ray)
				if blockage.is_empty() or (is_instance_valid(blockage.get("collider")) and blockage.collider.name=="RiderAndWarhorsePhysics"):
					launch(origin,aim-origin,false,_atk(a,18),projectile)
					sound.cue("parry" if role=="archer" else "spell",origin,-7)
		if elapsed>=cast_duration:
			a.set_meta("enemy_cast_active",false);a.attack=0.;a.last_attack=0.
			if a.rig and a.rig.current_state in ["spell","ranged"]:a.rig.release_action()
		moving=false
	elif d.length_squared()>.01:a.rotation.y=lerp_angle(a.rotation.y,atan2(-d.x,-d.z),1.-exp(-dt*7.))
	a.anim(dt,moving,1.0,false,_planar_distance(origin_pos,a.position)/maxf(.001,dt))
	_animate_roster(a,dt,moving)
	return true

func _roster_flight_tick(a: Node3D, dt: float, dist: float) -> void :
	var delta: Vector3 = hero.position - a.position;delta.y = 0
	var armed_flyer: bool = a.get_meta("authored_winged_flight", false)
	var field_sky:bool=survival_mode and a.get_meta("survival_sky",false)
	var move_range:float=_planar_distance(a.position,hero.position) if field_sky else dist
	var previous: Vector3 = a.position
	var prior_yaw: float = a.rotation.y
	if delta.length() > 0.1:
		a.rotation.y = lerp_angle(a.rotation.y, atan2( - delta.x, - delta.z), minf(1.0, dt * 7.0))
		if move_range < 26.0 and move_range > 3.0:
			var travel: = Vector3( - sin(a.rotation.y), 0, - cos(a.rotation.y)) if armed_flyer else delta.normalized()
			var proposed: Vector3 = a.position + travel * dt * _speed(a, 2.4)
			if _can_enemy_step(a, proposed) and (_planar_distance(proposed,a.home) if field_sky else proposed.distance_to(a.home)) < 16.0: a.position = proposed
	var moved: float = Vector2(a.position.x - previous.x, a.position.z - previous.z).length() / maxf(dt, 0.001)
	var altitude:float=7.5 if dist>22.0 else 1.65
	if field_sky:
		var hero_clearance:float=hero.position.y-_floor(hero.position)
		altitude=1.85 if hero_clearance<3.0 and move_range<8.0 else clampf(hero.position.y-_floor(a.position)+1.0,6.0,30.0)
	a.position.y=move_toward(a.position.y,_floor(a.position)+altitude+(0.12 if armed_flyer else .28)*sin(Time.get_ticks_msec()*.0025),dt*4.0)
	if armed_flyer:
		var lean: float = - 0.38 if moved > 0.15 else - 0.18
		var yaw_rate: float = wrapf(a.rotation.y - prior_yaw, - PI, PI) / maxf(dt, 0.001)
		a.rotation.x = lerpf(a.rotation.x, lean, 1.0 - exp( - dt * 5.0))
		a.rotation.z = lerpf(a.rotation.z, clampf(yaw_rate * 0.25, - 0.33, 0.33), 1.0 - exp( - dt * 4.0))
	# Native wing attack animation visibly anticipates before impact;
	# height/actual 3D distance is checked again at the real contact.
	var projectile:bool=_role(a)=="fly_spell"
	var reach:float=18.0 if projectile else 5.0
	var windup:float=float(a.get_meta("flight_windup",-1.0))
	if a.poise>0.0:windup=-1.
	if windup>=0.:
		windup-=dt
		if windup<=0.:
			if a.position.distance_to(hero.position)<reach:
				if projectile:
					var target:Vector3=a.get_meta("flight_attack_target",hero.position+Vector3.UP)
					launch(a.position,target-a.position,false,_atk(a,19),"shadow_spell")
				else:
					var to:Vector3=(hero.position-a.position).normalized()
					if (-a.global_basis.z).dot(to)>.05 or a.position.distance_to(hero.position)<1.3:hurt(_atk(a,19),"shadow_spell",a.position)
			windup=-1.
	elif dist<reach and a.cooldown<=0. and a.poise<=0. and (not a.rig or not a.rig.action_locked):
		a.cooldown=2.05;a.attack=1.0;a.trigger_anim("attack")
		windup=.42 if projectile else .34
		a.set_meta("flight_attack_target",hero.position+Vector3.UP)
	a.set_meta("flight_windup",windup)
	if armed_flyer:
		if a.rig: a.rig.play_state("fly", moved, 0.16)
		a.attack = maxf(0.0, a.attack - dt * 2.0);a.poise = maxf(0.0, a.poise - dt)
	else: a.anim(dt, true, 1.0, false, _speed(a, 2.4))
	_animate_roster(a, dt, true)

func enter_demon_realm(region: Node3D) -> void :
	if survival_mode or not is_instance_valid(region): return
	demon_realm = region;demon_active = true;demon_groups.clear();demon_loaded.clear()
	demon_boss = null;demon_stage_id = ""
	for a in enemies:
		if is_instance_valid(a): a.hide()
	for s in shots:
		if is_instance_valid(s.node): s.node.queue_free()
	shots.clear()
	for breath in dragon_breaths:
		if is_instance_valid(breath.fx): breath.fx.queue_free()
	dragon_breaths.clear()
	var points: Array = region.spawn_points()
	var ids: Array = ["abyssal_demon_grunt", "ash_imp", "hellhound", "blood_fiend", "obsidian_gargoyle", "shadow_stalker", "abyssal_knight", "brimstone_brute", "hellfire_warlock", "void_eye_beholder", "cerberus", "magma_colossus", "abyssal_wyrm", "royal_demon_guard"]
	for i in range(0, mini(ids.size(), points.size()), 2):
		var members: Array = []
		var center: Vector3 = points[i]
		for j in range(i, mini(i + 2, mini(ids.size(), points.size()))):
			members.append({"id": ids[j], "position": points[j]})
		demon_groups.append({"center": center, "members": members})
	demon_clock = 0.35

func leave_demon_realm() -> void :
	if not demon_active: return
	for i in range(enemies.size() - 1, -1, -1):
		var a: Node3D = enemies[i]
		if is_instance_valid(a) and a.get_meta("demon_actor", false):
			enemies.remove_at(i);a.queue_free()
	for s in shots:
		if is_instance_valid(s.node): s.node.queue_free()
	shots.clear()
	for breath in dragon_breaths:
		if is_instance_valid(breath.fx): breath.fx.queue_free()
	dragon_breaths.clear()
	demon_loaded.clear();demon_groups.clear()
	demon_active = false;demon_realm = null;demon_boss = null;demon_stage_id = ""

func _unload_demon_group(i: int) -> void :
	for a in demon_loaded.get(i, []):
		if is_instance_valid(a): enemies.erase(a);a.queue_free()
	demon_loaded.erase(i)

func _sync_demon_groups() -> void :
	if not demon_active or not is_instance_valid(demon_realm): return
	var candidates: Array[Dictionary] = []
	for i in range(demon_groups.size()):
		var g: Dictionary = demon_groups[i]
		var d: float = hero.position.distance_to(g.center)
		if d > 49.0 and demon_loaded.has(i): _unload_demon_group(i)
		elif d < 35.0 and not demon_loaded.has(i): candidates.append({"i": i, "distance": d})
	candidates.sort_custom( func(a, b): return a.distance < b.distance)
	for c in candidates:
		if demon_loaded.size() >= 3:
			var far_i: = -1; var far_distance: = 0.0
			for key in demon_loaded:
				var distance: float = hero.position.distance_to(demon_groups[int(key)].center)
				if distance > far_distance: far_distance = distance;far_i = int(key)
			if far_i < 0 or far_distance < float(c.distance) + 7.0: break
			_unload_demon_group(far_i)
		var i: int = c.i; var group: Array = []
		for info in demon_groups[i].members:
			if _safe(info.position) or not _legal(info.position): continue
			var a: = spawn_roster(str(info.id), info.position)
			if is_instance_valid(a): a.set_meta("demon_actor", true);a.set_meta("demon_patrol", true);group.append(a)
		demon_loaded[i] = group

func _next_demon_boss() -> String:
	return str({"banshee":"crimson_banshee","plague":"plague_lord","reaper":"soul_reaper","archangel":"fallen_archangel","general":"eclipse_general_malakor","demon_king":"demon_king"}.get(campaign.quest_id(),""))

func _story_demon_point(id:String)->Vector3:
	if not is_instance_valid(demon_realm):return Vector3.INF
	var end:Vector3=demon_realm.boss_point()
	# Existing road lanes are clear of the batched basalt spires and cross
	# both lava channels. Each keeper has their own real physical encounter.
	var offset:Vector3={"crimson_banshee":Vector3(0,0,85),"plague_lord":Vector3(-35,0,56),"soul_reaper":Vector3(35,0,21),"fallen_archangel":Vector3(0,0,25),"eclipse_general_malakor":Vector3(0,0,8)}.get(id,Vector3.ZERO)
	var p:Vector3=end+offset
	return p if demon_realm.legal_position(p) and not demon_realm.safe_zone(p) else end

func _sync_demon_boss() -> void:
	if not demon_active or not is_instance_valid(demon_realm):return
	var id:String=_next_demon_boss()
	if id.is_empty():return
	if id==demon_stage_id and is_instance_valid(demon_boss):return
	var p:Vector3=_story_demon_point(id)
	if not p.is_finite() or _safe(p) or not _legal(p) or hero.position.distance_to(p)>58.0:return
	if is_instance_valid(demon_boss):
		if campaign.story.guided_start and demon_boss.dead and demon_boss.has_meta("normal_death_remaining"):
			return
		enemies.erase(demon_boss);demon_boss.queue_free()
	demon_boss=spawn_roster(id,p)
	if is_instance_valid(demon_boss):
		demon_stage_id=id
		demon_boss.set_meta("demon_actor",true)
		demon_boss.set_meta("story_objective",true)
		demon_boss.set_meta("boss_subtitle",campaign.boss_epithet(demon_boss.kind))

func story_destination() -> Vector3:
	if demon_active and is_instance_valid(demon_realm):
		var id:String=_next_demon_boss()
		if id.is_empty():return demon_realm.return_point()
		return demon_boss.position if is_instance_valid(demon_boss) and not demon_boss.dead and demon_stage_id==id else _story_demon_point(id)
	if not _next_demon_boss().is_empty() and is_instance_valid(realm.demon_realm):return realm.demon_realm.entry_world
	return Vector3.INF

func _roster_rare_tick(a: Node3D, dt: float, dist: float) -> void :
	var origin:Vector3=a.position
	var moving: = false
	var away: Vector3 = a.position - hero.position;away.y = 0.0
	if a.get_meta("creator_actor",false) and dist>=10.0:
		var goal:Vector3=a.home+Vector3(cos(Time.get_ticks_msec()*.00045)*2.0,0,sin(Time.get_ticks_msec()*.00045)*2.0)
		var d:Vector3=goal-a.position;d.y=0
		if d.length()>.1:
			var p:Vector3=a.position+d.normalized()*dt*.9
			if _can_enemy_step(a,p):a.position=p;a.position.y=_floor(p);moving=true;a.rotation.y=atan2(-d.x,-d.z)
	elif dist < 10.0 and away.length() > 0.05:
		var p: = a.position + away.normalized() * dt * _speed(a, 2.0)
		if _can_enemy_step(a, p) and p.distance_to(a.home) < 13.0:
			a.position = p;a.position.y = _floor(p);moving = true
			a.rotation.y = atan2( - away.x, - away.z)
	a.anim(dt,moving,1.0,false,_planar_distance(origin,a.position)/maxf(.001,dt))
	_animate_roster(a, dt, moving)
