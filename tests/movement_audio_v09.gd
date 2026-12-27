extends SceneTree
## Regression for player-owned movement SFX using real gameplay input and an
## isolated AudioServer capture bus. No scene/camera position injection during
## each walk/ride, and no synthetic test PCM substituted for in-game streams.
var failures:=0
var counts:Dictionary={"footstep":0,"hoof":0}
var contact_violations:=0
var voices_seen:Array[AudioStreamPlayer]=[]
var game:Node3D
var capture:AudioEffectCapture
var captured_peak:=0.0

func _initialize()->void:call_deferred("run")
func frames(n:int)->void:
	for i in range(n):await physics_frame
# A rider at cruise 8.8 m/s takes about 30 physics ticks to coast
# to rest at 18 m/s². A fixed 20-frame wait can still be moving
# (the actual body displacement was 2.8 m/s at that checkpoint).
# Wait for measured physical rest, then test the original silence condition.
func wait_for_physical_stop(max_frames:int=90)->bool:
	var settled:=0
	for i in range(max_frames):
		await physics_frame
		var delta:Vector3=game.player_body.get_position_delta()
		var actual_speed:float=Vector2(delta.x,delta.z).length()*float(Engine.physics_ticks_per_second)
		if game.grounded and actual_speed<.10 and game.velocity.length()<.10:
			settled+=1
		else:settled=0
		if settled>=6:return true
	return false

func check(ok:bool,label:String)->void:
	print(("MOVE_AUDIO_PASS " if ok else "MOVE_AUDIO_FAIL ")+label)
	if not ok:failures+=1
func key(code:int,down:bool)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	Input.parse_input_event(e)

func on_contact(cue_name:String,voice:AudioStreamPlayer)->void:
	counts[cue_name]+=1
	if not game.grounded or not voice.playing:contact_violations+=1
	if voice not in voices_seen:voices_seen.append(voice)

func peak_capture()->float:
	var peak:=0.0
	var available:=capture.get_frames_available()
	while available>0:
		var samples:PackedVector2Array=capture.get_buffer(mini(available,8192))
		for sample in samples:
			peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)))
		available=capture.get_frames_available()
	return peak

func capture_window(milliseconds:int)->float:
	var deadline:=Time.get_ticks_msec()+milliseconds
	var peak:=0.0
	while Time.get_ticks_msec()<deadline:
		peak=maxf(peak,peak_capture())
		await process_frame
	return maxf(peak,peak_capture())

func run()->void:
	game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await frames(5)
	game.start_game(true,false)
	await frames(6)
	var snd:Node3D=game.sound
	check(snd.files.has("footstep") and snd.files.has("hoof"),"Both generated movement resources imported")
	check(snd.files.get("footstep")!=snd.files.get("hoof"),"Footstep and hoof are distinct audio streams")
	check(snd.movement_voices.size()==3,"Only three reusable movement voices")
	var bus_idx:=AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(bus_idx,"MovementAudioVerification")
	capture=AudioEffectCapture.new()
	capture.buffer_length=2.0
	AudioServer.add_bus_effect(bus_idx,capture)
	for voice in snd.movement_voices:voice.bus="MovementAudioVerification"
	snd.movement_cue_played.connect(on_contact)
	game.action("music")
	check(snd.loops.stream_paused and snd.enabled,"BGM mute doesn't mute local SFX")
	var z:=14.0
	game._teleport(Vector3(game.realm.path_x(z),game.realm.road_y(z),z))
	await frames(8)
	game.camera_yaw=0.0
	game.smooth_yaw=0.0
	var feet_before:int=counts.footstep
	var hooves_before:int=counts.hoof
	capture.clear_buffer()
	key(KEY_W,true)
	var foot_peak:float=await capture_window(1100)
	key(KEY_W,false)
	await frames(15)
	check(counts.footstep>feet_before and counts.hoof==hooves_before,"Real walk emits footstep, never hoof")
	check(foot_peak>.01,"Footstep PCM actually reaches audio mixer, peak %.4f"%foot_peak)
	check(await wait_for_physical_stop(),"Player physically reaches stable rest after release")
	var at_rest:int=counts.footstep
	await frames(35)
	check(counts.footstep==at_rest,"Stationary player emits no footsteps")
	game.action("view")
	await frames(4)
	check(game.first_person,"FPP toggle engaged")
	feet_before=counts.footstep;capture.clear_buffer()
	key(KEY_W,true)
	var first_peak:float=await capture_window(850)
	key(KEY_W,false)
	await frames(15)
	check(counts.footstep>feet_before and first_peak>.01,"FPP walking has local audible footstep, peak %.4f"%first_peak)
	game.action("mount");await frames(6)
	check(game.riding,"Real mounted state")
	feet_before=counts.footstep
	hooves_before=counts.hoof
	capture.clear_buffer()
	key(KEY_W,true)
	var hoof_peak:float=await capture_window(1350)
	key(KEY_W,false)
	await frames(22)
	check(counts.hoof>hooves_before and counts.footstep==feet_before,"Actual mounted ride emits hoof, never footstep")
	check(hoof_peak>.01,"Mounted hoof PCM actually reaches audio mixer, peak %.4f"%hoof_peak)
	game.action("view");await frames(4)
	check(not game.first_person,"TPP toggle engaged")
	hooves_before=counts.hoof
	key(KEY_W,true)
	await frames(12)
	game.action("jump")
	var saw_air:=false
	for i in range(80):
		await physics_frame
		saw_air=saw_air or not game.grounded
	key(KEY_W,false)
	await frames(20)
	check(saw_air and counts.hoof>hooves_before,"Mounted jump/landing retains grounded hoof rhythm")
	check(contact_violations==0,"Every emitted movement cue is grounded and playing")
	check(await wait_for_physical_stop(),"Horse physically reaches stable rest after release")
	hooves_before=counts.hoof
	await frames(35)
	check(counts.hoof==hooves_before,"Stationary horse emits no hoofbeats")
	check(voices_seen.size()<=3 and snd.movement_voices.size()==3,"No new player audio nodes allocated per contact")
	print("MOVE_AUDIO_COUNTS ",counts," peaks=",foot_peak,"/",first_peak,"/",hoof_peak)
	game.queue_free()
	await process_frame
	AudioServer.remove_bus(bus_idx)
	print("MOVE_AUDIO_RESULT ",failures)
	quit(failures)
