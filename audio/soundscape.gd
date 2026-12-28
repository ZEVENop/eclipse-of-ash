extends Node3D
## Player movement is deliberately non-positional: footsteps and hoofbeats belong
## to the player's own body, and must stay audible in either FPP/TPP camera mode.
## Reuse a tiny voice pool rather than allocate/free a node for every step.
signal movement_cue_played(cue_name:String,voice:AudioStreamPlayer)
signal landing_cue_played(surface:String,drop:float,voice:AudioStreamPlayer)
var movement_voices:Array[AudioStreamPlayer]=[]
var movement_voice_index:=0
var combat_voices:Array[AudioStreamPlayer]=[]
var combat_voice_index:=0
var combat_streams:Dictionary={}
var movement_phase:=0
var last_movement_surface:="default"
var movement_timer:=0.0
var movement_idle:=0.0
const CONTACT_PITCHES:=[.98,1.05,.94,1.02]
var was_moving:=false
var was_riding:=false
var loops: AudioStreamPlayer
# Original V5 approved actor cues, reused only where the story dialogue
# actually matches. One bounded non-positional voice and gentle music duck.
const NPC_DIALOGUE_IDS:Array[String]=["09_soldier","10_mara","17_brann","19_brann","04_king","ivo_recalled_homecoming","mara_recalled_homecoming","king_recalled_bargain"]
const VoiceEnvelope=preload("res://audio/story_voice_envelopes.gd")
var dialogue_voice:AudioStreamPlayer
var dialogue_streams:Dictionary={}
var dialogue_cue:String=""
var dialogue_bgm_volume:float=-12.0
var files: Dictionary={}
var enabled=true
var music_enabled:=true
var fallback_bgm:AudioStream
var personal_bgm:AudioStreamOggVorbis
var personal_selected:=false
func _ready() -> void:
	for cue in ["ambience","sword","cannon","parry","thunder","hoof","footstep","footstep2","footstep3","bell","coin","wind","heartbeat","spell","crackle"]:
		var path:String="res://assets/sound/"+str(cue)+".wav"
		if ResourceLoader.exists(path):files[cue]=load(path)
	for surface in ["stone","earth"]:
		var landing_path:String="res://assets/sound/ground_contacts/landing_"+surface+".wav"
		if ResourceLoader.exists(landing_path):files["landing_"+surface]=load(landing_path)
		for i in range(1,4):
			var cue_name:="sole_%s%d"%[surface,i]
			var path:="res://assets/sound/ground_contacts/"+cue_name+".wav"
			if ResourceLoader.exists(path):files[cue_name]=load(path)
	for i in range(3):
		var voice:=AudioStreamPlayer.new()
		voice.name="MovementVoice_%d"%i
		add_child(voice)
		movement_voices.append(voice)
	for i in range(3):
		var voice:=AudioStreamPlayer.new();voice.name="BladeVoice_%d"%i
		add_child(voice);combat_voices.append(voice)
	for cue in ["blade_ready","blade_swing","blade_contact"]:
		for heavy in [false,true]:
			combat_streams[cue+str(heavy)]=_synth_blade(cue,heavy)
	dialogue_voice=AudioStreamPlayer.new()
	dialogue_voice.name="OriginalStoryVoice"
	dialogue_voice.volume_db=-1.5
	add_child(dialogue_voice)
	dialogue_voice.finished.connect(_dialogue_finished)
	loops=AudioStreamPlayer.new()
	add_child(loops)
	if files.has("ambience"):
		var stream:AudioStreamWAV=files["ambience"]
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin=0
		stream.loop_end=stream.data.size()/2
		fallback_bgm=stream
		loops.stream=stream
		# Optional user-owned music hook: no copyrighted track bundled in public build.
		if ResourceLoader.exists("res://audio/bgm_golden_brown.ogg"):
			personal_bgm=load("res://audio/bgm_golden_brown.ogg") as AudioStreamOggVorbis
			if personal_bgm:personal_bgm.loop=true
		loops.volume_db=-12
		loops.play()
