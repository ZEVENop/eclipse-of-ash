extends SceneTree
## Actual AudioServer mix regression independent of the heavy world loader.
var failures:=0
var frames_count:=0
var peaks:Array[float]=[]
var events:Array[String]=[]
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	print(("MIXER_PASS " if ok else "MIXER_FAIL ")+label)
	if not ok:failures+=1
func measure(capture:AudioEffectCapture,milliseconds:int)->float:
	var deadline:=Time.get_ticks_msec()+milliseconds
	var max_peak:=0.0
	while Time.get_ticks_msec()<deadline:
		var available:=capture.get_frames_available()
		if available>0:
			var samples:PackedVector2Array=capture.get_buffer(available)
			frames_count+=samples.size()
			for sample in samples:max_peak=maxf(max_peak,maxf(absf(sample.x),absf(sample.y)))
		await process_frame
	return max_peak
func run()->void:
	var snd=load("res://audio/soundscape.gd").new()
	root.add_child(snd)
	await process_frame
	check(snd.files.has("hoof") and snd.files.has("footstep"),"Imported two different sounds")
	var bus_idx:=AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus_idx,"MovementAudioVerification")
	var capture:=AudioEffectCapture.new()
	capture.buffer_length=1.0
	AudioServer.add_bus_effect(bus_idx,capture)
	for voice in snd.movement_voices:voice.bus="MovementAudioVerification"
	snd.toggle_music()
	check(snd.enabled and snd.loops.stream_paused,"Music mute independent from movement")
	snd.movement_cue_played.connect(func(cue_name:String,voice:AudioStreamPlayer):
		events.append(cue_name)
		check(voice.playing,"Active non-spatial playback "+cue_name)
	)
	await create_timer(.05).timeout
	capture.clear_buffer()
	snd.update_movement(.016,1.85,true,false,false)
	var foot_peak:float=await measure(capture,350)
	check(foot_peak>.01,"Mixed footstep PCM peak %.4f"%foot_peak)
	snd.update_movement(.4,0.0,true,false,false)
	var prev:=events.size()
	snd.update_movement(.5,4.0,false,false,true)
	check(events.size()==prev,"No airborne footsteps")
	await create_timer(.05).timeout
	capture.clear_buffer()
	snd.update_movement(.016,8.8,true,true,false)
	var hoof_peak:float=await measure(capture,350)
	check(hoof_peak>.01,"Mixed hoof PCM peak %.4f"%hoof_peak)
	snd.toggle()
	prev=events.size()
	snd.update_movement(.5,8.8,true,true,true)
	check(events.size()==prev,"Explicit master mute stops movement")
	snd.toggle()
	check(snd.enabled and snd.loops.stream_paused,"Re-enabling master does not override BGM preference")
	check(events==["footstep","hoof"],"Distinct grounded cue event sequence")
	check(snd.movement_voices.size()==3,"Three fixed player voices")
	print("MIXER_COUNTS ",events," peaks=",foot_peak,"/",hoof_peak," mixed_frames=",frames_count)
	snd.queue_free();await process_frame
	AudioServer.remove_bus(bus_idx)
	capture=null
	await process_frame
	print("MIXER_RESULT ",failures)
	quit(failures)
