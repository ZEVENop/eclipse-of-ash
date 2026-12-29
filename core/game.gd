extends Node3D
# Production boot yields between deterministic world-construction stages,
# leaving the loading screen responsive. Direct scene QA remains synchronous.
signal boot_progress(percent:float, status:String)
signal boot_completed
var staged_boot:bool=false
var boot_initialized:bool=false
func _boot_stage(percent:float,status:String)->void:
	boot_progress.emit(percent,status)
	await get_tree().process_frame
	await get_tree().process_frame
# Prepare original exploration resources while the real staged loading overlay
# is still visible. Keep the same lazy scene creation, route checks and physics.
const SIMPLE_EXPLORATION_WARM_PATHS:Array[String]=[
	"res://world/ashwood_witness_v137.gd",
	"res://assets/actors/ashwood_witness/ashwood_witness_lod0.glb",
	"res://assets/actors/ashwood_witness/ashwood_witness_lod1.glb",
	"res://assets/actors/ashwood_witness/ashwood_witness_lod2.glb",
	"res://world/story_woodland_floor_v140.gd",
	"res://world/moonwake_skiff_v138.gd",
	"res://assets/world/moonwake/moonwake_river_skiff.glb"]
var simple_exploration_warm_cache:Dictionary={}
func _prewarm_simple_exploration()->void:
	# One resource per stage; no extra loader subthreads on a modest phone.
	for i in SIMPLE_EXPLORATION_WARM_PATHS.size():
		await _boot_stage(92.0+float(i),"Preparing the witness, woodland and waterways…")
		var path:String=SIMPLE_EXPLORATION_WARM_PATHS[i]
		var resource:Resource=null
		if ResourceLoader.has_cached(path):resource=load(path)
		else:
			var result:=ResourceLoader.load_threaded_request(path,"",false)
			if result==OK:
				var status:=ResourceLoader.load_threaded_get_status(path)
				while status==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					await get_tree().process_frame
					status=ResourceLoader.load_threaded_get_status(path)
				if status==ResourceLoader.THREAD_LOAD_LOADED:resource=ResourceLoader.load_threaded_get(path)
		# An unavailable prewarm is not a new gameplay failure: the original
		# lazy loading and validation paths below remain unchanged.
		if is_instance_valid(resource):simple_exploration_warm_cache[path]=resource
func _release_exploration_warm_range(first:int,last:int)->void:
	for i in range(first,last+1):simple_exploration_warm_cache.erase(SIMPLE_EXPLORATION_WARM_PATHS[i])
const Realm = preload("res://world/realm.gd")
const Traversal = preload("res://world/traversal_surfaces_v19.gd")
const Soundscape = preload("res://audio/soundscape.gd")
const Campaign = preload("res://story/campaign.gd")
const Actor = preload("res://combat/actor.gd")
const Battle = preload("res://combat/battle.gd")
const HUD = preload("res://ui/hud.gd")
const CheckpointSlots = preload("res://core/checkpoint_slots.gd")
const Intro = preload("res://cutscenes/eclipse_intro.gd")
const Castle = preload("res://world/obsidian_interior.gd")
const Beacon = preload("res://world/eclipse_beacon.gd")
const Bonfire = preload("res://world/bonfire.gd")
const SwimMotion = preload("res://core/swim_motion.gd")
const MountedRider = preload("res://core/mounted_rider.gd")
const KnightWarhorse = preload("res://core/knight_warhorse_v37.gd")
const Interiors = preload("res://world/interiors.gd")
var realm: Node3D
var castle: Node3D
var villages: Node3D
var arenas: Node3D
var travelers: Node3D
var companions: Node3D
var palace: Node3D
var dark_fortress: Node3D
var demon_realm: Node3D
var previous_portal_environment: Environment
var saved_surface_checkpoint: = Vector3.ZERO
var saved_demon_checkpoint:=Vector3.INF
var demon_bonfire:Node3D
var lairs: Node3D
var moonwake:Node3D
var moonwake_build_attempted:=false
var woodland_floor:Node3D
var ashwood_witness:Node3D
var ashwood_build_attempted:=false
var cursed_colossi: Node3D
var curse_last_stage: = -1
var settlement_life: Node3D
var economy: Node3D
var survival: Node3D
var active_merchant: Dictionary = {}
var npc_dialogue: CanvasLayer
var npc_context: Dictionary = {}
var npc_restore_go_back: bool = true
var npc_camera: Camera3D
var npc_focused_actor: Node3D
var npc_actor_yaw: float = 0.0
const NPCPresentation=preload("res://world/npc_presentation_v22.gd")
var npc_hidden_hero_visual:bool=false
var npc_previous_hero_visual:bool=true
var npc_previous_hud:bool=true
var npc_hud_hidden:bool=false
var npc_previous_weapon:bool=false
var npc_previous_fpp:bool=false
var npc_previous_horse:bool=false
var npc_portrait_key:OmniLight3D
var npc_portrait_rim:OmniLight3D
var creator_build: = false
var creator_editor: Node3D
var hoof_dust: GPUParticles3D
var keep_fire_audio:Node3D
var bonfires: Array[Node3D] = []
var resting: = false
var torch_wanted:=false
var rest_fire: Node3D
var interiors: Node3D
var interior_kind: = ""
const ClassProfiles = preload("res://core/class_profiles.gd")
var current_class: = "swordsman"
var class_agility: = 1.0
var aiming: = false
var npc_actors: Array[Node3D] = []
var riel_cards: Array[Node3D] = []
var gnome: Node3D
var door_markers: Array[Node3D] = []
var beacon: Node3D
var navigation_marker: Node3D
var saved_checkpoint: = Vector3.ZERO
var sky_waygates:Node3D
var fall_peak_y: = 0.0
var falling: = false
var fall_death_timer: = 0.0
var death_reason: = "FELL INTO THE ABYSS"
const FALL_DAMAGE_START: = 3.0
const LETHAL_FALL: = 28.0
var sound: Node3D
var campaign
var hero: Node3D
var horse: Node3D
var battle: Node3D
var demon_invasion: Node3D
var ui: CanvasLayer
var intro: Node3D
var intro_paused_nodes: Dictionary = {}
var camera: Camera3D
var player_body: CharacterBody3D
var rider_capsule: CapsuleShape3D
var mounted_body_collider: CollisionShape3D
var swimmer: Node3D
var mounted_rider: Node3D
var swimming: = false
var swim_surface: = NAN
var swim_clock: = 0.0
const SWIM_DRAFT: = 0.8
const SWIM_ENTER_DEPTH: = 0.9
const SWIM_EXIT_DEPTH: = 0.66
const SWIM_SPEED: = 1.65
const SWIM_FAST: = 2.3
var camera_arm: SpringArm3D
var mode: = "menu"
var elapsed: = 0.0
var demo: = false
var demo_mode: = "gameplay"
var demo_side: = false
var demo_timer: = 0.0
var riding: = false
var first_person: = false
var direction: = Vector3.ZERO
var velocity: = Vector3.ZERO
var camera_yaw: = 0.0
var pitch: = 0.13
var smooth_yaw: = 0.0
var smooth_pitch: = 0.13
var jump_height: = 0.0
var jump_velocity: = 0.0
var mounted_jump_active: = false
const HORSE_JUMP_SPEED: = 6.8
var grounded: = true
var lock_target: Node3D
var view_weapon: Node3D
var fpp_melee:Node3D
var camera_probe: = SphereShape3D.new()
var last_nav_update: = 0.0
var guided_duel_guide_hidden:=false
var fresh_simple_awakening:=false
var loading_checkpoint:=false
var hud_clock: = 1.0
const WALK_SPEED: = 1.85
const SPRINT_SPEED: = 5.5
const HORSE_CRUISE: = 8.8
const HORSE_SPRINT: = 13.2
const GRAVITY: = 17.5
const JUMP_SPEED: = 5.8
const CAMERA_MASK: = 2
const GROUND_MASK: = 4
const CAMERA_CLEARANCE: = 0.36
var camera_safe_length: = 3.15
var camera_avoid_offset:=Vector2.ZERO
var camera_avoid_choice:=Vector2.ZERO
var combat_camera_blend:=0.
var party_camera_blend:=0.
var beast_camera_blend:=0.
var story_duel_camera_blend:=0.
var king_camera_blend:=0.
var king_camera_actor_id:=0
var king_camera_height:=6.0
var king_camera_frame_pitch:=0.
var dodge: = 0.0
var dodge_direction:=Vector3.FORWARD
var walk_clock: = 0.0
var message: = ""
var message_timer: = 0.0
var lightning: = 0.0
var storm_clock: = 0.0
var storm_bolt: MeshInstance3D
var rain: GPUParticles3D
var arc: MeshInstance3D
var sigil_marker: MeshInstance3D
var guided_sigil_visual:Node3D
var legacy_sigil_mesh:Mesh
const DebtMission=preload("res://story/debt_of_heaven_mission.gd")
var debt_patch:Node3D
var step_time: = 0.0
var hearth_clock: = 0.0
var frames: = 0
var demo_stage: = 0
var demo_reported: = false
var touch_look_id: = -1
var last_touch: = Vector2.ZERO
func _ready() -> void :
	if staged_boot:
		process_mode=Node.PROCESS_MODE_DISABLED
		await _boot_stage(10.0,"Shaping terrain and the night sky…")
	creator_build = OS.has_feature("creator_testing") or (OS.has_feature("editor") and "--creator-qa" in OS.get_cmdline_user_args())
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--demo"):
			demo = true
			demo_side = arg.contains("side")
			if arg.contains("intro"): demo_mode = "intro"
			elif arg.contains("valley"): demo_mode = "valley"
			elif arg.contains("ascent"): demo_mode = "ascent"
			elif arg.contains("forest"): demo_mode = "forest"
	realm = Realm.new()
	add_child(realm)
	realm.build()
	if is_instance_valid(realm.day_night): realm.day_night.set_cycle_enabled(false)
	_make_physics_floor()
	if staged_boot:await _boot_stage(31.0,"Raising keeps and villages…")
	castle = Castle.new()
	add_child(castle)
	castle.build(realm)
	if ResourceLoader.exists("res://world/cursed_colossi.gd"):
		cursed_colossi = load("res://world/cursed_colossi.gd").new()
		add_child(cursed_colossi)
		cursed_colossi.build(realm)
	if ResourceLoader.exists("res://world/compact_villages.gd"):
		villages = load("res://world/compact_villages.gd").new()
		add_child(villages)
		villages.build(realm)
		realm.map_pins.append_array(villages.map_pins())
	if ResourceLoader.exists("res://world/royal_palace.gd"):
		palace = load("res://world/royal_palace.gd").new()
		add_child(palace)
		palace.build(realm)
		realm.map_pins.append_array(palace.map_pins())
	if ResourceLoader.exists("res://world/dark_fortress.gd"):
		dark_fortress = load("res://world/dark_fortress.gd").new()
		add_child(dark_fortress)
		dark_fortress.build(realm)
		realm.map_pins.append_array(dark_fortress.map_pins())
	if staged_boot:await _boot_stage(47.0,"Carving lairs and the demon realm…")
	if ResourceLoader.exists("res://world/hostile_lairs.gd"):
		lairs = load("res://world/hostile_lairs.gd").new()
		add_child(lairs)
		lairs.build(realm)
		realm.map_pins.append_array(lairs.map_pins())
	if ResourceLoader.exists("res://world/eclipse_arenas.gd"):
		arenas = load("res://world/eclipse_arenas.gd").new()
		add_child(arenas)
		arenas.build(realm)
		if arenas.has_method("map_pins"): realm.map_pins.append_array(arenas.map_pins())
	demon_realm = preload("res://world/demon_realm_v13.gd").new()
	add_child(demon_realm)
	demon_realm.build(realm)
	realm.demon_realm = demon_realm
	if staged_boot:await _boot_stage(60.0,"Fitting stone, timber and scenery…")
	preload("res://world/pbr_polish.gd").apply(realm)
	realm.batch_static_scenery()
	if is_instance_valid(villages): preload("res://world/pbr_polish.gd").apply(villages)
	if ResourceLoader.exists("res://world/travelers.gd"):
		travelers = load("res://world/travelers.gd").new()
		realm.add_child(travelers)
		travelers.build(realm)

	if staged_boot:await _boot_stage(72.0,"Preparing taverns and inhabitants…")
	interiors = Interiors.new()
	add_child(interiors)
	interiors.build()
	_build_interior_npcs()
	sound = Soundscape.new()
	add_child(sound)
	campaign = Campaign.new()
	campaign.milestone.connect(_on_story_milestone)
	hero = Actor.new()
	add_child(hero)
	var hero_path:String = _player_model_path("swordsman")
	hero.configure(hero_path, "hero", 100, Vector3(0, realm.road_y(6), 6))
	if is_instance_valid(realm.retro_world):
		var air_crew:Node3D=realm.retro_world.get_node_or_null("AirborneCitadelCrew")
		if is_instance_valid(air_crew):air_crew.hero=hero
	if is_instance_valid(travelers) and travelers.has_method("set_player"): travelers.set_player(hero)
	_make_player_body()
	horse = Actor.new()
	add_child(horse)
	var horse_path: = "res://assets/actors/horse_rigged.glb" if ResourceLoader.exists("res://assets/actors/horse_rigged.glb") else "res://assets/actors/horse.glb"
	horse.configure(horse_path, "horse", 100, hero.position)
	horse.hide()
	if staged_boot:await _boot_stage(82.0,"Awakening creatures and patrols…")
	battle = Battle.new()
	add_child(battle)
	battle.villages = villages
	battle.arenas = arenas
	battle.palace = palace
	battle.dark_fortress = dark_fortress
	battle.lairs = lairs
	battle.setup(realm, sound, campaign, hero, castle)
	battle.setup_lairs()
	battle.setup_wilderness()
	demon_invasion = preload("res://world/demon_invasion_v13.gd").new();add_child(demon_invasion)
	demon_invasion.configure(self);battle.invasion_controller = demon_invasion
	if ResourceLoader.exists("res://world/settlement_life.gd"):
		settlement_life = load("res://world/settlement_life.gd").new()
		add_child(settlement_life)
		settlement_life.build(self)
	battle.creator_allowed = creator_build
	battle.creator_one_hit = creator_build
	if ResourceLoader.exists("res://world/companions.gd"):
		companions = load("res://world/companions.gd").new()
		add_child(companions)
		companions.configure(self)
	if staged_boot:await _boot_stage(90.0,"Fitting weapons and controls…")
	camera = Camera3D.new()
	camera.fov = 68
	camera.near = 0.07
	camera.far = 720
	add_child(camera)
	var listener: = AudioListener3D.new()
	camera.add_child(listener)
	listener.make_current()
	camera.current = true
	camera_probe.radius = CAMERA_CLEARANCE
	camera_arm = SpringArm3D.new()
	camera_arm.name = "CollisionSpringArm"
	camera_arm.shape = camera_probe
	camera_arm.collision_mask = CAMERA_MASK
	camera_arm.margin = CAMERA_CLEARANCE
	camera_arm.spring_length = 3.15
	add_child(camera_arm)
	_make_view_weapon()
	camera.position = Vector3(0, 3.75, 11.5)
	camera.look_at(Vector3(0, 3, -18))
	ui = HUD.new()
	add_child(ui)
	ui.action.connect(action)
	npc_dialogue=preload("res://ui/npc_dialogue_v20.gd").new()
	add_child(npc_dialogue)
	npc_dialogue.choice_selected.connect(_npc_reply)
	npc_dialogue.dismissed.connect(_close_npc_dialogue)
	if ui.has_method("set_creator_mode"): ui.set_creator_mode(creator_build)
	ui.start_game.connect(start_game)
	ui.skip_intro.connect( func():
		if is_instance_valid(intro): intro.skip()
	)
	ui.ending.connect(choose_ending)
	make_fx()
	_build_beacon()
	_build_navigation_marker()
	_build_hoof_dust()
	_build_bonfires()


	var graphics: = ConfigFile.new()
	if graphics.load("user://graphics.cfg") == OK:
		var saved_quality: String = str(graphics.get_value("video", "quality", "medium"))
		if saved_quality in ["low", "medium", "high"]: ui.select_quality(saved_quality)
	else: realm.set_quality(realm.quality)
	economy = preload("res://world/loot_economy.gd").new();add_child(economy);economy.configure(self);economy.attach_ui()
	survival = preload("res://story/survival.gd").new();add_child(survival);survival.build(self);battle.survival = survival
	# Complete the loading yields BEFORE scheduling physical waygate placement.
	# Waygates must wait for the first enabled physics step, as before.
	if staged_boot and not creator_build:await _prewarm_simple_exploration()
	sky_waygates=preload("res://world/sky_waygates_v22.gd").new();add_child(sky_waygates);sky_waygates.build(self)
	if creator_build:
		creator_editor = preload("res://core/creator_editor.gd").new()
		add_child(creator_editor)
		creator_editor.setup(self)
	boot_initialized=true
	if staged_boot:
		process_mode=Node.PROCESS_MODE_INHERIT
		await _boot_stage(100.0,"The kingdom awaits.")
	boot_completed.emit()
	if demo:
		call_deferred("start_game", false, demo_mode == "intro")
func make_fx() -> void :
	arc = MeshInstance3D.new()
	var st: = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(32):
		var a: float = -1.35 + i / 32.0 * 2.7
		var b: float = -1.35 + (i + 1) / 32.0 * 2.7
		var p: = Vector3(sin(a) * 1.65, 0, - cos(a) * 1.65)
		var q: = Vector3(sin(b) * 1.65, 0, - cos(b) * 1.65)
		var r: = Vector3(sin(a) * 2.25, 0, - cos(a) * 2.25)
		var s: = Vector3(sin(b) * 2.25, 0, - cos(b) * 2.25)
		for v in [p, q, r, r, q, s]: st.add_vertex(v)
	st.generate_normals()
	arc.mesh = st.commit()
	var m: = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.82, 0.42, 0.6)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	arc.material_override = m
	add_child(arc)
	arc.hide()

	sigil_marker = MeshInstance3D.new()
	var g: = BoxMesh.new()
	g.size = Vector3(0.15, 0.49, 0.13)
	sigil_marker.mesh = g
	legacy_sigil_mesh=g
	var sm: = StandardMaterial3D.new()
	sm.albedo_color = Color(0.48, 0.37, 0.18)
	sm.metallic = 0.75
	sm.roughness = 0.56
	sigil_marker.material_override = sm
	add_child(sigil_marker)
	sigil_marker.position = Vector3(realm.path_x(-101) + 1.6, realm.height_at(realm.path_x(-101) + 1.6, -101) + 0.27, -101)
	sigil_marker.rotation.z = 0.18
	sigil_marker.hide()
	# Actual original beveled iron royal signet, using existing licensed
	# worn metal textures. Keep the original marker exact for legacy.
	var sigil_scene:PackedScene=load("res://assets/world/royal_iron_sigil_v91.glb")
	if sigil_scene:
		guided_sigil_visual=sigil_scene.instantiate()
		guided_sigil_visual.name="RoyalIronSigil"
		sigil_marker.add_child(guided_sigil_visual)
		guided_sigil_visual.position=Vector3(0.,-.21,0.)
		guided_sigil_visual.rotation=Vector3(.1,0.,-.18)
		guided_sigil_visual.hide()
	debt_patch=preload("res://world/debt_patch.gd").new()
	debt_patch.name="IvoCoatPatch"
	add_child(debt_patch)
	debt_patch.build()
	var patch_z:float=-47.5
	var patch_x:float=realm.path_x(patch_z)+1.25
	debt_patch.position=Vector3(patch_x,realm.road_y(patch_z)+.025,patch_z)
	rain = GPUParticles3D.new()
	rain.amount = 400
	rain.lifetime = 1.25
	rain.emitting = false
	var pm: = ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(9.0, 2.5, 11.0)
	pm.direction = Vector3(0.17, -1, 0.1)
	pm.spread = 7
	pm.initial_velocity_min = 7
	pm.initial_velocity_max = 12
	pm.gravity = Vector3(0, -12, 0)
	rain.process_material = pm
	var streak: = BoxMesh.new()
	streak.size = Vector3(0.014, 0.34, 0.014)
	var rm: = StandardMaterial3D.new()
	rm.albedo_color = Color(0.56, 0.74, 1, 0.5)
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak.material = rm
	rain.draw_pass_1 = streak
	add_child(rain)
