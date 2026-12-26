extends SceneTree
const T=preload("res://world/traversal_surfaces_v19.gd")
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("SKYWARD22_PASS " if ok else "SKYWARD22_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int)->void:
 for j in range(n):await physics_frame
func key(code:int,pressed:bool)->void:
 var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=pressed
 Input.parse_input_event(e);Input.flush_buffered_events()
func run():
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g);await frames(4)
 g.start_game(false,false);await frames(5)
 var w:Node3D=g.sky_waygates
 check(not g.creator_build and not is_instance_valid(g.creator_editor),"Actual normal Player mode, no Creator system needed")
 check(w.gates.size()==3,"Three optional safe ground/sky paired gates")
 if w.gates.size()!=3:quit(1);return
 var checkpoint:Vector3=g.saved_checkpoint
 var before_act:int=g.campaign.act
 g._save_checkpoint(true)
 for i in range(w.gates.size()):
  var entry:Dictionary=w.gates[i]
  g._teleport(entry.ground,true);await frames(6)
  check(g.battle._safe(g.hero.position) and g.grounded and w.context().contains("ASCEND"),"Gate "+str(i)+" reachable on actual safe terrain with normal TALK context")
  if i==0:
   g.action("mount");await frames(2)
   g.action("talk");await frames(4)
   check(not w.is_visiting() and g.riding and g.message.contains("Dismount"),"Mounted player cannot accidentally ascend")
   g.action("mount");await frames(5)
  g.action("talk");await frames(6)
  check(w.active_index==i and bool(entry.castle.get_meta("skyward_locked",false)) and g.hero.position.distance_to(entry.castle.to_global(Vector3(3.6,.10,10.95)))<1.0,"Actual contextual TALK ascends to capsule-clear physical terrace "+str(i))
  check(g.saved_checkpoint==checkpoint and g.campaign.act==before_act,"Sky visit preserves existing ground checkpoint and story act")
  if i==0:
   var before:Vector3=g.hero.position
   key(KEY_W,true);await frames(26);key(KEY_W,false);await frames(6)
   check(g.hero.position.distance_to(before)>.55 and g.grounded and T.structural_support(g,g.hero.position,.4),"Real normal walking on sky terrace after teleport")
   key(KEY_S,true);await frames(24);key(KEY_S,false);await frames(5)
   # Pause during visit, save via actual game save API, resume.
   g.ui.open_overlay("settings");g._save_checkpoint();await frames(3)
   var save:Variant=JSON.parse_string(FileAccess.get_file_as_string("user://eclipse_blade.save"))
   check(save is Dictionary and absf(float(save.y)-checkpoint.y)<.20 and absf(float(save.z)-checkpoint.z)<.20 and w.is_visiting(),"Pause/save on sky preserves ground save and visit")
   g.ui.close_overlay()
  await create_timer(1.05).timeout
  # Test the actual contextual return while near the same pad. For the walking
  # loop allow a small corrective normal movement if the keys drifted.
  if g.hero.position.distance_to(w.return_point())>=1.9:
   g._teleport(w.return_point(),true);await frames(4)
  check(w.context().contains("RETURN"),"Return TALK context remains available after sky visit")
  print("SKYWARD_RETURN_BEFORE ",i," active=",w.active_index," pos=",g.hero.position," target=",w.return_point()," cooldown=",w.cooldown_until-Time.get_ticks_msec()," grounded=",g.grounded," riding=",g.riding," modal=",g.ui.modal)
  g.action("talk");await frames(6)
  print("SKYWARD_RETURN_AFTER ",i," active=",w.active_index," pos=",g.hero.position," gate=",entry.ground," busy=",w.busy," msg=",g.message," grounded=",g.grounded)
  check(not w.is_visiting() and not bool(entry.castle.get_meta("skyward_locked",false)) and g.hero.position.distance_to(entry.ground)<2.7,"Same-pair return lands at original ground gate "+str(i))
  check(g.saved_checkpoint==checkpoint,"Roundtrip did not overwrite checkpoint")
  await create_timer(1.05).timeout
 # Enter one more time and exercise actual saved-game Continue from the sky.
 var e0:Dictionary=w.gates[0]
 g._teleport(e0.ground,true);await frames(5);g.action("talk");await frames(6)
 check(w.is_visiting(),"Further optional visit works")
 g._save_checkpoint()
 g._load_checkpoint(false);await frames(8)
 check(not w.is_visiting() and g.hero.position.distance_to(checkpoint)<1.0 and not bool(e0.castle.get_meta("skyward_locked",false)),"Continue after sky save restores durable ground checkpoint, unlocks castle")
 # Actual normal death sequence starts in the sky; no manual warp to rescue.
 g._teleport(e0.ground,true);await frames(6);g.action("talk");await frames(6)
 check(w.is_visiting(),"Sky death test entered through ordinary gate")
 g._die_from_fall("WAYGATE QA FALL");await frames(110)
 check(not w.is_visiting() and g.hero.position.distance_to(checkpoint)<1.5 and g.battle.health>0,"Actual death timer recovers to original ground checkpoint and clears sky lock")
 g.survival.activate();g._teleport(e0.ground,true);await frames(6)
 g.action("talk");await frames(4)
 check(not w.is_visiting() and w.context().is_empty(),"Survival cannot use optional normal-mode sky gates")
 print("SKYWARD22_RESULT ",failures)
 quit(failures)