func update_movement(dt:float,speed:float,grounded:bool,riding:bool,sprint:bool,surface:String="default") -> void:
	# speed comes from actual CharacterBody displacement, not the input vector:
	# no footsteps while pushing against a wall, suspended in air or standing still.
	var advancing:=grounded and speed>0.40
	movement_timer=maxf(0.0,movement_timer-dt)
	if not enabled or not advancing:
		# Preserve rhythm across brief uneven-floor contacts; a sustained idle or
		# jump resets it so the next real contact gives immediate feedback.
		movement_idle+=dt
		if not enabled or movement_idle>.18:
			was_moving=false
			movement_timer=0.0
		return
	movement_idle=0.0
	if not was_moving or was_riding!=riding:
		movement_timer=0.0
		movement_phase=0
	was_moving=true
	was_riding=riding
	if movement_timer>0.0:return
	# Scale cadence with actual metres per second, with realistic stride bounds.
	# Horse rhythm differentiates a slow walk from a faster canter; no burst catch-up.
	var interval:float
	if riding:
		interval=clampf(.39-speed*.016,.16,.35)
	else:
		interval=clampf(.74-speed*.087,.25,.65)
		if sprint:interval=minf(interval,.34)
	movement_timer=interval
	_play_movement("hoof" if riding else "footstep",riding,surface)

func _play_movement(cue_name:String,riding:bool,surface:String="default")->void:
	if movement_voices.is_empty() or not files.has(cue_name):return
	var a:AudioStreamPlayer=movement_voices[movement_voice_index]
	movement_voice_index=(movement_voice_index+1)%movement_voices.size()
	a.stop()
	var sample:=cue_name
	if not riding and movement_phase%3!=0:
		var alternate:="footstep%d"%(movement_phase%3+1)
		if files.has(alternate):sample=alternate
	last_movement_surface="hoof" if riding else "default"
	if not riding and surface in ["stone","earth"]:
		var variant:="sole_%s%d"%[surface,movement_phase%3+1]
		if files.has(variant):
			sample=variant;last_movement_surface=surface
	a.set_meta("movement_surface",last_movement_surface)
	a.stream=files[sample]
	# Small deterministic left/right/contact variation, no RNG per physics frame.
	a.pitch_scale=CONTACT_PITCHES[movement_phase%CONTACT_PITCHES.size()]
	# Match actual mixed standing/walking and mounted loudness. The
	# old faster hoof cadence was about 11 dB louder than walking.
	# Bring foot contact forward and soften hoof peaks without mute.
	a.volume_db=-11.0 if riding else -5.0
	movement_phase+=1
	a.play()
	movement_cue_played.emit(cue_name,a)

func grounded_landing(surface:String,drop:float)->void:
	# Reuse the existing fixed movement pool. Suppress duplicate immediate
	# gait sounds after the actual impact, without altering horse or legacy gait.
	var clip:="landing_"+surface
	if not enabled or movement_voices.is_empty() or not files.has(clip):return
	var a:AudioStreamPlayer=movement_voices[movement_voice_index]
	movement_voice_index=(movement_voice_index+1)%movement_voices.size()
	a.stop();a.stream=files[clip];a.pitch_scale=1.
	a.volume_db=lerpf(-5.,-1.5,clampf((drop-.45)/2.8,0.,1.))
	a.set_meta("movement_surface",surface)
	a.play()
	was_moving=true;was_riding=false;movement_idle=0.
	movement_timer=maxf(.25,movement_timer)
	landing_cue_played.emit(surface,drop,a)

func cue(name:String,p:Vector3,volume:float=0.0) -> void:
	if not enabled:return
	if not files.has(name):
		name="parry" if name=="spell" else "wind"
		if not files.has(name):return
	var a:=AudioStreamPlayer3D.new()
	add_child(a)
	a.global_position=p
	a.stream=files[name]
	a.volume_db=volume
	a.unit_size=5
	a.max_distance=65
	a.finished.connect(a.queue_free)
	a.play()
func _synth_blade(cue:String,heavy:bool)->AudioStreamWAV:
	# Original procedural foley; quiet leather draw, air displacement, then
	# low physical impact under a short bright metal transient.
	var rate:=22050
	var duration:float=.09 if cue=="blade_ready" else (.25 if heavy else .19) if cue=="blade_swing" else (.23 if heavy else .15)
	var n:=roundi(duration*rate);var data:=PackedByteArray();data.resize(n*2)
	var rng:=RandomNumberGenerator.new();rng.seed=333 if heavy else 190
	var smooth:=0.
	for i in range(n):
		var t:float=float(i)/rate;var f:=t/duration
		var noise:=rng.randf_range(-1.,1.);smooth=lerpf(smooth,noise,.095)
		var sample:=0.
		if cue=="blade_ready":
			sample=(noise-smooth)*sin(PI*f)*.075+smooth*.20*sin(PI*f)
		elif cue=="blade_swing":
			var env:=pow(sin(PI*f),1.9)
			sample=(smooth*.62+(noise-smooth)*(.19+.12*f))*env
			sample+=sin(TAU*(105.*t+80.*t*t))*env*.09*(1.35 if heavy else 1.)
		else:
			var bass:=sin(TAU*((62. if heavy else 87.)*t-36.*t*t))*exp(-t*23.)
			var metal:=sin(TAU*1580.*t)*exp(-t*46.)*.15+sin(TAU*2910.*t)*exp(-t*74.)*.07
			var transient:=noise*exp(-t*96.)*.32
			sample=(bass*.40+metal+transient+smooth*exp(-t*34.)*.23)*minf(t*1800.,1.)
		data.encode_s16(i*2,clampi(roundi(sample*32767.),-32767,32767))
	var stream:=AudioStreamWAV.new();stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate=rate;stream.data=data;return stream