func start_game(chill: bool, with_intro: bool) -> void :
	if is_instance_valid(moonwake) and moonwake.onboard:moonwake.force_release(true)
	if is_instance_valid(sky_waygates):sky_waygates.clear_visit()
	if is_instance_valid(npc_dialogue) and npc_dialogue.is_open(): _close_npc_dialogue()
	_set_swimming(false)
	campaign.chill = chill
	if not campaign.story.simple_knight or campaign.survival:simple_exploration_warm_cache.clear()
	if is_instance_valid(realm.day_night):realm.day_night.set_story_chiaroscuro(campaign.story.guided_start and not chill and not campaign.survival)
	if is_instance_valid(realm.day_night):realm.day_night.set_simple_day_grade(campaign.story.simple_knight and not campaign.survival)
	realm.set_simple_mossvale(campaign.story.simple_knight and not campaign.survival)
	realm.set_simple_face_bark(campaign.story.simple_knight and not campaign.survival)
	realm.set_simple_canopy(campaign.story.simple_knight and not campaign.survival)
	realm.set_simple_settlement_grade(campaign.story.simple_knight and not campaign.survival,villages)
	realm.set_simple_building_batch(campaign.story.simple_knight and not campaign.survival)
	castle.set_simple_mature_interior(campaign.story.simple_knight and not campaign.survival)
	if is_instance_valid(realm.terrain_fill):realm.terrain_fill.set_simple_woodland_surface(campaign.story.simple_knight and not campaign.survival)
	if is_instance_valid(realm.terrain_fill):realm.terrain_fill.set_story_stone_realism(campaign.story.guided_start and not chill and not campaign.survival)
	realm.set_guided_ashlar(campaign.story.guided_start and not chill and not campaign.survival)
	realm.set_story_gate_detail(campaign.story.guided_start and not chill and not campaign.survival)
	_set_ivo_story_appearance(campaign.story.guided_start and not chill and not campaign.survival)
	if is_instance_valid(battle):battle.configure_story_patrol_approach(campaign.story.guided_start and not chill and not campaign.survival)
	if is_instance_valid(battle):battle.configure_astra_goblin_meshes(campaign.story.simple_knight and not campaign.survival)
	if chill:
		ui.boss.hide()
		ui.boss_health.hide()
	if with_intro and not (is_instance_valid(survival) and survival.active):
		mode = "intro"
		ui.switch("intro")
		hero.hide()
		for e in battle.enemies: e.hide()


		intro_paused_nodes.clear()
		for node in [realm, castle, villages, palace, dark_fortress, lairs, arenas, cursed_colossi, interiors, battle, companions, settlement_life, survival, economy, hero, horse]:
			if is_instance_valid(node):
				intro_paused_nodes[node] = node.process_mode
				node.process_mode = Node.PROCESS_MODE_DISABLED
		intro = Intro.new()
		add_child(intro)
		intro.prepare(camera, realm, sound, ui, is_instance_valid(survival) and survival.active)
	else:
		enter_world()
func enter_world() -> void :
	for node in intro_paused_nodes:
		if is_instance_valid(node): node.process_mode = intro_paused_nodes[node]
	intro_paused_nodes.clear()
	mode = "play"
	if is_instance_valid(realm.day_night): realm.day_night.set_cycle_enabled(true)
	ui.switch("play")
	hero.show()
	hero.position = Vector3(realm.path_x(5), realm.road_y(5), 5)
	saved_checkpoint = hero.position
	falling = false
	fall_death_timer = 0.0
	hero.rotation.y = 0
	velocity = Vector3.ZERO
	camera_yaw = 0
	smooth_yaw = 0
	pitch = 0.13
	smooth_pitch = pitch
	jump_height = 0
	jump_velocity = 0
	mounted_jump_active = false
	grounded = true
	lock_target = null
	camera.position = hero.position + Vector3(0, 2.9, 5.6)
	camera.look_at(hero.position + Vector3(0, 1.2, -2.5))
	for e in battle.enemies: e.visible = not campaign.chill and not e.dead
	message = "Thornwick Hamlet · SAFE ZONE"
	if is_instance_valid(survival) and survival.active: message = "THORNWICK · INFECTED · You are the last living soul."
	message_timer = 3
	if demo and demo_mode in ["valley", "forest", "ascent"]:
		var z: float = -56.0 if demo_mode == "valley" else (-83.0 if demo_mode == "forest" else -162.0)
		hero.position = Vector3(realm.path_x(z), realm.road_y(z), z)
		camera.position = hero.position + Vector3(0, 3, 6)
		camera.look_at(hero.position + Vector3(0, 1.2, -2.0))
		campaign.kills = 3
		campaign.smith = true
		campaign.tavernkeeper = true
		campaign.riel = true
		battle.skills_unlocked = true
		campaign.act = 1 if demo_mode != "ascent" else 2
		if demo_mode == "ascent":
			campaign.fiend = true
			campaign.sigil = true
			action("mount")
			storm_clock = 3.8
		if demo_mode == "forest": campaign.fiend = true
		if demo_side:
			camera_yaw = -1.18
			smooth_yaw = camera_yaw
	player_body.global_position = Vector3(hero.position.x, realm.height_at(hero.position.x, hero.position.z) + 0.1, hero.position.z)
	player_body.velocity = Vector3.ZERO
	camera_arm.global_position = hero.position + Vector3.UP * 1.63
	if camera.get_parent() != camera_arm: camera.reparent(camera_arm, true)
	if is_instance_valid(survival): survival.update_world(0.4)
	if is_instance_valid(creator_editor): creator_editor.restore_edits()
	if fresh_simple_awakening:
		fresh_simple_awakening=false
		if campaign.story.simple_knight and campaign.story.guided_start and not campaign.chill and not campaign.survival:
			campaign.story.awakening_stage=1
			_begin_nameless_awakening()
func _begin_nameless_awakening()->void:
	if bonfires.is_empty():return
	# Original authored Thornwick bonfire, actual existing seated rig/wardrobe.
	# The player now chooses when to stand and enter the existing world.
	_rest_at(bonfires[0])
	message="THE NAMELESS · The crown burned your name. Rise."
	message_timer=6.0
	last_nav_update=.19
func choose_ending(ch: String) -> void :
	if mode!="ending":return
	if ch=="witnesses" and campaign.story.witness_offer(campaign):
		campaign.story.witness_journey=true
		mode="play"
		ui.switch("play")
		last_nav_update=.19
		_save_checkpoint()
		message="LIVING TESTIMONY · Follow the road to the sworn voices."
		message_timer=4.0
		return
	if ch=="return" and campaign.ending.is_empty() and campaign.all_lords_defeated():
		if campaign.story.witness_journey:
			campaign.story.witness_journey=false
			_save_checkpoint()
			last_nav_update=.19
		mode="play"
		ui.switch("play")
		message="The beacon awaits your oath. Seek sworn witnesses, or return to choose."
		message_timer=4.0
		return
	if campaign.choose(ch):
		# The epilogue changes the world's immediate time of day. The original
		# day/night cycle and iconic moon remain available in postgame.
		if is_instance_valid(realm.day_night):realm.day_night.set_hour(22.4 if ch=="throne" else 6.5)
		_save_checkpoint()
		ui.finish(false, ch, campaign.ending_text(ch))
func action(n: String) -> void :
	if n=="aim_cancel":
		aiming=false
		if is_instance_valid(ui):ui.set_aiming(false)
		return
	if is_instance_valid(npc_dialogue) and npc_dialogue.is_open(): return
	if n in ["simple_knight_story","simple_knight_chill","legacy_class_start"] and mode=="menu":
		campaign.story.simple_knight=n!="legacy_class_start"
		campaign.story.guided_start=n=="simple_knight_story"
		campaign.story.awakening_stage=0
		fresh_simple_awakening=n=="simple_knight_story"
		return
	if n.begins_with("class_"):
		if campaign.story.simple_knight and ClassProfiles.normalize(n.trim_prefix("class_"))!="swordsman":return
		_select_class(n.trim_prefix("class_"))
		return
	if n=="story_guided_start" and mode=="menu":
		campaign.story.guided_start=true
		return
	if n == "continue" and mode == "menu":
		_load_checkpoint()
		return
	if n == "survival_start" and mode == "menu":
		survival.activate();ui.set_creator_one_hit(creator_build);start_game(false, true);return
	if n == "survival_continue" and mode == "menu":
		_load_checkpoint(true);return
	if n == "chill_continue" and mode == "menu":
		_load_checkpoint(false,true);return
	if n in ["quality_low", "quality_medium", "quality_high"]:
		realm.set_quality(n.trim_prefix("quality_"))
		if is_instance_valid(rain): rain.amount = 120 if n == "quality_low" else (220 if n == "quality_medium" else 400)
		return
	if n == "creator_warp":
		if creator_build and mode == "play" and ui.has_method("get_creator_warp_target") and ui.has_waypoint():
			_creator_warp(ui.get_creator_warp_target())
		return
	if mode != "play" or fall_death_timer > 0: return
	if is_instance_valid(moonwake) and moonwake.onboard and n not in ["talk","sound","music","music_source"]:
		message="MOONWAKE · Moor at dry shore before land actions";message_timer=1.0;return
	if is_instance_valid(sky_waygates) and sky_waygates.is_visiting() and n in ["mount","crew","hero_party"]:
		message="Your horse and companions wait below.";message_timer=2.2;return
	if is_instance_valid(creator_editor) and creator_editor.flying and n in ["mount", "jump", "roll", "talk", "guard", "bolt", "cannon", "ultimate", "skill1", "skill2", "skill3"]: return
	if n.begins_with("merchant_"):
		_merchant_action(n)
		return
	if resting and n not in ["talk", "view", "sound", "music", "music_source", "crew", "creator_one_hit_toggle"]:
		_end_rest()
		return


	if swimming and n in ["strike", "heavy", "bolt", "cannon", "guard", "jump", "ultimate", "skill1", "skill2", "skill3", "roll", "mount", "talk", "aim_start", "lock"]:
		message = "SWIMMING · Reach shore to use land actions";message_timer = 1.6;return
	if n == "aim_start":
		aiming = current_class in ["mage", "elf"]
		return
	if n == "aim_release":
		if aiming:
			_fire_class_ranged()
			aiming = false
		return
	match n:
		"torch":
			if hero.fallen_ready_visual and is_instance_valid(hero.hero_torch_pose):
				torch_wanted=not torch_wanted
				ui.set_torch_state(true,torch_wanted)
				message="Emberbrand · torch ready" if torch_wanted else "Emberbrand · extinguished"
				message_timer=1.8
		"hero_party":
			if is_instance_valid(survival) and survival.active:
				message = "You are the last living soul.";message_timer = 2.5;return
			if not is_instance_valid(companions):return
			if not interior_kind.is_empty():message="Call the hero party outdoors."
			elif companions.hero_party and companions.active_count()>0:
				companions.dismiss();message="Hero party dismissed"
			else:
				companions.summon(3,true);message="Hero party assembled · %d/3"%companions.active_count()
			message_timer=2.5
		"crew":
			if is_instance_valid(survival) and survival.active:
				message = "You are the last living soul.";message_timer = 2.5;return
			if not is_instance_valid(companions): return
			if not interior_kind.is_empty(): message = "Call companions outdoors."
			elif companions.active_count() > 0 and not companions.hero_party:
				companions.dismiss()
				message = "Companions dismissed"
			elif battle.party_capacity() > 0:
				companions.summon(battle.party_capacity())
				message = "Companions summoned · %d" % companions.active_count()
			else: message = "Reach Level 2 to recruit your first companion."
			message_timer = 2.5
		"creator_one_hit_toggle":
			if not creator_build: return
			battle.creator_one_hit = not battle.creator_one_hit
			message = "CREATOR · ONE HIT " + ("ON" if battle.creator_one_hit else "OFF")
			message_timer = 2.0
			if ui.has_method("set_creator_one_hit"): ui.set_creator_one_hit(battle.creator_one_hit)
		"strike", "heavy":
			if current_class in ["mage", "elf"]: _fire_class_ranged()
			else:
				if battle.melee_phase()<0.0:
					if is_instance_valid(lock_target) and not lock_target.dead and hero.position.distance_to(lock_target.position)<8.:
						var aim:Vector3=lock_target.position-hero.position
						hero.rotation.y=atan2(-aim.x,-aim.z)
					elif first_person:hero.rotation.y=camera_yaw
				battle.strike(n)
		"bolt", "cannon": battle.strike(n)
		"flask":
			if battle.heal_flask():
				message = "Healing Flask used"
				if is_instance_valid(economy) and economy.has_method("play_drink"): economy.play_drink("health_potion")
			elif creator_build and battle.health>=battle.max_health and is_instance_valid(economy) and economy.has_method("play_drink"):
				economy.play_drink("health_potion");message="CREATOR · Drink preview (no flask consumed)"
			elif battle.flasks <= 0: message = "Healing flask replenishing · wait a moment"
			else: message = "Health already full"
			message_timer = 1.5
		"guard":
			# Guided shield input follows the same target as the camera.
			_face_guided_guard(1.0)
			battle.set_guard_input(true)
			if battle.guard:battle.parry()
		"guard_release":
			battle.set_guard_input(false)
		"jump":
			if (player_body.is_on_floor() or grounded) and dodge <= 0:
				grounded = false
				mounted_jump_active = riding
				jump_velocity = HORSE_JUMP_SPEED if riding else JUMP_SPEED
				player_body.velocity.y = jump_velocity
				jump_height = 0.01
				if riding: horse.trigger_anim("jump")
				else: hero.trigger_anim("jump")
		"lock":
			if is_instance_valid(lock_target): lock_target = null
			elif (not campaign.chill and not battle._safe(hero.position)) or battle.creator_combat_near(25.0):
				if campaign.story.guided_start and not campaign.survival and not campaign.chill:
					lock_target=battle.facing_lock_target(Vector3.FORWARD.rotated(Vector3.UP,camera_yaw),25.0)
				else:lock_target=battle.nearest(25.0)
			if ui.has_method("set_locked"): ui.set_locked(is_instance_valid(lock_target))
		"music_source":
			var personal: bool = sound.toggle_music_source()
			if ui.has_method("set_music_source"): ui.set_music_source(personal)
		"music":
			if sound.has_method("toggle_music"): sound.toggle_music()
			else: sound.toggle()
		"ultimate":
			if current_class == "dwarf" and (riding or not grounded):
				message = "Dismount and stand on the ground to use Earth Slam";message_timer = 2.0;return
			var target: = hero.position - hero.transform.basis.z * 10.0
			var aimed_enemy: Node3D = lock_target if is_instance_valid(lock_target) and not lock_target.dead and hero.position.distance_to(lock_target.position) < 24.0 else battle.nearest(17.0)
			if aimed_enemy: target = aimed_enemy.position
			else: target.y = realm.height_at(target.x, target.z)
			if battle.ultimate(current_class, target):
				if current_class == "dwarf": action("jump")
				message = {"swordsman": "GIANT GOLDEN SLASH", "mage": "ARCANE EXPLOSION", "elf": "ARROW RAIN", "dwarf": "EARTH SLAM", "monster": "GALAXY RUNE BURST"}.get(current_class, "POWER")
			else: message = "Class power needs 30 MP, cooldown and a combat area."
			message_timer = 2.0
		"skill1", "skill2", "skill3":
			var i: int = int(n.right(1)) - 1
			if battle.skill(i):
				if i == 1:
					var forward: Vector3 = - hero.transform.basis.z
					for step in range(1, 7):
						var next: = player_body.position + forward * 0.45
						if not _legal_position(next) or player_body.test_move(player_body.global_transform, forward * 0.45): break
						if step == 1 or step == 4: _shadow_afterimage(player_body.position)
						battle.flash(player_body.position + Vector3.UP * 0.75, Color(0.32, 0.17, 0.7), 0.17)
						player_body.position = next
					hero.position = player_body.position
				message = ["ECLIPSE SLASH", "SHADOW DASH", "EMERALD RUNE BURST"][i]
				message_timer = 1.5
			elif not battle.skills_unlocked:
				message = "Speak to RIEL at the Tavern to unlock magic."
				message_timer = 1.8
		"roll":
			if not riding and grounded and battle.begin_roll():
				dodge=battle.dodge_remaining
				var roll_axis:Vector2=input_axis()
				dodge_direction=Vector3(roll_axis.x,0.,roll_axis.y).rotated(Vector3.UP,smooth_yaw).normalized()
				if dodge_direction.length_squared()<.05:dodge_direction=-hero.global_basis.z.normalized()
				hero.rotation.y=atan2(-dodge_direction.x,-dodge_direction.z)
				sound.cue("sword",hero.position,-9)
		"mount":
			if _in_demon_realm() or not interior_kind.is_empty() or _in_castle(player_body.position): return


			if not riding and ( not grounded or not _legal_position(player_body.position)): return
			var mount_surface: = _outdoor_water(player_body.position)
			if not riding and is_finite(mount_surface) and player_body.position.y < mount_surface + 0.55:
				message = "Mount on dry shore";message_timer = 1.4;return



			var was_grounded: bool = grounded or player_body.is_on_floor()
			mounted_jump_active = false
			riding = not riding
			if riding:KnightWarhorse.apply(horse,current_class=="swordsman")
			_update_mount_collision()
			velocity = Vector3.ZERO
			player_body.velocity.x = 0.0
			player_body.velocity.z = 0.0
			if was_grounded:
				player_body.velocity.y = 0.0
				jump_height = 0
				jump_velocity = 0
				grounded = true
			horse.visible = riding
			camera_safe_length = 4.6 if riding else 3.15
			message = "Warhorse summoned" if riding else "Dismounted"
			message_timer = 1.5
		"view":
			first_person = not first_person
		"sheathe":
			if hero.fallen_ready_visual and (battle.melee_phase()>=0.0 or hero.attack>0.0):
				message="Finish the swing before stowing.";message_timer=1.5;return
			hero.sword_sheathed = not hero.sword_sheathed
			if hero.fallen_ready_visual:
				hero._update_weapon_visibility(riding)
				ui.set_sword_ready(hero.fallen_ready_visual,hero.sword_sheathed)
				message="Sword stowed" if hero.sword_sheathed else "Sword ready"
				message_timer=1.5
			sound.cue("parry", hero.position, -12)
		"sound": sound.toggle()
		"talk": _interact()
func _fire_class_ranged() -> void :
	if current_class not in ["mage", "elf"]: return
	var forward: Vector3 = - camera.global_transform.basis.z
	var start: Vector3 = camera.global_position
	var end: Vector3 = start + forward * 45.0
	var space: = get_world_3d().direct_space_state
	var ray: = PhysicsRayQueryParameters3D.create(start, end, 1)
	ray.exclude = [player_body.get_rid()]
	var hit: = space.intersect_ray(ray)
	var target: Vector3 = hit.position if not hit.is_empty() else end
	var best: = cos(deg_to_rad(8.0))
	for enemy in battle.enemies:
		if enemy.dead or not enemy.visible: continue
		var p: Vector3 = enemy.position + Vector3.UP * 1.05
		var to: = p - start
		if to.length() > 45.0 or to.length() < 1.0: continue
		var alignment: float = forward.dot(to.normalized())
		if alignment > best:
			var test: = PhysicsRayQueryParameters3D.create(start, p, 1)
			test.exclude = [player_body.get_rid()]
			if space.intersect_ray(test).is_empty(): target = target.lerp(p, 0.72);best = alignment
	battle.aim_direction = (target - (hero.position + Vector3.UP * 0.98)).normalized()
	battle.aim_target=target
	battle.strike("magic" if current_class == "mage" else "arrow")

func _notification(what:int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED]:
		touch_look_id=-1;aiming=false;velocity=Vector3.ZERO
		if is_instance_valid(ui):ui.cancel_mobile_input()
		if is_instance_valid(battle):battle.set_guard_input(false)
	if what==NOTIFICATION_WM_GO_BACK_REQUEST and is_instance_valid(npc_dialogue) and npc_dialogue.is_open():_close_npc_dialogue()

func _input(event: InputEvent) -> void :
	if is_instance_valid(npc_dialogue) and npc_dialogue.is_open():
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_BACK]:
			_close_npc_dialogue()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				if mode == "intro" and is_instance_valid(intro): intro.skip()
				elif mode == "play" and ui.has_method("toggle_pause"): ui.toggle_pause()
			KEY_SPACE: action("strike")
			KEY_J: action("jump")
			KEY_H: action("heavy")
			KEY_L: action("lock")
			KEY_Q: action("bolt")
			KEY_E: action("cannon")
			KEY_SHIFT: action("roll")
			KEY_M: action("mount")
			KEY_F: action("talk")
			KEY_V: action("view")
			KEY_R: action("sheathe")
			KEY_C: action("sound")
			KEY_F8:
				if is_instance_valid(creator_editor): creator_editor.toggle_flight()
			KEY_F9:
				if is_instance_valid(creator_editor): creator_editor.toggle_edit()
	if event is InputEventScreenTouch:
		if event.canceled:
			if touch_look_id==event.index:touch_look_id=-1
			return
		if event.pressed and touch_look_id < 0 and mode == "play" and event.position.x > get_viewport().get_visible_rect().size.x * 0.5 and ( not ui.has_method("ui_blocks_input") or not ui.ui_blocks_input(event.position)):
			touch_look_id = event.index
			last_touch = event.position
		elif not event.pressed and event.index == touch_look_id: touch_look_id = -1
	if event is InputEventScreenDrag and event.index == touch_look_id:
		var sensitivity:float=.006*540./maxf(240.,get_viewport().get_visible_rect().size.y)
		camera_yaw -= event.relative.x * sensitivity
		pitch = clampf(pitch - event.relative.y * sensitivity, deg_to_rad(-65.0), deg_to_rad(65.0))
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		camera_yaw -= event.relative.x * 0.005
		pitch = clampf(pitch - event.relative.y * 0.004, deg_to_rad(-65.0), deg_to_rad(65.0))

