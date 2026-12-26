extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("V12_START_PASS " if ok else "V12_START_FAIL ")+msg)
 if not ok:failures+=1
func wait_frames(n:int):
 for i in range(n):await physics_frame
func press(container:Node,prefix:String)->bool:
 for child in container.get_children():
  if child is Button and child.text.begins_with(prefix):child.pressed.emit();return true
 return false
func run():
 var game:Node3D=load("res://main.tscn").instantiate()
 root.add_child(game);await wait_frames(2)
 game.start_game(false,false);game.battle.coins=11;game._save_checkpoint()
 var old:=FileAccess.get_file_as_string("user://eclipse_blade.save")
 game.queue_free();await process_frame
 game=load("res://main.tscn").instantiate();root.add_child(game);await wait_frames(2)
 check(press(game.ui.menu,"SURVIVAL"),"Actual title SURVIVAL button opens class picker")
 check(game.ui.modal=="class" and game.ui.pending_survival,"Class selector carries survival mode")
 game.ui.preview_selected_class("mage");game.ui.class_begin.pressed.emit()
 check(game.mode=="play" and game.survival.active and game.current_class=="mage","Class BEGIN starts separate Survival gameplay")
 check(not is_instance_valid(game.intro),"Survival never plays the approved Normal cinematic")
 check(not root.disable_3d and game.realm.process_mode!=Node.PROCESS_MODE_DISABLED,"Survival starts with live world rendering and simulation")
 await wait_frames(3)
 check(game.mode=="play" and game.ui.mode=="play" and game.survival.active and not game.battle._safe(game.hero.position),"Direct start enters infected world, not normal campaign")
 game.set_physics_process(false)
 game.battle.coins=27;game.economy._add("bandage",2);game.survival.defeated["0:0"]=true
 game._save_checkpoint()
 check(FileAccess.file_exists("user://eclipse_survival.save") and FileAccess.get_file_as_string("user://eclipse_blade.save")==old,"Separate survival save never overwrites normal checkpoint")
 game.queue_free();await process_frame
 game=load("res://main.tscn").instantiate();root.add_child(game);await wait_frames(2)
 check(not game.ui.survival_continue_button.disabled,"Survival continue enabled independently")
 game.ui.survival_continue_button.pressed.emit();await wait_frames(3)
 check(game.mode=="play" and game.survival.active and game.battle.coins==27 and game.economy.count("bandage")==2 and game.survival.defeated.has("0:0") and game.current_class=="mage","Actual survival CONTINUE restores mode, class, bag, currency, cleared enemy")
 print("V12_START_RESULT ",failures)
 game.queue_free();await process_frame
 quit(failures)
