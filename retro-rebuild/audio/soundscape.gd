extends Node3D
var loops: AudioStreamPlayer
var files: Dictionary={}
var enabled=true
var fallback_bgm:AudioStream
var personal_bgm:AudioStreamOggVorbis
var personal_selected:=false
func _ready() -> void:
	for cue in ["ambience","sword","cannon","parry","thunder","hoof","bell","coin","wind","heartbeat","spell","crackle"]:
		var path:String="res://assets/sound/"+str(cue)+".wav"
		if ResourceLoader.exists(path):files[cue]=load(path)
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
func toggle() -> void:
	enabled=not enabled
	loops.stream_paused=not enabled

func _exit_tree() -> void:
	if is_instance_valid(loops):
		loops.stop()
		loops.stream=null
	files.clear()

func toggle_music() -> void:
	if is_instance_valid(loops):
		loops.stream_paused=not loops.stream_paused


func toggle_music_source()->bool:
	if not personal_bgm or not fallback_bgm:return false
	personal_selected=not personal_selected
	var paused:bool=loops.stream_paused
	loops.stop()
	loops.stream=personal_bgm if personal_selected else fallback_bgm
	loops.play()
	loops.stream_paused=paused
	return personal_selected