func input_axis() -> Vector2:
	var result: Vector2 = ui.move_axis()
	result.x += float(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT))
	result.y += float(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	return result.limit_length()

func auto_demo(dt: float) -> Vector3:
	demo_timer += dt
	var z: float = hero.position.z
	if demo_mode == "ascent" or demo_mode == "forest":
		if demo_mode == "ascent" and not riding: action("mount")
		return Vector3((realm.path_x(z - 1.8) - hero.position.x) * 0.85, 0, -1).normalized()
	var enemy: Node3D = battle.nearest(16.0)
	if demo_mode == "valley":
		for shot in battle.shots:
			if not shot.friendly and shot.node.position.distance_to(hero.position + Vector3.UP) < 3.65:
				action("strike")
		if enemy and enemy.kind == "fiend":
			if absf(enemy.position.z - z) > 6.0:
				return Vector3((realm.path_x(z - 1.0) - hero.position.x) * 0.55, 0, -1).normalized()
			return Vector3.ZERO
	if demo_timer < 0.6: return Vector3.ZERO
	if enemy and enemy.position.distance_to(hero.position) < 3.1:
		var to: Vector3 = enemy.position - hero.position
		to.y = 0
		if to.length() > 0.1: hero.rotation.y = atan2( - to.x, - to.z)
		action("strike")
		return Vector3.ZERO
	return Vector3((realm.path_x(z - 1.0) - hero.position.x) * 0.55, 0, -1).normalized()
func _physics_process(dt: float) -> void :
	elapsed += dt
	frames += 1
	if not is_instance_valid(realm): return
	_update_keep_fire(dt)

	if mode == "intro":
		if is_instance_valid(ashwood_witness):ashwood_witness.set_active(false)
		if is_instance_valid(woodland_floor):woodland_floor.set_active(false)
		if intro.update_intro(dt): enter_world()
		return
	if _in_demon_realm():
		realm._adaptive_mobile_scale(dt)
	else:
		realm.update_realm(dt, camera.global_position)
		if is_instance_valid(lairs): lairs.update_visibility(camera.global_position)
	if mode == "menu":
		if is_instance_valid(ashwood_witness):ashwood_witness.set_active(false)
		if is_instance_valid(woodland_floor):woodland_floor.set_active(false)
		camera.position = Vector3(sin(elapsed * 0.18) * 1.2, 3.2, 11.4)
		camera.look_at(Vector3(-1.0, 3.6, -25.0))
		return
	if mode != "play" or creator_warp_pending:
		if is_instance_valid(ashwood_witness):ashwood_witness.set_active(false)
		if is_instance_valid(woodland_floor):woodland_floor.set_active(false)
		return
	var witness_enabled:bool=campaign.story.simple_knight and not campaign.survival and interior_kind.is_empty() and not _in_demon_realm() and not _in_castle(player_body.position) and Vector2(player_body.position.x-22.,player_body.position.z-35.).length()<240.
	if witness_enabled and not ashwood_build_attempted:
		ashwood_build_attempted=true
		var w=load("res://world/ashwood_witness_v137.gd").new()
		w.name="AshwoodWitness";add_child(w)
		if w.configure(realm):ashwood_witness=w
		else:w.queue_free()
		_release_exploration_warm_range(0,3)
	if is_instance_valid(ashwood_witness):ashwood_witness.tick(dt,player_body.position,camera.global_position,witness_enabled)
	var woodland_enabled:bool=campaign.story.simple_knight and not campaign.survival and interior_kind.is_empty() and not _in_demon_realm() and not _in_castle(player_body.position)
	if woodland_enabled and not is_instance_valid(woodland_floor) and player_body.position.z<10.:
		woodland_floor=load("res://world/story_woodland_floor_v140.gd").new();add_child(woodland_floor);woodland_floor.setup(realm)
		_release_exploration_warm_range(4,4)
	if is_instance_valid(woodland_floor):woodland_floor.tick(dt,player_body.position,woodland_enabled)
	if creator_build:
		battle.creator_allowed = true
		battle.health = battle.max_health
		battle.curse_time = 0.0
	if is_instance_valid(cursed_colossi) and not _in_demon_realm():
		cursed_colossi.update(dt, camera.global_position, realm.day_night)
		if cursed_colossi.active and cursed_colossi.stage != curse_last_stage:
			curse_last_stage = cursed_colossi.stage
			if curse_last_stage in [0, 2, 3, 4]: sound.cue("thunder", cursed_colossi.view_center, 0)
			if curse_last_stage == 0: message = "THE NINETY-DAY CURSE · Colossi awaken";message_timer = 4.0
		elif not cursed_colossi.active: curse_last_stage = -1
	if interior_kind.is_empty() and not _in_demon_realm() and realm.has_method("stream_world_at"): realm.stream_world_at(player_body.position)
	if fall_death_timer > 0.0:
		if is_instance_valid(hero.hero_torch_pose):hero.hero_torch_pose.set_holding(false)
		if is_instance_valid(hero.hero_attention):hero.hero_attention.set_attention(Vector3.ZERO,false)
		fall_death_timer = maxf(0, fall_death_timer - dt)
		if fall_death_timer <= 0.0: _respawn_after_fall()
		else:
			ui.refresh(campaign, battle, death_reason + " · RESPAWNING")
			_update_camera(dt)
		return
	if is_instance_valid(npc_dialogue) and npc_dialogue.is_open() and ui.modal!="dialogue":_close_npc_dialogue()
	if ui.has_method("overlay_open") and ui.overlay_open():
		# World-space route guides belong to active movement, not modal
		# portrait views. A modal returns before the periodic nav update;
		# hide the stale beam here and refresh immediately when closed.
		if is_instance_valid(navigation_marker):navigation_marker.hide()
		last_nav_update=.19
		if ui.modal=="dialogue":
			if is_instance_valid(hero.hero_torch_pose):hero.hero_torch_pose.set_holding(false)
			if is_instance_valid(hero.hero_attention):hero.hero_attention.set_attention(Vector3.ZERO,false)
			var speaking:bool=is_instance_valid(sound) and sound.has_active_dialogue()
			NPCPresentation.tick_dialogue(npc_focused_actor,sound.dialogue_mouth_amount() if speaking else 0.0,dt,speaking,sound.dialogue_playback_time() if speaking else -1.0)
		if ui.modal == "map" and ui.full_map.has_method("set_hostiles"):
			ui.full_map.set_hostiles(battle.enemies if not campaign.chill else [])
			ui.set_story_journal(campaign.story.guided_start and not campaign.chill and not campaign.survival,campaign.goal(),campaign.quest_lore(),campaign.story.witness_count(),campaign.story.oath,3 if campaign.story.simple_knight and campaign.story.guided_start and campaign.quest_id()=="final" else 5)
			ui.set_story_memories(campaign.story.recovered_memories(campaign))
		return
	if is_instance_valid(creator_editor) and creator_editor.flying:
		creator_editor.flight_tick(dt)
		return
	if demo and not demo_reported and demo_timer > 25:
		print("CAPTURE gameplay elapsed=", demo_timer, " hero=", hero.position, " act=", campaign.act, " frames=", frames)
		demo_reported = true
	var d: = input_axis()
	var boat_allowed:bool=campaign.story.simple_knight and not campaign.survival and interior_kind.is_empty() and not _in_demon_realm() and Vector2(player_body.position.x+29.3,player_body.position.z-132.).length()<145.
	if boat_allowed and not moonwake_build_attempted:
		moonwake_build_attempted=true
		var b=load("res://world/moonwake_skiff_v138.gd").new();b.name="MoonwakeSkiff";add_child(b)
		if b.configure(self,load("res://assets/world/moonwake/moonwake_river_skiff.glb")):moonwake=b
		else:b.queue_free()
		_release_exploration_warm_range(5,6)
	var aboard:bool=is_instance_valid(moonwake) and moonwake.tick(dt,d,false)
	var indoors_castle:bool=false
	if aboard:
		sound.update_movement(dt,0.,false,false,false)
		battle.set_guard_input(false)
		if is_instance_valid(hoof_dust):hoof_dust.emitting=false
	else:
		var v: = Vector3(d.x, 0, d.y).rotated(Vector3.UP, smooth_yaw)
		if demo and demo_mode != "intro": v = auto_demo(dt)
		var moving: = v.length() > 0.05
		if resting and moving: _end_rest()
		if resting: v = Vector3.ZERO;moving = false
		_sync_swimming()
		battle.set_guard_input(not swimming and (ui.guard_held or Input.is_key_pressed(KEY_G)))
		dodge=battle.dodge_remaining
		if dodge>0.:
			v=dodge_direction;moving=true
		var sprint: bool = (ui.has_method("sprint_active") and ui.sprint_active()) or Input.is_key_pressed(KEY_CTRL)
		var speed: float = (HORSE_SPRINT if sprint else HORSE_CRUISE) if riding else (SPRINT_SPEED if sprint else WALK_SPEED)
		if not riding: speed *= class_agility
		if aiming: speed *= 0.6
		if battle.guard: speed *= 0.48
		if not riding and not swimming and grounded and dodge<=0.0:speed*=battle.melee_movement_scale()
		if dodge > 0: speed *= lerpf(1.15,1.92,clampf(dodge/.24,0.,1.))
		if swimming: speed = SWIM_FAST if sprint else SWIM_SPEED
		var accr: float = 6.0 if swimming else (12.5 if riding and moving else (18.0 if riding else 20.0))
		velocity = velocity.move_toward(v * speed, dt * accr)
		if moving:
			var desired: = atan2( - v.x, - v.z)
			if not (battle.guard and _face_guided_guard(1.0-exp(-dt*14.))):
				hero.rotation.y = lerp_angle(hero.rotation.y, desired, 1.0 - exp( - dt * (6.8 if riding else 9.0)))
		elif battle.guard:
			_face_guided_guard(1.0-exp(-dt*14.))


		if Vector2(hero.position.x - player_body.position.x, hero.position.z - player_body.position.z).length() > 0.1:
			player_body.position = Vector3(hero.position.x, _floor_y(hero.position) + 0.1, hero.position.z)
			player_body.velocity.y = 0.0
			grounded = true
		_update_mount_collision()
		var horizontal: = velocity if battle.hitstop <= 0 else Vector3.ZERO
		horizontal.y = 0.0
		var proposed: = player_body.position + horizontal * dt
		if not swimming and not riding and horizontal.length_squared()>.000001:
			proposed=battle.resolve_player_enemy_step(player_body.position,proposed)
			horizontal=(proposed-player_body.position)/maxf(.001,dt);horizontal.y=0.
		if not _player_legal_position(proposed):
			if not _player_legal_position(Vector3(proposed.x, proposed.y, player_body.position.z)): horizontal.x = 0.0
			if not _player_legal_position(Vector3(player_body.position.x, proposed.y, proposed.z)): horizontal.z = 0.0
			if not _player_legal_position(player_body.position + horizontal * dt): horizontal = Vector3.ZERO
		player_body.velocity.x = horizontal.x
		player_body.velocity.z = horizontal.z
		if swimming:


			swim_clock += dt
			var surface: = _outdoor_water(player_body.position)
			var next_surface: = _outdoor_water(player_body.position + horizontal * dt)
			var next_depth: = _water_depth(player_body.position + horizontal * dt, next_surface)
			if not is_finite(next_surface) or next_depth < SWIM_EXIT_DEPTH:


				player_body.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
				player_body.floor_snap_length = 0.45
				var bed: = _water_bed(player_body.position + horizontal * dt)
				player_body.velocity.y = clampf((bed + 0.04 - player_body.position.y) * 5.5, -1.0, 2.2)
			else:
				player_body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
				player_body.floor_snap_length = 0.0
				var target: = maxf(next_surface - SWIM_DRAFT, _water_bed(player_body.position + horizontal * dt) + 0.035) + sin(swim_clock * 2.9) * 0.028
				player_body.velocity.y = clampf((target - player_body.position.y) * 7.5, -2.4, 3.0)
		elif riding:


			if mounted_jump_active:
				player_body.velocity.y -= GRAVITY * dt
			else:
				player_body.velocity.y = minf(0.0, player_body.velocity.y) - GRAVITY * dt
				if player_body.is_on_floor(): player_body.velocity.y = - GRAVITY * dt
		elif not player_body.is_on_floor() or player_body.velocity.y > 0: player_body.velocity.y -= GRAVITY * dt
		else: player_body.velocity.y = -0.2
		var before_y: float = player_body.position.y
		var descending_speed:float=-player_body.velocity.y
		player_body.move_and_slide()
		_sync_swimming()
		grounded = player_body.is_on_floor() and not swimming
		if grounded and player_body.velocity.y <= 0.0: mounted_jump_active = false
		if swimming:
			falling = false
			fall_peak_y = player_body.position.y
		elif not grounded:
			if not falling: falling = true;fall_peak_y = before_y
			fall_peak_y = maxf(fall_peak_y, before_y)
			fall_peak_y = maxf(fall_peak_y, player_body.position.y)


			# Moderate falls are evaluated only on impact, never instant death
			# mid-air. Water still cushions a dive; true void loss recovers.
			var ground_reference:float=_ground(player_body.position)
			if not player_body.position.is_finite() or player_body.position.y<minf(-65.0,ground_reference-25.0):
				_die_from_fall()
				return
		elif falling:
			var drop:float=maxf(0.0,fall_peak_y-player_body.position.y)
			falling = false
			fall_peak_y = player_body.position.y
			if _apply_fall_impact(drop):return
			# A real downward-to-ground transition; not teleport, floor snap,
			# horseback, swimming or a climb. No altered movement/damage rules.
			if campaign.story.simple_knight and not campaign.survival and not riding and not resting and drop>=.45 and descending_speed>=2.0:
				sound.grounded_landing(_simple_foot_contact_surface(player_body.global_position),drop)
		else:
			fall_peak_y = player_body.position.y
		var ground: float = _water_bed(player_body.position) if swimming else _floor_y(player_body.position)





		if grounded and player_body.position.y < ground - 0.1 and player_body.position.y > ground - 0.45:
			player_body.position.y = ground + 0.035
		if riding and grounded and player_body.velocity.y > 0.0:
			player_body.velocity.y = 0.0
		jump_height = maxf(0.0, player_body.position.y - ground)
		if grounded or swimming: jump_height = 0.0
		jump_velocity = player_body.velocity.y
		var rider_offset: float = {"swordsman": 0.8, "mage": 0.82, "elf": 0.77, "dwarf": 1.03, "monster": 0.75}.get(current_class, 0.8) if horse.has_skeleton() else 0.58
		hero.position = player_body.position + Vector3.UP * (rider_offset if riding else 0.03)
		hero.foot_plant_enabled=grounded and not riding and not swimming and not resting and dodge<=0.
		if swimming:
			var swim_delta: = player_body.get_position_delta()
			var actual_swim_speed: = Vector2(swim_delta.x, swim_delta.z).length() / maxf(dt, 0.0001)
			if is_instance_valid(swimmer): swimmer.tick(dt, hero, swim_surface, actual_swim_speed, sound.enabled)
		elif resting:
			if hero.rig and hero.rig.is_skeletal(): hero.rig.play_state("rest", 0.0, 0.18)
			hearth_clock += dt
			if hearth_clock > 2.3:
				hearth_clock = 0
				if is_instance_valid(rest_fire): sound.cue("crackle", rest_fire.position + Vector3.UP * 0.5, -14)
		else:
			var gait_delta: = player_body.get_position_delta()
			var gait_speed: = Vector2(gait_delta.x, gait_delta.z).length() / maxf(dt, 0.0001)
			hero.anim(dt, gait_speed > 0.08, 1.0 if sprint or riding else 0.76, riding, gait_speed)
		if not grounded and not swimming and hero.visual and not hero.has_skeleton():
			var lr = hero.pivots.get("Leg_R")
			var ll = hero.pivots.get("Leg_L")
			if lr is Node3D: lr.rotation.x = -0.42
			if ll is Node3D: ll.rotation.x = 0.32

		hero.rotation.z = 0.38 * sin(dodge * 9) if dodge > 0 else 0.0
		if hero.visual and not hero.has_skeleton() and not swimming: hero.visual.rotation.x = (0.35 - dodge) / 0.35 * TAU if dodge > 0 else 0.0
		horse.position = Vector3(hero.position.x, player_body.position.y + 0.03, hero.position.z)
		horse.rotation.y = hero.rotation.y
		var actual_speed: float = Vector2(player_body.velocity.x, player_body.velocity.z).length()
		indoors_castle = _in_castle(player_body.position)
		if indoors_castle and riding:
			riding = false
			rider_capsule.radius = 0.3
			_update_mount_collision()
			horse.hide()
			message = "On foot · Obsidian Castle"
			message_timer = 1.6
		if horse.rig and is_instance_valid(horse.rig.player): horse.rig.player.active = riding
		if riding: horse.anim(dt, moving, 1.5, false, actual_speed)
		if riding:
			horse.visible = not first_person
			horse.rotation.x = lerpf(horse.rotation.x, clampf( - player_body.velocity.y * 0.035, - 0.18, 0.18) if mounted_jump_active else 0.0, clampf(dt * 9.0, 0.0, 1.0))
		else: horse.rotation.x = 0.0
		if is_instance_valid(hero.visual) and hero.has_skeleton() and not swimming:
			hero.visual.rotation.x = lerpf(hero.visual.rotation.x, clampf( - player_body.velocity.y * 0.013, - 0.1, 0.1) if riding and mounted_jump_active else 0.0, clampf(dt * 10.0, 0.0, 1.0))
		if is_instance_valid(mounted_rider):
			if riding: mounted_rider.tick(dt, hero, horse, actual_speed, battle.guard, first_person)
			elif mounted_rider.active: mounted_rider.finish()
		if is_instance_valid(hoof_dust):
			hoof_dust.emitting = riding and grounded and actual_speed > 2.6 and not indoors_castle
			hoof_dust.position = player_body.position + hero.transform.basis.z * 0.68 + Vector3.UP * 0.07
			hoof_dust.rotation.y = hero.rotation.y
		var contact_motion: Vector3 = player_body.get_position_delta()
		var contact_speed: = Vector2(contact_motion.x, contact_motion.z).length() / maxf(dt, 0.0001)
		var step_surface:="default"
		if campaign.story.simple_knight and not campaign.survival and grounded and not resting and not riding and contact_speed>.40 and (sound.movement_timer<=dt or not sound.was_moving or sound.was_riding):
			step_surface=_simple_foot_contact_surface(player_body.global_position)
		sound.update_movement(dt, contact_speed, grounded and not resting, riding, sprint,step_surface)
	battle.update(dt)
	if is_instance_valid(economy): economy.update_nearby(dt)
	if is_instance_valid(survival): survival.update_world(dt)
	if not is_instance_valid(survival) or not survival.active:
		if is_instance_valid(companions) and (not is_instance_valid(sky_waygates) or not sky_waygates.is_visiting()): companions.update_party(dt)
		if is_instance_valid(settlement_life): settlement_life.update_life(dt)
	if not interior_kind.is_empty():
		hearth_clock += dt
		if hearth_clock > 3.0:
			hearth_clock = 0.0
			sound.cue("crackle", hero.position, -23)
		campaign.zone_title = "THORNWICK · " + interior_kind.to_upper()
		if interiors.exit_trigger(interior_kind, hero.position): _leave_interior()
	elif is_instance_valid(sky_waygates) and sky_waygates.is_visiting():
		campaign.zone_title="SKYWARD CITADEL · STUDY"
	else:
		campaign.update(hero.position.z)
		if indoors_castle or (hero.position.z < -190 and hero.position.z > -246 and absf(hero.position.x - realm.path_x(hero.position.z)) < 8.0): campaign.zone_title = "YOUR KEEP · OBSIDIAN HOME"
		elif is_instance_valid(palace) and palace.safe_zone(hero.position): campaign.zone_title = "ROYAL PALACE · SAFE"
		elif is_instance_valid(dark_fortress) and dark_fortress.contains_point(hero.position): campaign.zone_title = "THE DREAD CITADEL"
		elif is_instance_valid(villages) and villages.safe_zone(hero.position): campaign.zone_title = villages.zone_name(hero.position) + " · SAFE"
		elif absf(hero.position.x) > 45 and is_instance_valid(lairs):
			campaign.zone_title = "THE WILDS · DANGER"
			if hero.position.distance_to(lairs.goblin_king_point) < 35: campaign.zone_title = "GOBLIN KING’S DEN · DANGER"
			for i in range(lairs.dragon_points.size()):
				if hero.position.distance_to(lairs.dragon_points[i]) < 45: campaign.zone_title = ["FIRE DRAGON HOLLOW", "FROST DRAGON HOLLOW", "ONYX DRAGON HOLLOW"][mini(i, 2)]
	if is_instance_valid(survival) and survival.active: campaign.zone_title = survival.zone_name(hero.position)
	if _in_demon_realm():
		campaign.zone_title = "DEMON REALM · RETURN PORTAL" if demon_realm.safe_zone(hero.position) else ("DEMON KING ARENA" if hero.position.distance_to(demon_realm.boss_point()) < 21.0 else "DEMON REALM · ASHEN WILDS")
	if riding and hero.position.z > -203 and _near_storm_ascent(hero.position,true) and not campaign.rode_storm:
		campaign.rode_storm = true
		if not campaign.chill and not campaign.survival:
			message = "The storm road remembers your banner. Seek your keep's beacon."
			message_timer = 4.0
			_save_checkpoint(true)
	var closest_npc:Node3D
	var npc_distance:float=4.6
	for npc in npc_actors:
		NPCPresentation.set_animation_active(npc,npc.visible)
		if npc.visible:
			NPCPresentation.idle(npc,dt)
			var distance:float=hero.position.distance_to(npc.position)
			if distance<npc_distance:closest_npc=npc;npc_distance=distance
	for npc in npc_actors:NPCPresentation.label_update(npc,hero.position,npc==closest_npc and not interior_kind.is_empty())
	if is_instance_valid(realm.alchemist):
		var close_alchemist:bool=interior_kind.is_empty() and hero.position.distance_to(realm.alchemist.position)<28.0
		NPCPresentation.set_animation_active(realm.alchemist,close_alchemist)
		if close_alchemist:NPCPresentation.idle(realm.alchemist,dt)
		NPCPresentation.label_update(realm.alchemist,hero.position,close_alchemist)
	for card in riel_cards:
		if not card.is_visible_in_tree(): continue
		var t: float = elapsed * 1.5 + float(card.get_meta("phase", 0.0))
		card.position = Vector3(cos(t) * 0.46, 1.03 + sin(t * 2.0) * 0.12, sin(t) * 0.46)
		card.rotation.y = t
	if is_instance_valid(gnome):
		gnome.visible = hero.position.distance_to(gnome.position) < 28.0
		NPCPresentation.set_animation_active(gnome,gnome.visible)
		if gnome.visible:NPCPresentation.idle(gnome,dt)
		NPCPresentation.label_update(gnome,hero.position,interior_kind.is_empty() and gnome.visible)
	arc.visible = battle.arc_timer > 0
	if arc.visible:
		arc.position = hero.position + Vector3.UP * 1.05
		arc.rotation.y = hero.rotation.y + sin(battle.arc_timer * 12) * 0.8
	if is_instance_valid(guided_sigil_visual):
		var guided_seal:bool=campaign.story.guided_start and not campaign.chill and not campaign.survival
		guided_sigil_visual.visible=guided_seal
		sigil_marker.mesh=null if guided_seal else legacy_sigil_mesh
	sigil_marker.visible = not campaign.chill and not campaign.survival and campaign.fiend and not campaign.sigil and interior_kind.is_empty()
	var sigil_near: bool = hero.position.distance_to(sigil_marker.position) < 4
	if sigil_marker.visible and sigil_near:
		campaign.sigil = true
		sigil_marker.hide()
		message = "SIGIL OF IRON · The royal seal bears Aurelian’s mark."
		message_timer = 4
		_save_checkpoint(true)
		sound.cue("coin", hero.position)

	_update_debt_patch()
	var storm:bool=_near_storm_ascent(hero.position,false)
	rain.emitting = storm
	rain.position = hero.position + Vector3(0, 7, 0)
	if storm:
		storm_clock += dt
		if storm_clock > 4.3:
			storm_clock = 0
			lightning = 0.2
			get_tree().create_timer(0.85).timeout.connect( func(): sound.cue("thunder", hero.position, 2))
	lightning = maxf(0, lightning - dt)
	realm.storm_light.light_energy = lightning * 18
	_update_camera(dt)
	_update_hero_exploration()
	# Keep the map route, but do not project a gold column through a
	# close locked enemy during guided combat. Restore promptly on unlock.
	var hide_duel_guide:bool=campaign.story.guided_start and not campaign.chill and not campaign.survival and not ui.has_waypoint() and not riding and is_instance_valid(lock_target) and not lock_target.dead and hero.position.distance_to(lock_target.position)<4.6
	if hide_duel_guide!=guided_duel_guide_hidden:
		guided_duel_guide_hidden=hide_duel_guide
		last_nav_update=.19
	if hide_duel_guide:navigation_marker.hide()
	last_nav_update += dt
	if last_nav_update > 0.18 and ui.has_method("set_navigation"):
		last_nav_update = 0.0
		var goal_z: float = hero.position.z if campaign.chill else campaign.objective_z()
		var goal_pos: = hero.position if campaign.chill else Vector3(realm.path_x(goal_z), realm.road_y(goal_z), goal_z)
		var local_story_pin:Vector3=Vector3.INF
		if not campaign.chill and not campaign.survival and campaign.mission_step() == 1:
			goal_pos = interiors.exit_spawn("tavern")
			if interior_kind == "tavern":
				for pin in interiors.interaction_pins("tavern"):
					if str(pin.id) == ("tavernkeep" if not campaign.tavernkeeper else "riel"):
						local_story_pin = pin.position
						break
		elif not campaign.chill:
			if campaign.mission_step() == 2:
				var target: Node3D = battle.objective_enemy()
				if is_instance_valid(target): goal_pos = target.position
			elif not campaign.beacon: goal_pos = beacon.position if campaign.rode_storm else goal_pos
			elif not campaign.all_lords_defeated():
				var lord: Node3D = battle.objective_enemy()
				if is_instance_valid(lord): goal_pos = lord.position
			else: goal_pos = beacon.position


			if battle.has_method("story_destination"):
				var story_destination: Vector3 = battle.story_destination()
				if story_destination.is_finite(): goal_pos = story_destination
		var debt_target:Dictionary=_debt_navigation()
		if not debt_target.is_empty():
			goal_pos=debt_target.position
			local_story_pin=debt_target.get("local",Vector3.INF)
		var testimony_target:Dictionary=_witness_navigation()
		if not testimony_target.is_empty():
			goal_pos=testimony_target.position
			local_story_pin=testimony_target.get("local",Vector3.INF)
		if campaign.story.awakening_stage==1:
			goal_pos=hero.position;local_story_pin=Vector3.INF
		if is_instance_valid(survival) and survival.active:
			goal_pos = survival.target_position()
			ui.set_survival_map(true,survival.map_encounter_pins())
		else:
			if ui.full_map.survival_map:ui.set_survival_map(false,[])
			if campaign.quest_id()=="complete":goal_pos=hero.position
		if _in_demon_realm():
			if not demon_realm.contains(goal_pos): goal_pos = demon_realm.return_point()
			ui.set_navigation(hero.position, goal_pos, demon_realm, hero.rotation.y)
		else:
			ui.set_navigation(interiors.exit_spawn(interior_kind) if not interior_kind.is_empty() else hero.position, goal_pos, realm, hero.rotation.y)
		if ui.has_method("has_waypoint") and ui.has_waypoint(): goal_pos = ui.get_waypoint()
		navigation_marker.position = local_story_pin if local_story_pin.is_finite() else goal_pos
		navigation_marker.visible = campaign.story.awakening_stage!=1 and not hide_duel_guide and not ui.overlay_open() and ((local_story_pin.is_finite() and hero.position.distance_to(local_story_pin)>3.5) or (interior_kind.is_empty() and (not campaign.chill or ui.has_waypoint()) and hero.position.distance_to(goal_pos)>2.0 and hero.position.distance_to(goal_pos)<85.0))
	message_timer = maxf(0, message_timer - dt)
	# A native map/waygate teleport can move out of Thornwick before the
	# initial welcome fades. Never present a false safe-zone banner in combat.
	if message_timer>0.0 and message=="Thornwick Hamlet · SAFE ZONE" and not battle._safe(hero.position):
		message_timer=0.0



	if battle.health <= 0:
		_die_from_fall("FELL IN BATTLE")
		return
	hud_clock += dt
	if hud_clock < 0.065: return
	hud_clock = 0.0
	var hint: = ""
	var door = {} if is_instance_valid(survival) and survival.active else _near_door()
	var merchant: = _nearest_merchant()
	var near_interaction: = false
	if _in_demon_realm():
		if resting:
			near_interaction=true;hint="TALK · STAND UP"
		elif is_instance_valid(_near_bonfire()):
			near_interaction=true;hint="TALK · REST AT ASHEN REFUGE"
		else:
			near_interaction=demon_realm.near_return(hero.position)
			hint="TALK · RETURN TO OBSIDIAN CASTLE" if near_interaction else ("DEMON REALM · SAFE REFUGE" if demon_realm.safe_zone(hero.position) else "DEMON REALM · DANGER")
	elif _near_demon_portal():
		near_interaction = true
		hint = "TALK · ENTER DEMON REALM"
	elif not interior_kind.is_empty():
		var near = _near_interior_pin()
		near_interaction = not near.is_empty() or interiors.exit_trigger(interior_kind, hero.position)
		hint = "TALK · " + str(near.get("title", "Exit through doorway")) if not near.is_empty() else "Exit through the doorway"
	elif _near_debt_patch(): hint = "TALK · RECOVER IVO’S COAT PATCH"
	elif resting: hint = "TALK · STAND UP · Drag camera to watch the sky"
	elif is_instance_valid(_near_bonfire()): hint = "TALK · SIT AND REST AT BONFIRE"
	elif not door.is_empty():
		near_interaction = true
		hint = "TALK · ENTER " + str(door.title)
	elif not merchant.is_empty(): hint = "TALK · " + str(merchant.name)
	elif is_instance_valid(sky_waygates) and not sky_waygates.context().is_empty():hint=sky_waygates.context();near_interaction=true
	elif hero.position.distance_to(beacon.position) < 5: hint = "TALK · LIGHT ECLIPSE BEACON"
	elif indoors_castle: hint = "YOUR KEEP · Safe to rest and explore."
	elif realm.alchemist and hero.position.distance_to(realm.alchemist.position) < 5.5: hint = "TALK · Thornwick alchemist"
	elif is_instance_valid(gnome) and hero.position.distance_to(gnome.position) < 3.5: hint = "TALK · Ivo, returned soldier"
	elif is_instance_valid(villages) and villages.safe_zone(hero.position): hint = "SAFE ZONE · " + villages.zone_name(hero.position)
	elif battle._safe(hero.position): hint = "SAFE ZONE"
	elif storm: hint = "STORM ASCENT · Follow the winding road"
	elif hero.position.z < -48 and hero.position.z > -76 and absf(hero.position.x-realm.path_x(hero.position.z))<35. and absf(hero.position.y-realm.road_y(hero.position.z))<12. and (not is_instance_valid(sky_waygates) or not sky_waygates.is_visiting()): hint = "GUARD / PARRY to return incoming fireballs"
	if hint.begins_with("TALK"): near_interaction = true
	if interior_kind.is_empty() and hero.position.z < -172 and hero.position.z > -203 and absf(hero.position.x - realm.path_x(hero.position.z)) < 15.0 and not near_interaction:
		hint = "OBSIDIAN HOME · Your private keep lies ahead."
	if swimming:
		near_interaction = false
		hint = "SWIMMING · Steer with joystick · Swim toward shore"
	var boat_hint:String=moonwake.context() if is_instance_valid(moonwake) else ""
	if not boat_hint.is_empty():near_interaction=true;hint=boat_hint
	if ui.has_method("set_context_controls"): ui.set_context_controls(near_interaction, not interior_kind.is_empty() or indoors_castle or resting or swimming or aboard)
	if ui.has_method("set_resting"): ui.set_resting(resting or aboard)
	if ui.has_method("set_aiming"): ui.set_aiming(aiming)
	if battle.curse_time > 0.0 and hint.is_empty(): hint = "CURSED · Riel can cleanse the shadow"
	if battle.feedback_time > 0: hint = battle.feedback
	if message_timer > 0: hint = message
	ui.set_sword_ready(hero.fallen_ready_visual,hero.sword_sheathed)
	ui.refresh(campaign, battle, hint)
	if is_instance_valid(realm.day_night): ui.set_world_clock(realm.day_night.get_hour(), realm.day_night.get_phase_name())
	if ui.has_method("set_progress_level"): ui.set_progress_level(battle.player_level, battle.experience, battle.party_capacity())
	if ui.has_method("set_flasks"): ui.set_flasks(battle.flasks)
	for i in range(3):
		if ui.has_method("set_skill_state"): ui.set_skill_state("skill" + str(i + 1), battle.skill_cd[i] / battle.SKILL_MAX[i])


func _exit_tree() -> void :
	if is_instance_valid(battle):
		battle.campaign = null
	campaign = null

func _make_view_weapon() -> void :
	if is_instance_valid(hero.visual) and hero.visual.scene_file_path.contains("/player_v22/"):
		var exact:Node3D=preload("res://combat/weapon_geometry_v22.gd").build(hero,current_class)
		if is_instance_valid(exact):
			view_weapon=exact;camera.add_child(view_weapon)
			view_weapon.scale=Vector3.ONE*1.0
			view_weapon.hide();return
	if current_class == "dwarf":

		view_weapon = Node3D.new()
		camera.add_child(view_weapon)
		var grip: = MeshInstance3D.new()
		var handle: = CylinderMesh.new()
		handle.top_radius = 0.045;handle.bottom_radius = 0.045;handle.height = 0.92
		grip.mesh = handle
		grip.position.y = 0.24
		var wood: = StandardMaterial3D.new();wood.albedo_color = Color("#21140e")
		grip.material_override = wood;view_weapon.add_child(grip)
		var head: = MeshInstance3D.new()
		var block: = BoxMesh.new();block.size = Vector3(0.5, 0.31, 0.25);head.mesh = block
		head.position.y = 0.64
		var steel: = StandardMaterial3D.new();steel.albedo_color = Color("#535766");steel.metallic = 0.65;steel.roughness = 0.58
		head.material_override = steel;view_weapon.add_child(head)
		view_weapon.position = Vector3(0.55, - 0.68, -1.05)
		view_weapon.rotation_degrees = Vector3(-15, -22, -32)
		view_weapon.scale = Vector3.ONE * 0.72
		view_weapon.hide()
		return
	if ResourceLoader.exists("res://assets/actors/greatsword_fpp.glb"):
		view_weapon = load("res://assets/actors/greatsword_fpp.glb").instantiate()
		camera.add_child(view_weapon)
		view_weapon.position = Vector3(0.55, -0.68, -1.05)
		view_weapon.rotation_degrees = Vector3(-15, -22, -32)
		view_weapon.scale = Vector3.ONE * 0.48
		view_weapon.hide()
		return
	if not hero.visual: return
	var sword = hero.visual.find_child("Sword", true, false)
	var temp: Node3D
	if not sword:
		temp = load("res://assets/actors/hero.glb").instantiate()
		sword = temp.find_child("Sword", true, false)
	if sword is Node3D:
		view_weapon = sword.duplicate()
		camera.add_child(view_weapon)
		view_weapon.position = Vector3(0.53, -0.68, -1.05)
		view_weapon.rotation_degrees = Vector3(-15, -22, -32)
		view_weapon.scale = Vector3.ONE * 0.72
		view_weapon.hide()
	if is_instance_valid(temp): temp.free()

func _clip_camera(pivot: Vector3, desired: Vector3) -> Vector3:
	var motion: = desired - pivot
	if motion.length() < 0.1: return desired
	var space: = get_world_3d().direct_space_state
	var query: = PhysicsRayQueryParameters3D.create(pivot, desired, CAMERA_MASK)
	var ray: = space.intersect_ray(query)
	var fraction: = 1.0
	if not ray.is_empty():
		fraction = clampf((pivot.distance_to(ray.position) - CAMERA_CLEARANCE) / motion.length(), 0.04, 1.0)
	var shape_query: = PhysicsShapeQueryParameters3D.new()
	shape_query.shape = camera_probe
	shape_query.transform = Transform3D(Basis.IDENTITY, pivot)
	shape_query.motion = motion
	shape_query.collision_mask = CAMERA_MASK
	shape_query.collide_with_areas = false
	shape_query.collide_with_bodies = true
	var result: = space.cast_motion(shape_query)
	if result.size() >= 2:
		fraction = minf(fraction, maxf(0.04, result[0] - CAMERA_CLEARANCE / motion.length()))
	return pivot + motion * fraction

func _clip_combat_shoulder(origin:Vector3,desired:Vector3)->Vector3:
	var motion:=desired-origin
	if motion.length()<.10:return desired
	var space:=get_world_3d().direct_space_state
	var shape_query:=PhysicsShapeQueryParameters3D.new()
	shape_query.shape=camera_probe
	shape_query.transform=Transform3D(Basis.IDENTITY,origin)
	shape_query.motion=motion;shape_query.collision_mask=CAMERA_MASK
	shape_query.collide_with_areas=false;shape_query.collide_with_bodies=true
	var result:=space.cast_motion(shape_query)
	var fraction:=1.0
	if result.size()>=2 and result[0]<.999:fraction=clampf(result[0]-.03/motion.length(),0.,1.)
	var ray:=space.intersect_ray(PhysicsRayQueryParameters3D.create(origin,desired,CAMERA_MASK))
	if not ray.is_empty():fraction=minf(fraction,clampf((origin.distance_to(ray.position)-CAMERA_CLEARANCE)/motion.length(),0.,1.))
	return origin+motion*fraction

# Ground-enemy boom avoidance only; walls always retain their physical
# clip. Offsets are camera-only, never alter player yaw, input or aim.
func _camera_boom_direction(yaw:float,vertical:float,offset:Vector2)->Vector3:
	var v:=clampf(vertical+offset.y,-1.02,.34)
	return Vector3(0,sin(v),-cos(v)).rotated(Vector3.UP,yaw+offset.x).normalized()

func _camera_boom_clearance(origin:Vector3,boom:Vector3,distance:float)->Vector2:
	var clipped:=_clip_camera(origin,origin-boom*distance)
	var physical:=maxf(.06,origin.distance_to(clipped))
	return Vector2(physical,minf(physical,battle.camera_enemy_clearance(origin,clipped)))

func _choose_camera_escape(origin:Vector3,yaw:float,vertical:float,distance:float,base:Vector2)->Vector2:
	# The normal boom has priority unless a live actor, not a wall,
	# actually obstructs the view. No extra sweeps in ordinary traversal.
	if base.y>=minf(distance-.12,2.15) or base.x-base.y<.24:
		return Vector2.ZERO
	var options:Array[Vector2]=[Vector2.ZERO,Vector2(0,-.45),Vector2(-.42,-.12),Vector2(.42,-.12),Vector2(-.50,-.39),Vector2(.50,-.39)]
	var selected:=camera_avoid_choice
	var current:=_camera_boom_clearance(origin,_camera_boom_direction(yaw,vertical,selected),distance).y
	# Once a stable escape reaches the full physically available boom,
	# avoid resampling all alternatives on every combat frame.
	if selected!=Vector2.ZERO and current>=minf(distance,base.x)-.12:return selected
	var best:=current-selected.length()*.24
	for offset in options:
		if offset==selected:continue
		var clear:=base.y if offset==Vector2.ZERO else _camera_boom_clearance(origin,_camera_boom_direction(yaw,vertical,offset),distance).y
		var score:=clear-offset.length()*.24
		# Hysteresis prevents left/right oscillation as a creature walks.
		if score>best+.24:
			best=score
			selected=offset
	return selected

# The original free-facing guard is retained in legacy modes. In the
# guided route, a held shield tracks the lock and remains facing the
# attacker while the player steps backward or sideways, not the joystick.
func _face_guided_guard(weight:float)->bool:
	if not campaign.story.guided_start or campaign.survival or campaign.chill or riding or swimming or resting:return false
	var target_yaw:float=hero.rotation.y
	if is_instance_valid(lock_target) and not lock_target.dead and hero.position.distance_to(lock_target.position)<8.:
		var facing:Vector3=lock_target.position-hero.position;facing.y=0.
		if facing.length_squared()<=.01:return false
		target_yaw=atan2(-facing.x,-facing.z)
	elif first_person:target_yaw=camera_yaw
	else:return false
	hero.rotation.y=lerp_angle(hero.rotation.y,target_yaw,clampf(weight,0.,1.))
	return true

func _update_hero_exploration()->void:
	if not is_instance_valid(hero) or not hero.fallen_ready_visual:return
	var free_foot:bool=not (is_instance_valid(moonwake) and moonwake.onboard) and not first_person and not riding and not swimming and not resting and not battle.guard and dodge<=0. and battle.melee_phase()<0. and battle.ranged_phase()<0. and fall_death_timer<=0. and battle.health>0.
	if is_instance_valid(hero.hero_attention):
		hero.hero_attention.set_attention(-camera.global_basis.z,free_foot)
	if is_instance_valid(hero.hero_torch_pose):
		var can_hold:bool=free_foot and not hero.rig.action_locked and hero.rig.current_state in ["idle","walk","run","ready"]
		hero.hero_torch_pose.set_holding(torch_wanted and can_hold)

# The authored Demon King is more than ten metres tall and lacks the
# procedural visual_height tag. Measure its original imported pose once
# per locked actor, never scan meshes on each frame.
func _king_camera_original_height(actor:Node3D)->float:
	if not is_instance_valid(actor) or not is_instance_valid(actor.visual):return 6.0
	var identity:int=actor.get_instance_id()
	if identity!=king_camera_actor_id:
		king_camera_actor_id=identity
		var upper:=0.0
		for mesh:MeshInstance3D in actor.visual.find_children("*","MeshInstance3D",true,false):
			if not mesh.is_visible_in_tree() or mesh.mesh==null:continue
			var bounds:AABB=mesh.global_transform*mesh.get_aabb()
			upper=maxf(upper,bounds.end.y-actor.global_position.y)
		king_camera_height=clampf(maxf(upper,float(actor.get_meta("visual_height",0.0))),4.0,15.0)
	return king_camera_height

func _update_camera(dt: float) -> void :
	if is_instance_valid(lock_target):
		if lock_target.dead or hero.position.distance_to(lock_target.position) > 36.0:
			lock_target = null
			if ui.has_method("set_locked"): ui.set_locked(false)
		else:
			var toward: Vector3 = (lock_target.position + Vector3.UP * 1.2) - (hero.position + Vector3.UP * 1.55)
			camera_yaw = atan2( - toward.x, - toward.z)
			pitch = clampf(atan2(toward.y, Vector2(toward.x, toward.z).length()), deg_to_rad(-65), deg_to_rad(65))
	smooth_yaw = lerp_angle(smooth_yaw, camera_yaw, 1.0 - exp( - dt * 15.0))
	smooth_pitch = lerpf(smooth_pitch, pitch, 1.0 - exp( - dt * 15.0))
	var dir: = Vector3(0, sin(smooth_pitch), - cos(smooth_pitch)).rotated(Vector3.UP, smooth_yaw).normalized()
	var right: = Vector3.RIGHT.rotated(Vector3.UP, smooth_yaw)
	var pivot: = hero.position + Vector3.UP * (1.05 if resting else (1.63 if not riding else 1.52))
	if swimming:
		pivot.y = swim_surface + (0.5 if first_person else 0.53)
		if is_instance_valid(swimmer): pivot += ( - hero.global_basis.z.normalized()) * swimmer.lean * 0.68
	if hero.visual: hero.visual.visible = not first_person
	if is_instance_valid(view_weapon):
		if not is_instance_valid(fpp_melee) or fpp_melee.weapon!=view_weapon:
			if is_instance_valid(fpp_melee):fpp_melee.queue_free()
			fpp_melee=preload("res://combat/first_person_melee_v22.gd").new();camera.add_child(fpp_melee)
			fpp_melee.setup(view_weapon,current_class,hero)
		var drinking:bool=first_person and is_instance_valid(economy) and is_instance_valid(economy.drink_presentation) and economy.drink_presentation.active
		if drinking:
			view_weapon.hide();fpp_melee.show();economy.drink_presentation.refresh_camera_drink()
		else:
			view_weapon.visible=first_person and not swimming and not hero.sword_sheathed and (current_class in ["swordsman","dwarf","monster"] or view_weapon.has_meta("authored_weapon"))
			fpp_melee.visible=view_weapon.visible
			if view_weapon.visible:fpp_melee.tick(battle.melee_phase(),battle.melee_mode,riding,velocity.length(),elapsed,battle.guard,battle.ranged_phase(),dt)

	if first_person:
		party_camera_blend=0.;beast_camera_blend=0.;story_duel_camera_blend=0.;king_camera_blend=0.;camera.fov=68.
		camera_avoid_offset=Vector2.ZERO
		camera_avoid_choice=Vector2.ZERO
		if riding:

			var base: Vector3 = player_body.position + Vector3.UP * 2.95
			var neck: Vector3 = base + ( - hero.transform.basis.z) * 0.38
			pivot = _clip_camera(base, neck)
		camera_arm.global_position = pivot
		camera_arm.look_at(pivot + dir)
		camera_arm.spring_length = 0.0
		camera.position = Vector3.ZERO
		var attack_roll:float=0.
		if battle.melee_phase()>=0.0:
			attack_roll=sin(battle.melee_phase()*PI)*battle.melee_side*.028
		camera.rotation = Vector3(-battle.shake*.016,0.,attack_roll)
		return
	var close_combat:bool=not riding and not swimming and not resting and (battle.melee_phase()>=0. or battle.ranged_phase()>=0. or battle.guard or (is_instance_valid(lock_target) and not lock_target.dead))
	combat_camera_blend=lerpf(combat_camera_blend,1.0 if close_combat else 0.0,1.-exp(-dt*5.2))
	# Wider exploration, restrained closer combat shoulder framing. The
	# same physics clipping probe below still protects against walls.
	var party_view:=false
	if is_instance_valid(companions) and companions.hero_party and companions.active_count()>0 and not riding and not swimming and not resting and not aiming:
		var boss:Node3D=battle.nearest_boss(38.)
		party_view=is_instance_valid(boss) and battle._is_dragon(boss)
	party_camera_blend=lerpf(party_camera_blend,1.0 if party_view else 0.,1.-exp(-dt*4.))
	# Pull back only for the four-origin dragon encounter; keep the same
	# physical wall/actor clip and existing manual/locked direction.
	# The normal tight combat camera can hide a low wolf's face behind the
	# Knight's torso. Keep the player's exact aim, but smoothly offset the
	# shoulder and lift slightly during a close long-bodied beast fight.
	var beast_view:=false
	if close_combat and not aiming and not party_view:
		var target:Node3D=battle.nearest(4.0)
		if is_instance_valid(target) and battle._long_ground_beast(target):
			var target_dir:Vector3=target.position-hero.position;target_dir.y=0.
			var view_forward:=Vector3(dir.x,0.,dir.z).normalized()
			beast_view=not target_dir.is_zero_approx() and target_dir.normalized().dot(view_forward)>.12
	beast_camera_blend=lerpf(beast_camera_blend,1.0 if beast_view else 0.0,1.-exp(-dt*5.2))
	if riding or swimming or resting or aiming:beast_camera_blend=0.
	# Close guided-story humanoid duels should show both bodies instead of
	# burying the opponent directly behind the player's back and cloak.
	# This does not change input, auto-aim, lock direction or original modes.
	# Cinematic framing only for the actual guided story Demon King lock.
	# Do not change the player's yaw, pitch, lock, guard or aiming controls.
	var king_view:bool=campaign.story.guided_start and not campaign.chill and not campaign.survival and close_combat and not aiming and not party_view and is_instance_valid(lock_target) and not lock_target.dead and lock_target.kind=="demon_king" and bool(lock_target.get_meta("story_objective",false))
	if king_view:_king_camera_original_height(lock_target)
	king_camera_blend=lerpf(king_camera_blend,1.0 if king_view else 0.0,1.-exp(-dt*5.2))
	if riding or swimming or resting or aiming:king_camera_blend=0.
	var story_duel:bool=campaign.story.guided_start and not campaign.chill and not campaign.survival and close_combat and not aiming and not party_view and not beast_view and is_instance_valid(lock_target) and not lock_target.dead and hero.position.distance_to(lock_target.position)<4.6 and not battle._long_ground_beast(lock_target) and not battle._is_dragon(lock_target) and not king_view
	story_duel_camera_blend=lerpf(story_duel_camera_blend,1.0 if story_duel else 0.0,1.-exp(-dt*5.2))
	if riding or swimming or resting or aiming:story_duel_camera_blend=0.
	var boat_view:bool=is_instance_valid(moonwake) and moonwake.onboard
	var distance:float=5.8 if boat_view else (4.6 if riding else (2.3 if aiming else lerpf(3.15,2.68,combat_camera_blend)))
	distance=lerpf(distance,2.95,story_duel_camera_blend)
	distance=lerpf(distance,3.52,beast_camera_blend)
	distance=lerpf(distance,7.3,party_camera_blend)
	distance=lerpf(distance,clampf(king_camera_height*.60,4.8,7.4),king_camera_blend)
	camera.fov=lerpf(lerpf(lerpf(68.,70.,story_duel_camera_blend),70.,beast_camera_blend),74.,party_camera_blend)
	var shoulder:float=lerpf(lerpf(lerpf(lerpf(.48,.37,combat_camera_blend),1.30,story_duel_camera_blend),1.18,beast_camera_blend),.20,party_camera_blend)
	shoulder=lerpf(shoulder,.15,king_camera_blend)
	camera.fov=lerpf(camera.fov,82.,king_camera_blend)
	var arm_pivot: = pivot + right * (0.12 if swimming else (0.3 if resting else shoulder)) + Vector3.UP * ((0.58 if resting else 0.12)+.14*story_duel_camera_blend+.28*beast_camera_blend+.72*party_camera_blend+.62*king_camera_blend)
	# Clip the new lateral pivot itself before sweeping the boom. The
	# sphere cast already includes radius; leave clear lateral travel intact.
	if beast_camera_blend>.02 or story_duel_camera_blend>.02 or king_camera_blend>.02:arm_pivot=_clip_combat_shoulder(pivot,arm_pivot)
	if boat_view:arm_pivot=pivot+Vector3.UP*.65
	arm_pivot += right * sin(elapsed * 38) * battle.shake * 0.07
	if grounded and velocity.length() > 0.1: arm_pivot.y += sin(elapsed * (11.0 if riding else 7.0)) * 0.022
	camera_arm.global_position = arm_pivot
	var boom_pitch: = clampf(smooth_pitch, - 0.85, 0.19 if resting else 0.28)
	boom_pitch=lerpf(boom_pitch,-.24,king_camera_blend)
	var base_boom:=_camera_boom_direction(smooth_yaw,boom_pitch,Vector2.ZERO)
	var base_clear:=_camera_boom_clearance(arm_pivot,base_boom,distance)
	camera_avoid_choice=_choose_camera_escape(arm_pivot,smooth_yaw,boom_pitch,distance,base_clear) if not riding and not swimming and not resting and not aiming else Vector2.ZERO
	var avoid_rate:=18.0 if camera_avoid_choice.length_squared()>.01 else 5.0
	camera_avoid_offset=camera_avoid_offset.lerp(camera_avoid_choice,1.-exp(-dt*avoid_rate))
	if camera_avoid_offset.length_squared()<.00004:camera_avoid_offset=Vector2.ZERO
	var boom_dir:=_camera_boom_direction(smooth_yaw,boom_pitch,camera_avoid_offset)
	camera_arm.look_at(arm_pivot+boom_dir)
	var available:float=base_clear.y if camera_avoid_offset==Vector2.ZERO else _camera_boom_clearance(arm_pivot,boom_dir,distance).y
	camera_safe_length=minf(available,lerpf(camera_safe_length,available,1.0-exp(-dt*10.0)))
	camera_arm.spring_length=camera_safe_length
	camera.position=Vector3(0,0,camera_safe_length)
	# Preserve exact manual and locked viewing direction as the boom
	# moves around the actor. Neither the viewport nor input yaw jumps.
	var display_dir:Vector3=dir
	if king_view and king_camera_blend>.001:
		# Fit the actual crown and the player's body into the vertical view
		# from the physically clipped camera position. This is presentation
		# pitch only; original input yaw and lock pitch stay untouched.
		var eye:Vector3=camera.global_position
		var upper:Vector3=lock_target.position+Vector3.UP*king_camera_height
		var lower:Vector3=hero.position+Vector3.UP*.35
		var u:Vector3=upper-eye;var l:Vector3=lower-eye
		var up_pitch:=atan2(u.y,Vector2(u.x,u.z).length())
		var low_pitch:=atan2(l.y,Vector2(l.x,l.z).length())
		king_camera_frame_pitch=clampf((up_pitch+low_pitch)*.5,-.65,.95)
		var visible_span:float=rad_to_deg(absf(up_pitch-low_pitch))+14.
		camera.fov=lerpf(camera.fov,clampf(visible_span,82.,98.),king_camera_blend)
	if king_camera_blend>.001:
		var render_pitch:float=lerpf(smooth_pitch,king_camera_frame_pitch,king_camera_blend)
		display_dir=Vector3(0,sin(render_pitch),-cos(render_pitch)).rotated(Vector3.UP,smooth_yaw).normalized()
	camera.basis=camera_arm.global_basis.inverse()*Basis.looking_at(display_dir,Vector3.UP)

	if hero.visual and camera_safe_length < 1.15: hero.visual.hide()

func _make_physics_floor() -> void :
	if not realm.terrain_mesh: return
	var floor_body: = StaticBody3D.new()
	floor_body.name = "TerrainPhysicsFloor"
	floor_body.collision_layer = 1 | CAMERA_MASK | GROUND_MASK
	floor_body.collision_mask = 0
	var shape: ConcavePolygonShape3D = realm.terrain_mesh.mesh.create_trimesh_shape()
	shape.backface_collision = true
	var collider: = CollisionShape3D.new()
	collider.shape = shape
	floor_body.add_child(collider)
	realm.add_child(floor_body)

func _make_player_body() -> void :
	player_body = CharacterBody3D.new()
	player_body.name = "RiderAndWarhorsePhysics"
	player_body.collision_layer = 1
	player_body.collision_mask = 1
	player_body.floor_snap_length = 0.45
	player_body.floor_max_angle = deg_to_rad(50)
	player_body.max_slides = 5
	rider_capsule = CapsuleShape3D.new()
	rider_capsule.radius = 0.3
	rider_capsule.height = 1.65
	var collider: = CollisionShape3D.new()
	collider.shape = rider_capsule
	collider.position.y = 0.825
	player_body.add_child(collider)



	mounted_body_collider = CollisionShape3D.new()
	mounted_body_collider.name = "WarhorseHull"
	var horse_hull: = CapsuleShape3D.new()
	horse_hull.radius = 0.47
	horse_hull.height = 2.68
	mounted_body_collider.shape = horse_hull
	mounted_body_collider.position = Vector3(0, 1.04, - 0.26)
	mounted_body_collider.rotation.x = PI * 0.5
	mounted_body_collider.disabled = true
	player_body.add_child(mounted_body_collider)
	add_child(player_body)
	player_body.position = hero.position + Vector3.UP * 0.1
	swimmer = SwimMotion.new()
	swimmer.name = "PlayerSwimMotion"
	add_child(swimmer)
	mounted_rider = MountedRider.new()
	add_child(mounted_rider)
	mounted_rider.configure(self)
	hero.mounted_driver = mounted_rider

func _update_mount_collision() -> void :
	if not riding and is_instance_valid(mounted_rider) and mounted_rider.active: mounted_rider.finish()
	if not is_instance_valid(rider_capsule): return
	var desired_radius:float = 0.5 if riding else 0.3
	if not is_equal_approx(rider_capsule.radius,desired_radius):rider_capsule.radius=desired_radius
	if not is_instance_valid(mounted_body_collider): return
	if mounted_body_collider.disabled == riding: mounted_body_collider.disabled = not riding
	if riding:
		var yaw: float = hero.rotation.y
		mounted_body_collider.position = Vector3(0, 1.04, 0) + Vector3(0, 0, - 0.26).rotated(Vector3.UP, yaw)
		mounted_body_collider.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5)

