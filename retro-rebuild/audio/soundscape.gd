extends Node3D
var loops: AudioStreamPlayer
var files: Dictionary={}
var enabled=true
func _ready() -> void:
	for cue in ["ambience","sword","cannon","parry","thunder","hoof","bell","coin","wind","heartbeat"]:
		var path:String="res://assets/sound/"+str(cue)+".wav"
		if ResourceLoader.exists(path):files[cue]=load(path)
	loops=AudioStreamPlayer.new()
	add_child(loops)
	if files.has("ambience"):
		var stream:AudioStreamWAV=files["ambience"]
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin=0
		stream.loop_end=stream.data.size()/2
		loops.stream=stream
		loops.volume_db=-12
		loops.play()
func cue(name:String,p:Vector3,volume:float=0.0) -> void:
	if not enabled or not files.has(name):return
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
