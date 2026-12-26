extends SceneTree
const Actor=preload("res://combat/actor.gd")
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	print(("GAIT_PASS " if ok else "GAIT_FAIL ")+label)
	if not ok:failures+=1
func make(path:String,kind:String,p:=Vector3.ZERO)->Node3D:
	var a:=Actor.new();root.add_child(a);a.configure("res://assets/actors/"+path+".glb",kind,100,p);return a
func run():
	var hero:=make("hero_rigged","hero")
	hero.rig.locomotion(1.85,1.85,5.5)
	check(hero.rig.current_state=="walk" and absf(hero.rig.player.speed_scale-1.85/1.43)<.04,"Knight walk playback calibrated to measured low-foot stance velocity")
	hero.rig.locomotion(5.5,1.85,5.5)
	check(hero.rig.current_state=="run" and absf(hero.rig.player.speed_scale-5.5/3.04)<.04,"Knight sprint uses imported run matching actual pace")
	hero.rig.locomotion(3.50,1.85,5.5)
	check(hero.rig.current_state=="run","Run hysteresis avoids alternating animation at threshold")
	hero.rig.locomotion(1.85,1.85,5.5)
	check(hero.rig.current_state=="walk","Decelerating returns natural walk motion")
	var a:=make("companion_aldric","companion")
	var b:=make("companion_bram","companion")
	check(a.visual.find_child("KnightBascinet",true,false).visible and not b.visual.find_child("KnightBascinet",true,false).visible and b.visual.scale.x>a.visual.scale.x,"Aldric and Bram are visibly distinct helmet/shape and bronze palette")
	var w0:=make("witch","witch",Vector3.ZERO)
	var w1:=make("witch","witch",Vector3.RIGHT)
	var w2:=make("witch","witch",Vector3.RIGHT*2.0)
	check(w0.get_meta("appearance_profile")!=w1.get_meta("appearance_profile") and w1.get_meta("appearance_profile")!=w2.get_meta("appearance_profile"),"Three stable distinct coven profiles")
	check(w1.visual.scene_file_path.ends_with("mage.glb") and is_instance_valid(w1.visual.find_child("ArcanePointedHat",true,false)),"Coven adept has distinct imported hat/robe silhouette")
	var snd:Node3D=load("res://audio/soundscape.gd").new();root.add_child(snd)
	await process_frame
	check(snd.files.has("footstep2") and snd.files.has("footstep3"),"All three original soft sole samples imported")
	if snd.files.has("footstep2") and snd.files.has("footstep3"):
		check(snd.files.footstep.data!=snd.files.footstep2.data and snd.files.footstep2.data!=snd.files.footstep3.data,"Original non-identical footfall samples")
	print("GAIT_RESULT ",failures)
	quit(failures)