func _outdoor_water(p: Vector3) -> float:
	if _in_demon_realm() or not interior_kind.is_empty() or _in_castle(p): return NAN
	if realm.has_method("water_surface_at"): return float(realm.water_surface_at(p.x, p.z))

	return realm.MOON_LAKE_LEVEL if realm.lake_water_contains(p.x, p.z) else NAN

func _water_bed(p: Vector3) -> float:
	return float(realm.water_bed_at(p.x, p.z)) if realm.has_method("water_bed_at") else float(realm.height_at(p.x, p.z))

func _water_depth(p: Vector3, surface: float) -> float:
	return maxf(0.0, surface - _water_bed(p)) if is_finite(surface) else 0.0

func _player_legal_position(p: Vector3) -> bool:
	if _legal_position(p): return true
	if Traversal.structural_support(self,p): return true
	if _in_demon_realm() or not interior_kind.is_empty() or _in_castle(p): return false


	var surface: = _outdoor_water(p)
	if is_finite(surface) and absf(p.y - surface) < 2.1: return true
	if swimming and is_finite(swim_surface) and not is_finite(surface):

		return _water_bed(p) < swim_surface + 0.7 and _water_bed(p) > swim_surface - 0.3
	return false

func _sync_swimming() -> void :
	var p: = player_body.position
	var surface: = _outdoor_water(p)
	var depth: = _water_depth(p, surface)


	if riding and is_finite(surface) and depth > 0.46 and p.y < surface + 0.36:
		riding = false
		horse.hide()
		mounted_jump_active = false
		_update_mount_collision()
		velocity = velocity.limit_length(SWIM_FAST)
		player_body.velocity.y = clampf(player_body.velocity.y, -1.5, 0.25)
		message = "Warhorse dismissed · Deep water"
		message_timer = 1.8
	if swimming:
		if not is_finite(surface) or depth < SWIM_EXIT_DEPTH or p.y > surface + 0.34:
			_set_swimming(false)
		else: swim_surface = surface
	elif is_finite(surface) and depth > SWIM_ENTER_DEPTH and p.y < surface - 0.26:
		_set_swimming(true, surface)