func combat_cue(cue:String,heavy:bool,serial:int)->void:
	if not enabled or combat_voices.is_empty():return
	var stream:AudioStreamWAV=combat_streams.get(cue+str(heavy))
	if not is_instance_valid(stream):return
	var voice:=combat_voices[combat_voice_index];combat_voice_index=(combat_voice_index+1)%combat_voices.size()
	voice.stop();voice.stream=stream
	voice.pitch_scale=(.90 if heavy else 1.)+[.02,-.035,.045,-.01][serial%4]
	voice.volume_db=(-9. if cue=="blade_ready" else (-4. if cue=="blade_swing" else 0.))
	voice.play()

func play_dialogue(id:String)->bool:
	stop_dialogue()
	if not enabled or not NPC_DIALOGUE_IDS.has(id) or not is_instance_valid(dialogue_voice):return false
	if not dialogue_streams.has(id):
		var path:String="res://assets/sound/story/"+id+".ogg"
		if not ResourceLoader.exists(path):return false
		dialogue_streams[id]=load(path)
	var stream:AudioStream=dialogue_streams[id]
	if stream==null:return false
	dialogue_cue=id
	if is_instance_valid(loops):
		dialogue_bgm_volume=loops.volume_db
		loops.volume_db=dialogue_bgm_volume-8.0
	dialogue_voice.stream=stream
	dialogue_voice.play()
	return true

func has_active_dialogue()->bool:
	return enabled and is_instance_valid(dialogue_voice) and dialogue_voice.playing and not dialogue_cue.is_empty()

func dialogue_playback_time()->float:
	if not has_active_dialogue():return -1.0
	# Synchronize to audible playback, not a game-world clock.
	return dialogue_voice.get_playback_position()+AudioServer.get_time_since_last_mix()-AudioServer.get_output_latency()

func dialogue_mouth_amount()->float:
	if not has_active_dialogue():return 0.0
	# A silent breath/pause or stopped voice closes the jaw.
	return VoiceEnvelope.sample(dialogue_cue,dialogue_playback_time())

func _dialogue_finished()->void:
	if not dialogue_cue.is_empty() and is_instance_valid(loops):loops.volume_db=dialogue_bgm_volume
	dialogue_cue=""

func stop_dialogue()->void:
	if is_instance_valid(dialogue_voice):dialogue_voice.stop();dialogue_voice.stream=null
	_dialogue_finished()

func toggle() -> void:
	enabled=not enabled
	if is_instance_valid(loops):loops.stream_paused=not enabled or not music_enabled
	if not enabled:
		stop_dialogue()
		for voice in movement_voices:voice.stop()
		for voice in combat_voices:voice.stop()
		was_moving=false
		movement_timer=0.0

func _exit_tree() -> void:
	stop_dialogue()
	dialogue_streams.clear()
	if is_instance_valid(loops):
		loops.stop()
		loops.stream=null
	for voice in movement_voices:
		if is_instance_valid(voice):
			voice.stop()
			voice.stream=null
	movement_voices.clear()
	for voice in combat_voices:
		if is_instance_valid(voice):voice.stop();voice.stream=null
	combat_voices.clear();combat_streams.clear()
	files.clear()

func toggle_music() -> void:
	music_enabled=not music_enabled
	if is_instance_valid(loops):
		loops.stream_paused=not enabled or not music_enabled


func toggle_music_source()->bool:
	if not personal_bgm or not fallback_bgm:return false
	personal_selected=not personal_selected
	var paused:bool=loops.stream_paused
	loops.stop()
	loops.stream=personal_bgm if personal_selected else fallback_bgm
	loops.play()
	loops.stream_paused=paused
	return personal_selected