func _set_swimming(enabled: bool, surface: float = NAN) -> void :
	if swimming == enabled: return
	swimming = enabled
	if not is_instance_valid(player_body): return
	if swimming:
		if is_instance_valid(mounted_rider) and mounted_rider.active: mounted_rider.finish()
		swim_surface = surface
		swim_clock = 0.0
		if resting: _end_rest()
		if riding:
			riding = false
			horse.hide()
			_update_mount_collision()
			velocity = velocity.limit_length(SWIM_FAST)
			message = "Dismounted · Entered deep water"
		else: message = "SWIMMING · Use the joystick to move"
		message_timer = 2.0
		mounted_jump_active = false
		dodge = 0.0
		aiming = false
		grounded = false
		falling = false
		jump_height = 0.0
		lock_target = null
		if ui.has_method("set_locked"): ui.set_locked(false)
		player_body.floor_snap_length = 0.0
		player_body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING

		player_body.velocity.y = clampf(player_body.velocity.y, -2.0, 1.0)
		if is_instance_valid(swimmer): swimmer.begin(hero)
	else:
		if is_instance_valid(swimmer): swimmer.finish()
		swim_surface = NAN
		player_body.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
		player_body.floor_snap_length = 0.45
		player_body.velocity.y = minf(0.9, player_body.velocity.y)
		falling = false
		message = "ON SHORE"
		message_timer = 1.2

# Called only at actual contact cadence; no per-frame physics probes.
# Match original rendered stone ribbons/courts and ground height rather
# than labeling an entire safe town as stone when walking on its grass.
func _simple_foot_contact_surface(p:Vector3)->String:
	if not interior_kind.is_empty() or _in_castle(p):return "stone"
	if is_instance_valid(sky_waygates) and sky_waygates.is_visiting():return "stone"
	if _in_demon_realm():return "earth"
	var bridge:float=realm.bridge_surface_at(p.x,p.z)
	if is_finite(bridge) and absf(p.y-bridge)<.65:return "stone"
	if p.z>=-205.2 and p.z<=86. and absf(p.x-realm.path_x(p.z))<=realm.pavement_half(p.z)*realm.tangent_factor(p.z) and absf(p.y-realm.road_y(p.z))<.75:return "stone"
	if is_instance_valid(villages) and villages.safe_zone(p) and villages.contact_on_paving(p):return "stone"
	return "earth"

func _legal_position(p: Vector3) -> bool:
	if _in_demon_realm(): return demon_realm.legal_position(p)
	if not interior_kind.is_empty(): return interiors.legal_position(p)
	if _in_castle(p): return castle.legal_position(p)
	return realm.legal_position(p)

func _ground(p: Vector3) -> float:
	if _in_demon_realm(): return demon_realm.height_at(p.x, p.z)
	if not interior_kind.is_empty(): return interiors.floor_height(p)
	if _in_castle(p): return castle.height_at(p.x, p.z)
	return realm.height_at(p.x, p.z)

func _update_keep_fire(dt:float)->void:
	var allowed:bool=mode=="play" and not creator_warp_pending and fall_death_timer<=0. and campaign.story.simple_knight and not campaign.survival and interior_kind.is_empty() and not _in_demon_realm() and _in_castle(player_body.position)
	if allowed and not is_instance_valid(keep_fire_audio):
		var node:Node3D=load("res://audio/keep_fire_audio_v151.gd").new()
		node.name="KeepFireAmbience";add_child(node)
		if node.configure(castle.flame_nodes):keep_fire_audio=node
		else:node.queue_free()
	if is_instance_valid(keep_fire_audio):
		keep_fire_audio.tick(dt,player_body.global_position,allowed and sound.enabled,ui.modal=="dialogue")

func _in_castle(p: Vector3) -> bool:
	return is_instance_valid(castle) and castle.contains_point(p)

func _floor_y(p: Vector3) -> float:
	var structural_hit:=Traversal.floor_near(self,p,.25,2.5)
	if not structural_hit.is_empty():return float(structural_hit.position.y)
	var predicted: float = _ground(p)
	var q: = PhysicsRayQueryParameters3D.create(Vector3(p.x, predicted + 3.5, p.z), Vector3(p.x, predicted - 3.5, p.z), GROUND_MASK)
	q.collide_with_bodies = true
	q.collide_with_areas = false
	var ray: = get_world_3d().direct_space_state.intersect_ray(q)
	return float(ray.position.y) if not ray.is_empty() else predicted

func _build_interior_npcs() -> void :
	for d in interiors.outdoor_doors():
		var l: = Label3D.new()
		l.text = str(d.title)
		l.font_size = 46
		l.pixel_size = 0.004
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.modulate = Color(1, 0.77, 0.34)
		l.outline_size = 10
		add_child(l)
		l.position = d.position + Vector3.UP * 1.9
		door_markers.append(l)
	for kind in ["tavern", "alchemist", "blacksmith"]:
		for p in interiors.interaction_pins(kind):
			var model_role:String=NPCPresentation.role_for(str(p.id))
			if model_role.is_empty(): continue
			var a: = Actor.new()
			add_child(a)
			a.configure(NPCPresentation.model(model_role),"npc",100,p.position+Vector3(0,0,-.5),1.0)
			NPCPresentation.configure(a,model_role)
			a.set_meta("npc_interaction_id",str(p.id))
			a.rotation.y = PI
			a.set_meta("room", kind)
			a.hide()
			NPCPresentation.make_label(a,str({"tavernkeep":"Mara","riel":"Riel","alchemy_vendor":"Sera","upgrade_forge":"Brann"}.get(p.id,"NPC")),float(a.get_meta("npc_portrait_height",1.8)))
			npc_actors.append(a)
			if p.id == "riel":
				for index in range(4):
					var card: = MeshInstance3D.new()
					var b: = BoxMesh.new()
					b.size = Vector3(.10,.16,.009)
					card.mesh = b
					var mat: = StandardMaterial3D.new()
					mat.albedo_color = Color(.25,.18,.085)
					mat.metallic=.17
					mat.roughness=.73
					mat.emission_enabled=true
					mat.emission=Color(.035,.026,.011)
					card.material_override = mat
					card.set_meta("phase", index * 1.57)
					a.add_child(card)
					riel_cards.append(card)
	var gnome_path:String=NPCPresentation.model("ivo")
	if ResourceLoader.exists(gnome_path):
		gnome = Actor.new()
		add_child(gnome)
		var z: float = -42.0
		# The outer shoulder here drops nearly four metres below the bridge approach.
		# Keep the bell keeper on its walkable verge so the player can reach him
		# directly from the road, rather than requiring a ravine teleport.
		var x: float = realm.path_x(z) + 2.05
		gnome.configure(gnome_path, "npc", 100, Vector3(x, realm.road_y(z) + .045, z), 0.82)
		NPCPresentation.configure(gnome,"ivo",.82)
		NPCPresentation.make_label(gnome,"Ivo · Returned soldier",float(gnome.get_meta("npc_portrait_height",.95)))

# The guided narrative uses the same bell keeper, face, stature, quest,
# location and voice, with the retained worn soldier's coat. Existing
# Open World/Chill and saves keep the original Ivo outfit.
func _set_ivo_story_appearance(enabled:bool)->void:
	if not is_instance_valid(gnome) or not is_instance_valid(gnome.visual):return
	var path:String=NPCPresentation.model("ivo")
	if enabled and ResourceLoader.exists("res://assets/actors/story_npc_v22/ivo_story.glb"):
		path="res://assets/actors/story_npc_v22/ivo_story.glb"
	if gnome.visual.scene_file_path==path:return
	var at:Vector3=gnome.position
	var yaw:float=gnome.rotation.y
	gnome.remove_child(gnome.visual)
	gnome.visual.queue_free()
	gnome.pivots.clear();gnome.base.clear()
	gnome.configure(path,"npc",100,at,.82)
	gnome.rotation.y=yaw
	NPCPresentation.configure(gnome,"ivo",.82)

func _near_door() -> Dictionary:
	if is_instance_valid(survival) and survival.active: return {}
	if not interior_kind.is_empty(): return {}
	var best: Dictionary = {}
	var dist: = 2.15
	for d in interiors.outdoor_doors():
		var v: float = hero.position.distance_to(d.position)
		if v < dist: dist = v;best = d
	return best

func _near_interior_pin() -> Dictionary:
	if interior_kind.is_empty(): return {}
	var best: Dictionary = {}
	var dist: = 3.2
	for p in interiors.interaction_pins(interior_kind):
		var v: float = hero.position.distance_to(p.position)
		if v < dist and v < p.radius + 0.7: dist = v;best = p
	return best

var creator_warp_pending: = false
func _creator_warp(target: Vector3) -> void :


	if not creator_build or creator_warp_pending or not target.is_finite(): return

	if _in_demon_realm():
		if demon_realm.legal_position(target):
			_teleport(target)
			ui.close_overlay()
		return
	if absf(target.x) > realm.world_extent() - 4.0 or absf(target.z) > realm.world_extent() - 4.0: return
	creator_warp_pending = true
	var old_position: Vector3 = player_body.global_position
	var old_interior: = interior_kind
	if resting: _end_rest()
	if not interior_kind.is_empty():
		interior_kind = ""
		interiors.set_active("")
		for npc in npc_actors: npc.hide()

	realm.ensure_world_at(target)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var found: = Vector3.INF
	var probe: = CapsuleShape3D.new()
	probe.radius = 0.37;probe.height = 1.72
	var query: = PhysicsShapeQueryParameters3D.new()
	query.shape = probe;query.collision_mask = 1
	query.exclude = [player_body.get_rid()]
	for radius in [0.0, 2.0, 4.0, 7.0, 11.0, 17.0, 25.0, 40.0]:
		for idx in range(1 if radius == 0.0 else 12):
			var angle: float = TAU * float(idx) / 12.0
			var p: = Vector3(target.x + cos(angle) * radius, 0, target.z + sin(angle) * radius)
			if not realm.legal_position(p): continue
			p.y = realm.height_at(p.x, p.z)
			var samples: = [realm.height_at(p.x + 0.55, p.z), realm.height_at(p.x - 0.55, p.z), realm.height_at(p.x, p.z + 0.55), realm.height_at(p.x, p.z - 0.55)]
			var safe: = true
			for y in samples:
				if absf(float(y) - p.y) > 0.75: safe = false
			if not safe: continue
			var ray: = PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p - Vector3.UP * 3.0, GROUND_MASK)
			var ground: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
			if ground.is_empty() or ground.normal.y < 0.64: continue
			p.y = float(ground.position.y)
			query.transform = Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.93)
			if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty(): continue
			found = p;break
		if found.is_finite(): break
	if found.is_finite():
		var members: int = companions.active_count() if is_instance_valid(companions) else 0
		var heroes:bool=is_instance_valid(companions) and companions.hero_party
		if members > 0: companions.dismiss()
		riding = false;horse.hide();rider_capsule.radius = 0.3
		lock_target = null;fall_death_timer = 0.0;battle.health = battle.max_health
		_teleport(found, true)
		_update_mount_collision()
		if members > 0: companions.summon(members,heroes)
		if ui.has_method("close_overlay"): ui.close_overlay()
		message = "CREATOR · Arrived at selected location"
		message_timer = 2.4
	else:


		realm.ensure_world_at(old_position)
		await get_tree().physics_frame
		await get_tree().physics_frame
		if not old_interior.is_empty():
			interior_kind = old_interior
			interiors.set_active(old_interior)
		player_body.global_position = old_position
		hero.global_position = old_position + Vector3.UP * 0.03
		player_body.velocity = Vector3.ZERO
		if is_instance_valid(creator_editor):
			creator_editor.flying = true
			creator_editor._sync_ui()
		message = "CREATOR · No safe ground near selection"
		message_timer = 3.0
	creator_warp_pending = false

func _teleport(p: Vector3, exact_ground: bool = false) -> void :
	if is_instance_valid(moonwake) and moonwake.onboard:moonwake.force_release(true)
	if is_instance_valid(battle):
		if battle.melee_phase()>=0.:battle._cancel_melee()
		if battle.ranged_phase()>=0.:battle._cancel_ranged()
		battle.dodge_remaining=0.;battle.dodge_elapsed=0.;battle.roll_queue=""
		battle.set_guard_input(false)
	dodge=0.
	if is_instance_valid(hero) and is_instance_valid(hero.foot_plant):hero.foot_plant.reset_locks()
	_set_swimming(false)
	if resting: _end_rest()
	if interior_kind.is_empty() and not _in_demon_realm() and realm.has_method("ensure_world_at") and (absf(p.x) > 400.0 or absf(p.z) > 400.0): realm.ensure_world_at(p)
	velocity = Vector3.ZERO
	var grounded_p: = Vector3(p.x, p.y if exact_ground else _floor_y(p), p.z)
	player_body.position = grounded_p + Vector3.UP * 0.035
	player_body.velocity = Vector3.ZERO
	hero.position = grounded_p
	falling = false
	fall_peak_y = grounded_p.y
	jump_height = 0
	jump_velocity = 0
	mounted_jump_active = false
	grounded = true
	camera_arm.global_position = grounded_p + Vector3.UP * 1.63

func _near_storm_ascent(p:Vector3,road_only:bool)->bool:
	# A z-coordinate band alone incorrectly triggered weather and the
	# mounted story chapter thousands of metres across the kingdom.
	if not interior_kind.is_empty() or _in_castle(p) or _in_demon_realm():return false
	if is_instance_valid(sky_waygates) and sky_waygates.is_visiting():return false
	if p.z>=-153. or p.z<=-212.:return false
	var width:float=realm.ascent_shelf_half(p.z)+(2.8 if road_only else 34.)
	return absf(p.x-realm.path_x(p.z))<=width and absf(p.y-realm.road_y(p.z))<(3.5 if road_only else 30.)

func _in_demon_realm() -> bool:
	return is_instance_valid(demon_realm) and demon_realm.active

func _near_demon_portal() -> bool:
	return is_instance_valid(demon_realm) and not _in_demon_realm() and interior_kind.is_empty() and ( not is_instance_valid(survival) or not survival.active) and demon_realm.near_surface(hero.position)

func _activate_demon_realm(restore_position: Vector3 = Vector3.INF) -> void :
	if _in_demon_realm() or not is_instance_valid(demon_realm): return
	if is_instance_valid(survival) and survival.active: return
	if resting: _end_rest()
	saved_surface_checkpoint = saved_checkpoint
	riding = false;horse.hide();rider_capsule.radius = 0.3
	lock_target = null;fall_death_timer = 0.0
	var members: int = companions.active_count() if is_instance_valid(companions) else 0
	var heroes:bool=is_instance_valid(companions) and companions.hero_party
	if members > 0: companions.dismiss()
	demon_realm.guided_camp_enabled=campaign.story.guided_start and not campaign.chill and not campaign.survival
	demon_realm.set_active(true)
	if demon_realm.guided_camp_enabled and not is_instance_valid(demon_bonfire):
		demon_bonfire=Bonfire.new()
		add_child(demon_bonfire)
		demon_bonfire.build(demon_realm.camp_point(),"ASHEN REFUGE · BONFIRE",demon_realm)
	previous_portal_environment = camera.environment
	camera.environment = demon_realm.environment
	if battle.has_method("enter_demon_realm"): battle.enter_demon_realm(demon_realm)
	if ui.has_waypoint(): ui.clear_waypoint()
	var dest: Vector3 = restore_position if restore_position.is_finite() and demon_realm.legal_position(restore_position) else demon_realm.entry_point()
	saved_demon_checkpoint=dest if demon_realm.guided_camp_enabled and (dest.distance_to(demon_realm.entry_point())<3.5 or dest.distance_to(demon_realm.camp_point())<3.5) else demon_realm.entry_point()
	_teleport(dest)
	if members > 0: companions.summon(members,heroes)
	camera_yaw = 0;smooth_yaw = 0
	ui.set_navigation(hero.position, demon_realm.return_point(), demon_realm, hero.rotation.y)
	# Reaching the portal is a genuine guided-story checkpoint. Persist
	# the safe realm entrance immediately so quitting before the first
	# boss does not force the player to repeat the entire mountain journey.
	# Loading an existing save must not rewrite the original surface anchor.
	if campaign.story.guided_start and mode=="play" and not demo and not campaign.chill and not campaign.survival and not restore_position.is_finite():
		_save_checkpoint(true)
	message = "DEMON REALM · Entered the Ashen Wilds";message_timer = 4.0

func _leave_demon_realm() -> void :
	if not _in_demon_realm(): return
	if resting: _end_rest()
	var members: int = companions.active_count() if is_instance_valid(companions) else 0
	var heroes:bool=is_instance_valid(companions) and companions.hero_party
	if members > 0: companions.dismiss()
	if battle.has_method("leave_demon_realm"): battle.leave_demon_realm()
	demon_realm.set_active(false)
	demon_realm.guided_camp_enabled=false
	if is_instance_valid(demon_bonfire):
		demon_bonfire.queue_free()
		demon_bonfire=null
	saved_demon_checkpoint=Vector3.INF
	camera.environment = previous_portal_environment
	lock_target = null;fall_death_timer = 0.0
	if ui.has_waypoint(): ui.clear_waypoint()
	_teleport(demon_realm.surface_return)
	if members > 0: companions.summon(members,heroes)
	saved_checkpoint = saved_surface_checkpoint if saved_surface_checkpoint != Vector3.ZERO else demon_realm.surface_return
	camera_yaw = PI;smooth_yaw = PI
	ui.set_navigation(hero.position, demon_realm.entry_world, realm, hero.rotation.y)
	# Explicit return persists the original surface bonfire rather than
	# retaining a stale save inside the pocket. No stat or quest changes.
	if campaign.story.guided_start and mode=="play" and not demo and not campaign.chill and not campaign.survival:
		_save_checkpoint(true)
	message = "OBSIDIAN CASTLE · Returned from Demon Realm";message_timer = 4.0

func _enter_interior(kind: String) -> void :
	riding = false
	rider_capsule.radius = 0.3
	horse.hide()
	interior_kind = kind
	interiors.set_active(kind)
	for npc in npc_actors:
		npc.visible = npc.get_meta("room", "") == kind
		NPCPresentation.set_animation_active(npc,npc.visible)
	_teleport(interiors.enter(kind))
	camera_yaw = 0.0
	message = "Entered " + kind.capitalize()
	message_timer = 2

func _leave_interior() -> void :
	if interior_kind.is_empty(): return
	var p: Vector3 = interiors.exit_spawn(interior_kind)
	interior_kind = ""
	interiors.set_active("")
	for npc in npc_actors:
		npc.hide()
		NPCPresentation.set_animation_active(npc,false)
	_teleport(p)
	message = "Thornwick Hamlet · SAFE"
	message_timer = 2

func _build_bonfires() -> void :
	for data in [[11.0, -5.8, "THORNWICK · BONFIRE"], [-193.0, -5.65, "CASTLE APPROACH · BONFIRE"]]:
		var z: float = data[0]
		var offset: float = data[1]
		var x: float = realm.path_x(z) + offset
		var p: = Vector3(x, realm.height_at(x, z), z)

		if not realm.legal_position(p):
			for o in [-8.0, -7.0, -6.0, 6.0, 7.0, 8.0]:
				var candidate: = Vector3(realm.path_x(z) + o, 0, z)
				candidate.y = realm.height_at(candidate.x, candidate.z)
				if realm.legal_position(candidate): p = candidate;break
		var fire: = Bonfire.new()
		add_child(fire)
		fire.build(p, str(data[2]), realm)
		bonfires.append(fire)
	if is_instance_valid(realm.retro_world) and is_instance_valid(realm.retro_world.moon_lake):
		var lake_at: Vector3 = realm.retro_world.moon_lake.rest_point()
		if realm.legal_position(lake_at):
			var lake_fire: = Bonfire.new();add_child(lake_fire);lake_fire.build(lake_at, "MOON LAKE · ELDER TREE REST", realm)
			bonfires.append(lake_fire)
	if is_instance_valid(villages) and villages.has_method("campfire_points"):
		for data in villages.campfire_points():
			var p: Vector3 = data.position
			if not realm.legal_position(p): continue
			var fire: = Bonfire.new()
			add_child(fire)
			fire.build(p, str(data.title), realm)
			bonfires.append(fire)
			realm.map_pins.append({"name": str(data.title), "x": p.x, "z": p.z, "poi": "shrine"})

## Impact is measured on actual physical ground, not while falling.
func _apply_fall_impact(drop:float)->bool:
	if creator_build:
		battle.health=battle.max_health
		return false
	if campaign.chill or drop<=FALL_DAMAGE_START:return false
	if drop>=LETHAL_FALL:
		_die_from_fall("FELL FROM A GREAT HEIGHT")
		return true
	var loss:float=minf(maxf(0.0,battle.health-1.0),minf(battle.max_health*.8,(drop-FALL_DAMAGE_START)*4.5))
	if loss<=0.0:return false
	battle.health=maxf(1.0,battle.health-loss)
	battle.recovery_delay=3.2
	battle.shake=.35
	battle.feedback="FALL IMPACT · -%d HP"%roundi(loss)
	battle.feedback_time=1.4
	message=battle.feedback;message_timer=2.0
	if is_instance_valid(hero) and hero.rig and hero.rig.has("hit"):hero.trigger_anim("hit")
	sound.cue("heartbeat",hero.position,-5)
	return false

func _die_from_fall(reason: String = "FELL INTO THE ABYSS") -> void :
	if is_instance_valid(moonwake) and moonwake.onboard:moonwake.force_release(true)
	if is_instance_valid(npc_dialogue) and npc_dialogue.is_open(): _close_npc_dialogue()
	if fall_death_timer > 0: return
	_set_swimming(false)
	if resting: _end_rest()


	if creator_build:
		riding = false
		rider_capsule.radius = 0.3
		_update_mount_collision()
		horse.hide()
		if is_instance_valid(hoof_dust): hoof_dust.emitting = false
		_respawn_after_fall()
		message = "CREATOR · Recovered safely at checkpoint"
		message_timer = 2.2
		return
	riding = false
	rider_capsule.radius = 0.3
	_update_mount_collision()
	horse.hide()
	player_body.velocity = Vector3.ZERO
	velocity = Vector3.ZERO
	battle.health = 0
	fall_death_timer = 1.25
	hero.position = player_body.position
	hero.trigger_anim("death")
	if is_instance_valid(hoof_dust): hoof_dust.emitting = false
	death_reason = reason
	message = reason
	message_timer = 1.2
	sound.cue("heartbeat", hero.position, -4)

func _respawn_after_fall() -> void :
	if is_instance_valid(sky_waygates):sky_waygates.clear_visit()
	if not interior_kind.is_empty():
		interior_kind = ""
		interiors.set_active("")
		for npc in npc_actors: npc.hide()
	var p:Vector3=saved_checkpoint
	if _in_demon_realm():
		p=saved_demon_checkpoint if demon_realm.guided_camp_enabled and saved_demon_checkpoint.is_finite() else demon_realm.entry_point()
	if p == Vector3.ZERO or not _legal_position(p):
		p = Vector3(realm.path_x(6), realm.road_y(6), 6)
	battle.health = battle.max_health
	battle.curse_time = 0.0
	battle.mana = battle.max_mana
	battle.stamina = 100
	battle.flasks = 3
	battle.invulnerability = 1.8
	if hero.rig:
		hero.rig.release_action()
		hero.rig.play_state("idle", 0.0, 0.2, true)
	hero.show()
	_teleport(p)
	message = "Returned to checkpoint"
	message_timer = 2

func _near_bonfire() -> Node3D:
	if _in_demon_realm():
		if is_instance_valid(demon_bonfire) and demon_realm.guided_camp_enabled and player_body.position.distance_to(demon_bonfire.position)<3.25:return demon_bonfire
		return null
	if not interior_kind.is_empty():return null
	var near: Node3D
	var dist: = 3.25
	for fire in bonfires:
		var d: float = player_body.position.distance_to(fire.position)
		if d < dist: near = fire;dist = d
	return near

func _rest_at(fire: Node3D) -> void :
	if swimming: return
	riding = false
	rider_capsule.radius = 0.3
	_update_mount_collision()
	horse.hide()
	resting = true
	hero.set_seated_wardrobe(true)
	rest_fire = fire
	var seat: Vector3 = fire.claim_hero_seat(player_body.position)
	if seat != Vector3.INF:
		player_body.position = seat + Vector3.UP * 0.035
	hero.sword_sheathed = true
	hero._update_weapon_visibility(false)
	hero.position = player_body.position + Vector3.UP * 0.03
	velocity = Vector3.ZERO
	player_body.velocity = Vector3.ZERO
	var toward: Vector3 = fire.position - player_body.position
	hero.rotation.y = atan2( - toward.x, - toward.z)
	camera_yaw = hero.rotation.y
	pitch = 0.16
	if hero.rig and hero.rig.is_skeletal():
		hero.rig.release_action()
		hero.rig.play_state("rest", 0.0, 0.22, true)
	battle.health = battle.max_health
	battle.curse_time = 0.0
	battle.mana = battle.max_mana
	battle.stamina = 100
	battle.flasks = 3
	battle.invulnerability = 1.5
	var saved:bool=_save_checkpoint()
	sound.cue("crackle", fire.position, -13)
	message = "Rested · HP / MP / Flasks restored · Checkpoint saved" if saved else "Rested · Checkpoint could not be saved"
	message_timer = 2.8

func _end_rest() -> void :
	resting = false
	hero.set_seated_wardrobe(false)
	rest_fire = null
	if hero.rig:
		hero.rig.release_action()
		hero.rig.play_state("idle", 0.0, 0.18, true)
	if not loading_checkpoint and campaign.story.simple_knight and campaign.story.awakening_stage==1:
		campaign.story.awakening_stage=2
		message="Your name is gone. Find Mara at the Embered Flagon."
		message_timer=6.0
		last_nav_update=.19
		_save_checkpoint(true)

func _build_beacon() -> void :
	beacon = Beacon.new()
	add_child(beacon)
	var z: float = -196.0
	var x: float = realm.path_x(z) + 5.45
	beacon.build(Vector3(x, realm.height_at(x, z), z))

func _build_hoof_dust() -> void :
	hoof_dust = GPUParticles3D.new()
	hoof_dust.amount = 32
	hoof_dust.lifetime = 0.52
	hoof_dust.emitting = false
	hoof_dust.local_coords = false
	var mat: = ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(0.42, 0.05, 0.22)
	mat.direction = Vector3(0, 0.3, 1)
	mat.spread = 30
	mat.initial_velocity_min = 0.7
	mat.initial_velocity_max = 2.1
	mat.gravity = Vector3(0, -1.2, 0)
	mat.scale_min = 0.7
	mat.scale_max = 1.8
	hoof_dust.process_material = mat
	var mesh: = QuadMesh.new()
	mesh.size = Vector2(0.22, 0.22)
	var material: = StandardMaterial3D.new()
	material.albedo_color = Color(0.48, 0.4, 0.3, 0.23)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = material
	hoof_dust.draw_pass_1 = mesh
	add_child(hoof_dust)

func _debt_active()->bool:
	return not campaign.chill and not campaign.survival and campaign.ending.is_empty() and DebtMission.active(campaign.story.debt_phase)

func _update_debt_patch()->void:
	if not is_instance_valid(debt_patch):return
	var show_patch:bool=_debt_active() and campaign.story.debt_phase==DebtMission.RECOVER_PATCH and interior_kind.is_empty() and not _in_demon_realm() and hero.position.distance_to(debt_patch.position)<35.0
	if show_patch and not debt_patch.visible:
		debt_patch.position.y=_floor_y(debt_patch.position)+.024
	debt_patch.visible=show_patch

func _near_debt_patch()->bool:
	return is_instance_valid(debt_patch) and _debt_active() and campaign.story.debt_phase==DebtMission.RECOVER_PATCH and interior_kind.is_empty() and not _in_demon_realm() and not swimming and not riding and hero.position.distance_to(debt_patch.position)<2.3

func _debt_navigation()->Dictionary:
	if not _debt_active():return {}
	if _in_demon_realm():return {"position":demon_realm.return_point()}
	match campaign.story.debt_phase:
		DebtMission.FIND_IVO:
			if is_instance_valid(gnome):return {"position":gnome.position}
		DebtMission.RECOVER_PATCH:
			if is_instance_valid(debt_patch):return {"position":debt_patch.position}
		DebtMission.RETURN_MARA,DebtMission.VISIT_BRANN:
			var room:String="tavern" if campaign.story.debt_phase==DebtMission.RETURN_MARA else "blacksmith"
			var pin_id:String="tavernkeep" if room=="tavern" else "upgrade_forge"
			var result:Dictionary={"position":interiors.exit_spawn(room)}
			if interior_kind==room:
				for pin in interiors.interaction_pins(room):
					if str(pin.id)==pin_id:result["local"]=pin.position;break
			return result
	return {}

func _witness_navigation()->Dictionary:
	var witness:String=campaign.story.witness_target(campaign)
	if witness.is_empty():return {}
	if _in_demon_realm():return {"position":demon_realm.return_point()}
	var room:String="blacksmith" if witness=="upgrade_forge" else "tavern"
	var result:Dictionary={"position":interiors.exit_spawn(room)}
	if interior_kind==room:
		for pin in interiors.interaction_pins(room):
			if str(pin.id)==witness:result["local"]=pin.position;break
	return result

func _interact() -> void :
	if ui.overlay_open() or (is_instance_valid(npc_dialogue) and npc_dialogue.is_open()): return
	if is_instance_valid(moonwake) and moonwake.try_interact():return
	if _in_demon_realm():
		if resting:_end_rest()
		elif is_instance_valid(_near_bonfire()):_rest_at(_near_bonfire())
		elif demon_realm.near_return(hero.position):_leave_demon_realm()
		else:message="Find the Return Portal to leave the Demon Realm.";message_timer=2.0
		return
	if _near_demon_portal(): _activate_demon_realm();return
	if resting:
		_end_rest()
		return
	var camp: = _near_bonfire()
	if is_instance_valid(camp):
		_rest_at(camp)
		return
	if is_instance_valid(survival) and survival.active:
		message = "No one answers. Search the streets and collect supplies.";message_timer = 2.5;return
	if not interior_kind.is_empty():
		var p = _near_interior_pin()
		match str(p.get("id", "")):
			"tavernkeep", "riel", "alchemy_vendor", "cauldron", "upgrade_forge":
				_open_npc_dialogue(str(p.id), p.position)
				return
			"bonfire_rest", "tavern_hearth":
				battle.health = battle.max_health
				battle.mana = battle.max_mana
				battle.stamina = 100
				battle.flasks = 3
				var saved:bool=_save_checkpoint()
				message = "Rested · Health restored · Checkpoint saved" if saved else "Rested · Checkpoint could not be saved"
			_:
				if p.is_empty() and interiors.exit_trigger(interior_kind, hero.position): _leave_interior()
				else: message = str(p.get("title", "Approach a vendor, RIEL, or the doorway."))
		message_timer = 4
		sound.cue("bell", hero.position, -13)
		return
	var door = _near_door()
	if not door.is_empty():
		_enter_interior(str(door.kind))
		return
	var merchant: = _nearest_merchant()
	if not merchant.is_empty():
		_open_npc_dialogue("merchant", merchant.position, merchant)
		return
	if is_instance_valid(sky_waygates) and sky_waygates.try_interact():return
	if hero.position.distance_to(beacon.position) < 5.0:
		if campaign.mission_step() >= 3 and campaign.rode_storm:
			if campaign.beacon and campaign.all_lords_defeated():
				_save_checkpoint()
				mode = "ending"
				ui.finish(false, campaign.ending, campaign.ending_text(campaign.ending))
			elif campaign.beacon:
				message = "The beacon remembers the missing. " + campaign.goal()
			else:
				campaign.beacon = true
				beacon.lit = true
				message = "THE LAST OATH · Your beacon is awake. Defeat the Hollow Winged Knight."
				_save_checkpoint()
		else: message = "The iron seal and the storm road await. The beacon cannot answer yet."
		message_timer = 4
		return
	if _near_debt_patch():
		campaign.story.debt_phase=DebtMission.RETURN_MARA
		debt_patch.hide()
		message="COAT PATCH RECOVERED · Three crooked red stitches. Return to Mara."
		message_timer=4.0
		_save_checkpoint(true)
		sound.cue("coin",hero.position)
		return
	if is_instance_valid(gnome) and hero.position.distance_to(gnome.position) < 3.5:
		_open_npc_dialogue("gnome", gnome.position)
		return
	if realm.alchemist and hero.position.distance_to(realm.alchemist.position) < 5.5:
		_open_npc_dialogue("outdoor_alchemist", realm.alchemist.position)
	elif not campaign.chill and not campaign.survival and not campaign.sigil and hero.position.distance_to(sigil_marker.position) < 4 and campaign.fiend:
		campaign.sigil = true
		sigil_marker.hide()
		message = "SIGIL OF IRON · Aurelian’s seal proves the betrayal."
		message_timer = 4
		_save_checkpoint(true)
	else:
		message = "Approach a town door, NPC, shrine or beacon."
		message_timer = 2

# NPC conversation is an explicit modal. Only the selected quest reply or
# original merchant panel may mutate the campaign, health, coins or items.
func _open_npc_dialogue(id:String, at:Vector3, merchant:Dictionary={}) -> void:
	if not is_instance_valid(npc_dialogue) or mode!="play" or ui.overlay_open():return
	npc_context={"id":id,"position":at,"room":interior_kind,"merchant":merchant.duplicate(true)}
	active_merchant={}
	touch_look_id=-1
	aiming=false
	battle.guard=false
	velocity=Vector3.ZERO
	player_body.velocity.x=0.0
	player_body.velocity.z=0.0
	npc_restore_go_back=get_tree().quit_on_go_back
	get_tree().quit_on_go_back=false
	ui.open_overlay("dialogue")
	if is_instance_valid(navigation_marker):navigation_marker.hide()
	last_nav_update=.19
	_npc_focus_camera(id,at)
	_npc_page()
	sound.cue("bell",hero.position,-17)

func _close_npc_dialogue() -> void:
	if is_instance_valid(sound):sound.stop_dialogue()
	if is_instance_valid(npc_dialogue) and npc_dialogue.is_open():
		npc_dialogue.close_dialogue()
		_restore_npc_camera()
		if is_inside_tree():get_tree().quit_on_go_back=npc_restore_go_back
	npc_context={}
	touch_look_id=-1
	if is_instance_valid(ui) and ui.modal=="dialogue":ui.close_overlay()
	last_nav_update=.19

# Use a secondary conversational camera instead of changing movement yaw,
# pitch, first-person mode, spring arm or player position. This guarantees
# that leaving or entering the merchant screen restores the gameplay view.
func _npc_focus_camera(id:String,at:Vector3)->void:
	if not is_instance_valid(camera):return
	var actors:Array=[]
	if not interior_kind.is_empty():
		for a in npc_actors:
			if a.get_meta("room","")==interior_kind:actors.append(a)
	elif id=="gnome" and is_instance_valid(gnome):actors.append(gnome)
	elif id=="outdoor_alchemist" and is_instance_valid(realm.alchemist):actors.append(realm.alchemist)
	else:
		if is_instance_valid(settlement_life):
			for shop in settlement_life.shops:actors.append(shop.actor)
			for guard in settlement_life.guards:actors.append(guard.actor)
		if is_instance_valid(palace):actors.append_array(palace.npcs)
	var nearest:float=4.5
	var subject:Node3D
	for a in actors:
		if not is_instance_valid(a):continue
		var d:float=a.global_position.distance_to(at)
		if str(a.get_meta("npc_interaction_id",""))==id:d-=.5
		if d<nearest:nearest=d;subject=a
	if not is_instance_valid(subject):return
	for a in actors:NPCPresentation.label_update(a,hero.position,false)
	var foot:Vector3=subject.global_position
	var height:float=clampf(float(subject.get_meta("npc_portrait_height",1.85)),.82,2.5)
	var forward:Vector3=hero.global_position-foot
	forward.y=0.0
	if forward.length()<.35:
		forward=-subject.global_basis.z;forward.y=0.0
	if forward.length()<.1:forward=Vector3.BACK
	forward=forward.normalized()
	var center:=foot+Vector3.UP*height*.72
	var selected:=center
	# Frame a waist/chest-up portrait. Test from the NPC's own eye/chest
	# level so bars, forge benches and tavern walls don't intercept the shot.
	var story_portrait:bool=campaign.story.guided_start and not campaign.chill and not campaign.survival
	var story_ivo:bool=id=="gnome" and story_portrait
	var wanted_dist:float=maxf(1.06,height*1.15) if story_ivo else (maxf(1.20,height*1.08) if story_portrait else maxf(1.28,height*1.18))
	for angle in [.28,-.28,.58,-.58,1.04,-1.04,1.56,-1.56,PI]:
		var dir:Vector3=forward.rotated(Vector3.UP,angle)
		var wanted:=foot+dir*wanted_dist+Vector3.UP*height*.95
		var safe:=_clip_camera(center,wanted)
		if safe.distance_to(center)>selected.distance_to(center):selected=safe
		if safe.distance_to(center)>wanted_dist*.88:break
	if selected.distance_to(center)<.55:return
	if not is_instance_valid(npc_camera):
		npc_camera=Camera3D.new()
		npc_camera.name="ConversationCamera"
		add_child(npc_camera)
		npc_portrait_key=OmniLight3D.new()
		npc_portrait_key.name="LanternPortraitFill"
		npc_portrait_key.light_color=Color(1.0,.86,.74)
		npc_portrait_key.light_energy=.48
		npc_portrait_key.omni_range=4.6
		npc_portrait_key.shadow_enabled=false
		npc_portrait_key.position=Vector3(-.45,.25,.1)
		npc_camera.add_child(npc_portrait_key)
		npc_portrait_rim=OmniLight3D.new()
		npc_portrait_rim.name="StoryPortraitRim"
		npc_portrait_rim.shadow_enabled=false
		npc_camera.add_child(npc_portrait_rim)
		npc_portrait_rim.hide()
	npc_camera.fov=50.0 if story_ivo else (48.0 if story_portrait else 52.0)
	npc_camera.near=.045
	npc_camera.far=camera.far
	npc_camera.environment=camera.environment
	npc_camera.attributes=camera.attributes
	npc_camera.cull_mask=camera.cull_mask
	npc_camera.global_position=selected
	npc_camera.look_at(foot+Vector3.UP*height*(.72 if story_portrait else .66))
	_set_story_portrait_lighting(campaign.story.guided_start and not campaign.chill and not campaign.survival,selected.distance_to(foot+Vector3.UP*height*.72))
	npc_focused_actor=subject
	npc_actor_yaw=subject.rotation.y
	var toward:=selected-foot
	subject.rotation.y=atan2(-toward.x,-toward.z)+.08
	NPCPresentation.begin_dialogue(subject)
	# The player stood between the portrait camera and NPC in the original
	# framing. Hide ONLY the player's renderable, never its physics/collision,
	# and restore the previous first-/third-person visibility on close.
	if is_instance_valid(hero.visual):
		npc_previous_hero_visual=hero.visual.visible
		hero.visual.hide()
		npc_hidden_hero_visual=true
	if is_instance_valid(view_weapon):npc_previous_weapon=view_weapon.visible;view_weapon.hide()
	if is_instance_valid(fpp_melee):npc_previous_fpp=fpp_melee.visible;fpp_melee.hide()
	if is_instance_valid(horse):npc_previous_horse=horse.visible;horse.hide()
	if is_instance_valid(ui.play):
		npc_previous_hud=ui.play.visible
		ui.play.hide()
		npc_hud_hidden=true
	if is_instance_valid(npc_portrait_key):npc_portrait_key.show()
	npc_camera.make_current()

# Portrait-only local lighting; no world/time/sky or gameplay change.
# The warm side key and restrained neutral-cool backlight give the
# existing faces and woven clothes a clearer three-dimensional outline.
func _set_story_portrait_lighting(active:bool,distance:float)->void:
	if not is_instance_valid(npc_portrait_key):return
	npc_portrait_key.light_color=Color(1.0,.91,.82) if active else Color(1.0,.86,.74)
	npc_portrait_key.light_energy=.65 if active else .48
	npc_portrait_key.omni_range=maxf(2.8,distance+1.0) if active else 4.6
	npc_portrait_key.position=Vector3(-.70,.42,.10) if active else Vector3(-.45,.25,.1)
	if is_instance_valid(npc_portrait_rim):
		npc_portrait_rim.visible=active
		npc_portrait_rim.light_color=Color(.75,.83,1.0)
		npc_portrait_rim.light_energy=.23
		npc_portrait_rim.omni_range=2.5
		npc_portrait_rim.position=Vector3(.58,.35,-distance-.22)

func _restore_npc_camera()->void:
	if is_instance_valid(npc_focused_actor):
		npc_focused_actor.rotation.y=npc_actor_yaw
		NPCPresentation.end_dialogue(npc_focused_actor)
	npc_focused_actor=null
	if npc_hidden_hero_visual and is_instance_valid(hero.visual):hero.visual.visible=npc_previous_hero_visual
	npc_hidden_hero_visual=false
	if npc_hud_hidden:
		if is_instance_valid(view_weapon):view_weapon.visible=npc_previous_weapon
		if is_instance_valid(fpp_melee):fpp_melee.visible=npc_previous_fpp
		if is_instance_valid(horse):horse.visible=npc_previous_horse
		if is_instance_valid(ui.play):ui.play.visible=npc_previous_hud
	npc_hud_hidden=false
	if is_instance_valid(npc_portrait_key):npc_portrait_key.hide()
	if is_instance_valid(npc_portrait_rim):npc_portrait_rim.hide()
	if is_instance_valid(npc_camera) and npc_camera.current and is_instance_valid(camera):camera.make_current()

func _npc_page(response:String="",voice_id:String="") -> void:
	if npc_context.is_empty():return
	var id:String=npc_context.id
	var merchant:Dictionary=npc_context.merchant
	var who: String=""
	var role: String=""
	var line: String=""
	var options:Array=[]
	match id:
		"tavernkeep":
			who="Barkeeper";role="The Embered Flagon"
			line="There is a warm fire here, stranger. You look like you've walked the whole cursed kingdom. Sit a while."
			if not campaign.tavernkeeper:options.append(["quest","Rest · hear Mara’s account"])
			options.append(["trade","Browse the tavern"])
		"riel":
			who="Riel";role="Keeper of the Eclipse Cards"
			line="The cards remember what the kingdom has forgotten. Your strength is not your blade alone."
			if not campaign.riel or not battle.skills_unlocked:options.append(["quest","Learn Eclipse magic"])
		"alchemy_vendor","cauldron":
			who="Thornwick Alchemist";role="Apothecary"
			line="Mind the cauldron. Hushed moonlight and bitter herbs make a potion stronger than iron."
			if battle.max_mana<150.0:options.append(["quest","Strengthen my mana (+10)"])
			options.append(["trade","Browse the potions"])
		"upgrade_forge":
			who="Thornwick Blacksmith";role="Forge and Armoury"
			line="Every blade has a memory. Bring me yours and I'll make sure the next monster remembers it too."
			if battle.weapon_level<=0 and (not is_instance_valid(economy) or economy.bag.is_empty()):options.append(["quest","Reinforce gear · 15 gold"])
			options.append(["trade","Browse the forge"])
		"outdoor_alchemist":
			who="Thornwick Alchemist";role="Traveler of the old roads"
			line="The roads have grown dangerous. Here, let me see those wounds before you leave."
			options.append(["quest","Accept the restorative draught"])
		"gnome":
			who="Bell-Tower Gnome";role="Watcher of the bridge"
			line="Shh, traveler. The mountain has an eye, and it does not always sleep."
		"merchant":
			who=str(merchant.name);role=str(merchant.get("settlement","The Forgotten Kingdom"))
			var kind:String=str(merchant.type)
			line={"potion":"Welcome. I keep remedies for those who dare the dark roads.","tavern":"Come in from the cold. There is always a place by the hearth.","forge":"Good steel and good armour keep a traveler alive.","skills":"Discipline is the rarest magic. What would you learn?","general":"Provisions for a journey, or coin for the treasures you bring back.","king":"Welcome to my hall, Struggler. The kingdom has need of brave souls.","guard":"Halt a moment, traveler. These streets are under our watch."}.get(kind,"Greetings, traveler. How may I help?")
			options.append(["trade","Request an audience" if kind=="king" else ("Ask for the guard's report" if kind=="guard" else "Browse goods and services")])
	var story_page:Dictionary=campaign.story_dialogue(id,merchant,current_class)
	if not story_page.is_empty():
		line=str(story_page.get("line",line))
		if not str(story_page.get("who","")).is_empty():who=str(story_page.who)
		if not str(story_page.get("role","")).is_empty():role=str(story_page.role)
		options.append_array(story_page.get("options",[]))
	options.append(["talk",str(story_page.get("talk_label","Ask about the kingdom"))])
	options.append(["leave","Leave"])
	npc_dialogue.show_dialogue(who,role,response if not response.is_empty() else line,options)
	if is_instance_valid(sound):
		var selected_voice:String=voice_id if not response.is_empty() else str(story_page.get("voice",""))
		NPCPresentation.set_recalled_page(npc_focused_actor,selected_voice if campaign.story.simple_knight and campaign.story.guided_start else "")
		if not selected_voice.is_empty():sound.play_dialogue(selected_voice)
		else:sound.stop_dialogue()

func _npc_reply(choice:String) -> void:
	if npc_context.is_empty() or not npc_dialogue.is_open():return
	if mode!="play" or ui.modal!="dialogue" or interior_kind!=str(npc_context.room) or hero.position.distance_to(npc_context.position)>5.5:
		_close_npc_dialogue();return
	var id:String=npc_context.id
	var merchant:Dictionary=npc_context.merchant
	var story_result:Dictionary=campaign.story_reply(id,merchant,choice)
	if not story_result.is_empty():
		if bool(story_result.get("changed",false)):
			battle.coins+=int(story_result.get("gold",0))
			battle.armor_level+=int(story_result.get("armor",0))
			if int(story_result.get("potion",0))>0:
				if is_instance_valid(economy):economy._add("health_potion",int(story_result.potion))
				else:battle.flasks+=int(story_result.potion)
			_save_checkpoint(true)
			_update_debt_patch()
			sound.cue("bell",hero.position,-13)
		_npc_page(str(story_result.get("line","")),str(story_result.get("voice","")))
		return
	if choice=="talk":
		var lore: Dictionary={"tavernkeep":"Riel studies the Eclipse Cards nearby. Seek her before you cross the storm road.","riel":"Guard against hostile orbs, and follow the storm road to your keep. Your class holds a power of its own.","alchemy_vendor":"The forest holds rare herbs; the deepest valleys hold ancient dragons. Prepare well.","cauldron":"Healing and mana sustain different parts of the soul. Do not confuse them.","upgrade_forge":"Goblins hoard iron. Greater beasts carry rarer materials. Return with their spoils.","outdoor_alchemist":"Enter the cottage for stronger mana remedies. Stay on the established roads.","gnome":"The Watcher blinks beyond this bridge. Travel safely; some stones remember their own stories."}
		var answer:String=lore.get(id,"The three cities shelter travelers. The western forest holds goblin royalty; ancient dragons roam the distant valleys.")
		if id=="merchant" and str(merchant.type)=="guard":answer="The roads to town are open. Beware goblins outside the gates and keep away from the ravine."
		if id=="merchant" and str(merchant.type)=="king":answer="The three cities are under my protection. Your keep is yours, Struggler."
		_npc_page(answer);return
	if choice=="trade":
		var info:=merchant
		if id!="merchant":
			var kind:String={"tavernkeep":"tavern","alchemy_vendor":"potion","cauldron":"potion","upgrade_forge":"forge"}.get(id,"")
			if kind.is_empty():return
			info={"type":kind,"name":npc_dialogue.speaker.text,"position":npc_context.position}
		_close_npc_dialogue()
		active_merchant=info
		if not ui.show_merchant(str(info.type),str(info.name),battle.coins,battle.player_level):active_merchant={}
		return
	if choice!="quest":return
	var reply: String=""
	match id:
		"tavernkeep":
			if campaign.tavernkeeper:return
			campaign.tavernkeeper=true
			battle.health=battle.max_health
			battle.mana=battle.max_mana
			battle.flasks=3
			reply="Rest, and take three flasks. Riel is across the room. A soldier returned wearing a coat I mended. Riel may know what became of his name."
			if not campaign.chill:_save_checkpoint(true)
		"riel":
			campaign.riel=true
			battle.skills_unlocked=true
			reply=campaign.story.lesson(current_class)+" Three Eclipse skills are yours." if not campaign.chill else "Three Eclipse skills are yours. Use them wisely." 
			if campaign.story.guided_start and campaign.tavernkeeper and not campaign.chill and not campaign.survival and campaign.story.debt_phase==DebtMission.INACTIVE:
				campaign.story.debt_phase=DebtMission.FIND_IVO
				reply+=" Mara fears the man at the bridge is her son. Find Ivo."
			if not campaign.chill:_save_checkpoint(true)
		"alchemy_vendor","cauldron":
			if battle.max_mana>=150.0:return
			battle.max_mana=minf(150,battle.max_mana+10)
			battle.mana=battle.max_mana
			campaign.smith=true
			reply="There. Your maximum mana is now %d. Do not spend it all on one spell."%int(battle.max_mana)
		"upgrade_forge":
			if battle.weapon_level>0 or (is_instance_valid(economy) and not economy.bag.is_empty()):return
			if battle.coins>=15:
				battle.coins-=15
				battle.weapon_level+=1
				battle.armor_level+=1
				reply="Your weapon and armour are reinforced. May they hold against the dark."
			else:reply="Bring me 15 gold, traveler. Steel is expensive in these times."
		"outdoor_alchemist":
			campaign.smith=true
			battle.health=battle.max_health
			battle.mana=battle.max_mana
			reply="You are restored. Visit my cottage when you need stronger remedies."
	if not reply.is_empty():
		_npc_page(reply)
		sound.cue("bell",hero.position,-13)

func _player_model_path(n:String)->String:
	var names:Dictionary={"swordsman":"hero_rigged","mage":"mage","elf":"elf","dwarf":"dwarf"}
	var basename:String=names.get(ClassProfiles.normalize(n),"hero_rigged")
	# Guided Simple Story uses the realistic alternate armour; the original
	# Cobalt Knight remains the intact default in legacy/open-world modes.
	if basename=="hero_rigged" and campaign!=null and (campaign.story.guided_start or (campaign.story.simple_knight and (campaign.chill or mode=="menu"))):
		var fallen_path:String="res://assets/actors/player_v22/fallen_knight.glb"
		if ResourceLoader.exists(fallen_path):return fallen_path
	var tailored:String="res://assets/actors/player_v22/"+basename+".glb"
	if ResourceLoader.exists(tailored):return tailored
	var original:String="res://assets/actors/"+basename+".glb"
	return original if ResourceLoader.exists(original) else "res://assets/actors/hero.glb"

func _select_class(n: String) -> void :
	# Previous private Creator saves may contain Monster; preserve world/items
	# and migrate only the playable identity to the four-class Knight roster.
	n=ClassProfiles.normalize(n)
	var rebuild_party:bool=is_instance_valid(companions) and companions.hero_party and companions.active_count()>0 and current_class!=n
	if rebuild_party:companions.dismiss()
	current_class = n
	if is_instance_valid(horse) and (riding or horse.has_meta(KnightWarhorse.META)):KnightWarhorse.apply(horse,n=="swordsman")
	if not is_instance_valid(hero): return
	if is_instance_valid(battle) and battle.melee_phase()>=0.:battle._cancel_melee()
	if is_instance_valid(battle) and battle.ranged_phase()>=0.:battle._cancel_ranged()
	if is_instance_valid(swimmer) and swimmer.active: swimmer.finish()
	if is_instance_valid(mounted_rider) and mounted_rider.active: mounted_rider.finish()
	var path:String=_player_model_path(n)
	var p: Vector3 = hero.position
	var r: float = hero.rotation.y
	if is_instance_valid(view_weapon): view_weapon.queue_free()
	if is_instance_valid(hero.visual):
		hero.remove_child(hero.visual)
		hero.visual.queue_free()
	hero.pivots.clear()
	hero.base.clear()
	var health_ratio: float = battle.health / maxf(1.0, battle.max_health)
	var profile: Dictionary = ClassProfiles.get_profile(n)
	battle.max_health = float(profile.hp)
	battle.health = clampf(health_ratio * battle.max_health, 0, battle.max_health)
	var mana_ratio: float = battle.mana / maxf(1.0, battle.max_mana)
	battle.max_mana = float(profile.mana)
	battle.mana = clampf(mana_ratio * battle.max_mana, 0, battle.max_mana)
	battle.melee_multiplier = float(profile.melee)
	class_agility = float(profile.agility)
	hero.configure(path, "hero", battle.max_health, p)
	if campaign.story.simple_knight and not campaign.survival:preload("res://combat/astra_knight_locomotion_v164.gd").apply(hero)
	hero.rotation.y = r
	if rebuild_party:companions.summon(3,true)
	_make_view_weapon()
	if ui.has_method("set_class"): ui.set_class(n)
	ui.set_sword_ready(hero.fallen_ready_visual,hero.sword_sheathed)
	torch_wanted=false
	ui.set_torch_state(hero.fallen_ready_visual and is_instance_valid(hero.hero_torch_pose),false)
	if mode == "play":
		message = "Class: " + str(profile.name)
		message_timer = 2

# Story milestones preserve the most recent bonfire instead of displacing
# the respawn point to the NPC or defeated boss. Manual rest still updates it.
func _on_story_milestone(chapter_changed:bool) -> void:
	if mode=="play" and not demo and not campaign.chill and not campaign.survival:
		_save_checkpoint(true)
		var lore:String=campaign.quest_lore() if chapter_changed else ""
		message=lore if not lore.is_empty() else campaign.goal()
		message_timer=4.0

func _save_checkpoint(keep_position:bool=false) -> bool:
	if is_instance_valid(sky_waygates) and sky_waygates.is_visiting():keep_position=true
	var p: Vector3 = interiors.exit_spawn(interior_kind) if not interior_kind.is_empty() else (saved_checkpoint if swimming else hero.position)
	if is_instance_valid(moonwake) and moonwake.onboard and moonwake.last_shore.is_finite():p=moonwake.last_shore
	if keep_position:
		if _in_demon_realm():p=saved_demon_checkpoint if demon_realm.guided_camp_enabled and saved_demon_checkpoint.is_finite() else demon_realm.entry_point()
		else:p=saved_checkpoint
	else:
		saved_checkpoint = Vector3(p.x, _floor_y(p), p.z)
		if _in_demon_realm() and demon_realm.guided_camp_enabled:saved_demon_checkpoint=saved_checkpoint
	var in_survival: bool = is_instance_valid(survival) and survival.active
	var path:String=CheckpointSlots.write_path(in_survival,campaign.chill)
	if path.is_empty():
		push_warning("Checkpoint not written: earlier Chill save could not be preserved.")
		return false
	var checkpoint: Dictionary = {"x": p.x, "y": p.y, "z": p.z, "class": current_class, "chill": campaign.chill, "keeper": campaign.tavernkeeper, "riel": campaign.riel, "fiend": campaign.fiend, "sigil": campaign.sigil, "scouts": campaign.scouts, "warriors": campaign.warriors, "undead": campaign.undead, "elites": campaign.elites, "rode": campaign.rode_storm, "beacon": campaign.beacon, "warden": campaign.warden, "regent": campaign.regent, "vespera": campaign.vespera, "marrow": campaign.marrow, "kaelen": campaign.kaelen, "ending": campaign.ending, "side_defeats": campaign.side_defeats, "world_hour": realm.day_night.get_hour(), "world_day": realm.day_night.day_count, "curse": cursed_colossi.save_state() if is_instance_valid(cursed_colossi) else {}, "health": battle.health, "mana": battle.mana, "max_mana": battle.max_mana, "coins": battle.coins, "xp": battle.experience, "flasks": battle.flasks, "weapon": battle.weapon_level, "armor": battle.armor_level, "loot": economy.save_state() if is_instance_valid(economy) else {}, "survival": survival.save_state() if in_survival else {}}
	for field in ["demon_ignis", "demon_king", "roster_defeats"]:
		if field in campaign: checkpoint[field] = campaign.get(field)
	if not in_survival:checkpoint["story"] = campaign.save_story()
	checkpoint["invasion"] = demon_invasion.save_state() if is_instance_valid(demon_invasion) else {}
	checkpoint["demon_realm"] = is_instance_valid(demon_realm) and demon_realm.active
	if checkpoint["demon_realm"] and saved_surface_checkpoint.is_finite():
		checkpoint["surface_checkpoint"] = {"x": saved_surface_checkpoint.x, "y": saved_surface_checkpoint.y, "z": saved_surface_checkpoint.z}
	return CheckpointSlots.write_checkpoint(path,checkpoint)

func _load_checkpoint(in_survival: bool = false, in_chill:bool=false) -> void :
	if is_instance_valid(moonwake) and moonwake.onboard:moonwake.force_release(true)
	var path:String=CheckpointSlots.read_path(in_survival,in_chill)
	if path.is_empty() or not FileAccess.file_exists(path):
		ui.request_start(in_chill, in_survival, in_survival, not in_survival and not in_chill)
		return
	var f: = FileAccess.open(path, FileAccess.READ)
	if not f:
		ui.request_start(in_chill, in_survival, in_survival, not in_survival and not in_chill)
		return
	var raw_save:String=f.get_as_text()
	f.close()
	var recovered_checkpoint:bool=path.ends_with(CheckpointSlots.PREVIOUS)
	var d=JSON.parse_string(raw_save)
	if not d is Dictionary or (in_chill and d.get("chill",false)!=true):
		ui.request_start(in_chill, in_survival, in_survival, not in_survival and not in_chill)
		return
	# Keep a private recovery copy of a legacy class save before any future
	# checkpoint overwrites the normalized four-class identity.
	var saved_class:String=str(d.get("class","swordsman"))
	if saved_class!=ClassProfiles.normalize(saved_class):
		var backup_path:String=path+".pre_four_classes"
		if not FileAccess.file_exists(backup_path):
			var legacy_copy:=FileAccess.open(backup_path,FileAccess.WRITE)
			if legacy_copy!=null:legacy_copy.store_string(raw_save)
	if in_survival: survival.activate();ui.set_creator_one_hit(creator_build)
	loading_checkpoint=true;fresh_simple_awakening=false
	start_game(bool(d.get("chill", false)), false)
	campaign.tavernkeeper = d.get("keeper", false)
	campaign.riel = d.get("riel", false)
	campaign.fiend = d.get("fiend", false)
	campaign.sigil = d.get("sigil", false)
	campaign.scouts = int(d.get("scouts", 0))
	campaign.warriors = int(d.get("warriors", 0))
	campaign.undead = int(d.get("undead", 0))
	campaign.elites = int(d.get("elites", 0))
	campaign.rode_storm = d.get("rode", false)
	campaign.beacon = d.get("beacon", false)
	beacon.lit = campaign.beacon
	campaign.warden = d.get("warden", false)
	campaign.regent = d.get("regent", false)
	campaign.vespera = d.get("vespera", false)
	campaign.marrow = d.get("marrow", false)
	campaign.kaelen = d.get("kaelen", false)
	campaign.ending = str(d.get("ending", ""))
	campaign.load_story(d.get("story", {}) if not in_survival else {})
	if not campaign.story.simple_knight or in_survival:simple_exploration_warm_cache.clear()
	if is_instance_valid(realm.day_night):realm.day_night.set_story_chiaroscuro(campaign.story.guided_start and not campaign.chill and not in_survival)
	if is_instance_valid(realm.day_night):realm.day_night.set_simple_day_grade(campaign.story.simple_knight and not in_survival)
	realm.set_simple_mossvale(campaign.story.simple_knight and not in_survival)
	realm.set_simple_face_bark(campaign.story.simple_knight and not in_survival)
	realm.set_simple_canopy(campaign.story.simple_knight and not in_survival)
	realm.set_simple_settlement_grade(campaign.story.simple_knight and not in_survival,villages)
	realm.set_simple_building_batch(campaign.story.simple_knight and not in_survival)
	castle.set_simple_mature_interior(campaign.story.simple_knight and not in_survival)
	if is_instance_valid(realm.terrain_fill):realm.terrain_fill.set_simple_woodland_surface(campaign.story.simple_knight and not in_survival)
	if is_instance_valid(realm.terrain_fill):realm.terrain_fill.set_story_stone_realism(campaign.story.guided_start and not campaign.chill and not in_survival)
	realm.set_guided_ashlar(campaign.story.guided_start and not campaign.chill and not in_survival)
	realm.set_story_gate_detail(campaign.story.guided_start and not campaign.chill and not in_survival)
	_set_ivo_story_appearance(campaign.story.guided_start and not campaign.chill and not in_survival)
	if is_instance_valid(battle):battle.configure_story_patrol_approach(campaign.story.guided_start and not campaign.chill and not in_survival)
	if is_instance_valid(battle):battle.configure_astra_goblin_meshes(campaign.story.simple_knight and not in_survival)
	if not in_survival:battle.restore_story_patrols()
	for field in ["demon_ignis", "demon_king", "roster_defeats"]:
		if d.has(field) and field in campaign: campaign.set(field, d[field])
	campaign.roster_defeats = preload("res://world/monster_roster_v13.gd").migrate_defeats(campaign.roster_defeats)
	if is_instance_valid(demon_invasion): demon_invasion.load_state(d.get("invasion", {}))
	if is_instance_valid(realm.day_night):
		realm.day_night.day_count = maxi(0, int(d.get("world_day", 0)))
		realm.day_night.set_hour(float(d.get("world_hour", 22.7)))
	if is_instance_valid(cursed_colossi):
		var cs = d.get("curse", {})
		if cs is Dictionary: cursed_colossi.load_state(cs)
	var side_data = d.get("side_defeats", {})
	if side_data is Dictionary: campaign.side_defeats = side_data
	for e in battle.enemies:
		if campaign.side_defeats.get(e.kind, false): e.dead = true;e.health = 0;e.hide()
	battle.sync_encounters()
	battle.skills_unlocked = campaign.riel
	battle.coins = int(d.get("coins", 0))
	battle.experience = maxi(0, int(d.get("xp", 0)))
	battle.player_level = battle.level_for_experience(battle.experience)
	battle.flasks = int(d.get("flasks", 3))
	battle.weapon_level = int(d.get("weapon", 0))
	battle.armor_level = int(d.get("armor", 0))
	_select_class("swordsman" if campaign.story.simple_knight else str(d.get("class", "swordsman")))
	battle.max_mana = maxf(battle.max_mana, float(d.get("max_mana", battle.max_mana)))
	battle.mana = clampf(float(d.get("mana", battle.max_mana)), 0.0, battle.max_mana)
	var loaded_health:float=float(d.get("health",battle.max_health))
	# Old Monster had 145 maximum HP. Preserve the actual remaining health
	# fraction rather than silently healing an existing wounded save to 100%.
	if saved_class.strip_edges().to_lower().trim_prefix("class_")=="monster":
		loaded_health=clampf(loaded_health/145.0,0.0,1.0)*battle.max_health
	battle.health = battle.max_health if creator_build else clampf(loaded_health, 0, battle.max_health)
	if is_instance_valid(economy): economy.load_state(d.get("loot", {}))
	if in_survival: survival.load_state(d.get("survival", {}))
	var p: = Vector3(float(d.get("x", 0)), float(d.get("y", 0.3)), float(d.get("z", 5)))
	if bool(d.get("demon_realm", false)) and not in_survival and is_instance_valid(demon_realm):
		_activate_demon_realm(p)
		var surface = d.get("surface_checkpoint", {})
		if surface is Dictionary and surface.has("x") and surface.has("z"):
			var prior: = Vector3(float(surface.x), float(surface.get("y", 0.0)), float(surface.z))
			if prior.is_finite() and absf(prior.x) < 7900.0 and absf(prior.z) < 7900.0: saved_surface_checkpoint = prior
		saved_checkpoint = player_body.position
	elif _legal_position(p):
		saved_checkpoint = p
		_teleport(p)
	loading_checkpoint=false
	if campaign.story.simple_knight and campaign.story.guided_start and campaign.story.awakening_stage==1 and not campaign.chill and not in_survival:
		_begin_nameless_awakening()
		if recovered_checkpoint:
			message="Previous checkpoint recovered · Rise."
			message_timer=5.0
	else:
		message = "Previous checkpoint recovered" if recovered_checkpoint else "Checkpoint loaded"
		message_timer = 4 if recovered_checkpoint else 3


func _shadow_afterimage(at: Vector3) -> void :
	if not hero.visual or first_person: return
	var shadow: Node3D = hero.visual.duplicate()
	add_child(shadow)
	shadow.position = at
	shadow.rotation.y = hero.rotation.y
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = Color(0.21, 0.1, 0.48, 0.28)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for mesh in shadow.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = mat
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for anim in shadow.find_children("*", "AnimationPlayer", true, false):
		anim.stop(true)
	get_tree().create_timer(0.35).timeout.connect(shadow.queue_free)


func _build_navigation_marker() -> void :
	navigation_marker = Node3D.new()
	add_child(navigation_marker)
	var mat: = StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.82, 0.22, 0.35)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.65, 0.1)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var column: = MeshInstance3D.new()
	var mesh: = CylinderMesh.new()
	mesh.top_radius = 0.035
	mesh.bottom_radius = 0.08
	mesh.height = 3.5
	mesh.radial_segments = 8
	column.mesh = mesh
	column.material_override = mat
	navigation_marker.add_child(column)
	column.position.y = 1.75
	navigation_marker.hide()

func _nearest_merchant() -> Dictionary:
	if is_instance_valid(survival) and survival.active: return {}
	if not interior_kind.is_empty(): return {}
	if is_instance_valid(palace):
		if hero.position.distance_to(palace.king_point()) < 3.0: return {"type": "king", "name": "King Aurelian", "position": palace.king_point()}
		for p in palace.guard_points():
			if hero.position.distance_to(p) < 2.4: return {"type": "guard", "name": "Royal Guard", "position": p}
	if is_instance_valid(settlement_life): return settlement_life.nearest_merchant(hero.position)
	return {}

func _merchant_action(action_name: String) -> void :
	if ui.modal != "merchant" or active_merchant.is_empty(): return
	var kind: String = active_merchant.type
	if not action_name.begins_with("merchant_" + kind + "_"): return
	if hero.position.distance_to(active_merchant.position) > 4.0: return
	if is_instance_valid(economy):
		var handled: String = economy.merchant_action(action_name)
		if not handled.is_empty(): ui.set_merchant_status(battle.coins, battle.player_level, handled);return
	var prices: Dictionary = {"merchant_potion_flask": 20, "merchant_potion_mana": 15, "merchant_tavern_rest": 10, "merchant_forge_weapon": 50, "merchant_forge_armor": 50, "merchant_skills_train": 40, "merchant_general_supply": 15}
	var price: int = prices.get(action_name, 0)
	if battle.coins < price:
		ui.set_merchant_status(battle.coins, battle.player_level, "Not enough gold.")
		return
	var feedback: = ""
	match action_name:
		"merchant_potion_flask":
			if battle.flasks >= 8: feedback = "Flask pouch is full.";price = 0
			else: battle.flasks += 1;feedback = "Healing Flask purchased."
		"merchant_potion_mana":
			if battle.max_mana >= 150: feedback = "Mana fully upgraded.";price = 0
			else: battle.max_mana = minf(150, battle.max_mana + 10);battle.mana = battle.max_mana;feedback = "Maximum MP +10."
		"merchant_tavern_rest":
			battle.health = battle.max_health;battle.mana = battle.max_mana;battle.stamina = 100;battle.flasks = maxi(3, battle.flasks);feedback = "Rested and supplied."
		"merchant_tavern_rumor": feedback = "Goblin royalty dwells in the western forest. The northern and eastern valleys hold ancient dragons."
		"merchant_forge_weapon": battle.weapon_level += 1;feedback = "Weapon reinforced. Level %d." % battle.weapon_level
		"merchant_forge_armor": battle.armor_level += 1;feedback = "Armor reinforced. Level %d." % battle.armor_level
		"merchant_skills_train":
			if battle.skills_unlocked: feedback = "Your three Eclipse skills are already unlocked.";price = 0
			else: battle.skills_unlocked = true;campaign.riel = true;feedback = "Eclipse magic learned."
		"merchant_skills_rumor": feedback = "Guard reflects hostile orbs. RIEL teaches the three Eclipse skills."
		"merchant_general_supply":
			if battle.flasks >= 8: feedback = "Supply pouch full.";price = 0
			else: battle.flasks = mini(8, battle.flasks + 2);feedback = "Two field flasks acquired."
		"merchant_general_sell":
			if battle.flasks <= 1: feedback = "Keep your last healing flask."
			else: battle.flasks -= 1;battle.coins += 6;feedback = "Sold a spare flask for 6 gold."
		"merchant_king_audience": feedback = "King Aurelian: The three cities are under my protection. Your keep is yours, Struggler."
		"merchant_guard_report": feedback = "The roads to town are open. Stay away from the ravine and beware goblins beyond the gates."
		_: return
	battle.coins -= price
	ui.set_merchant_status(battle.coins, battle.player_level, feedback)
	sound.cue("coin" if price > 0 else "bell", hero.position, -10)
