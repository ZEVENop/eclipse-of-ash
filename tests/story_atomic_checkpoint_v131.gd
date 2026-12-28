extends SceneTree
## Failure injection only within an isolated native test save directory.
## Real Story start, raw interaction, save/Continue; actual filesystem failures.
const Slots=preload("res://core/checkpoint_slots.gd")
var g:Node3D
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String)->bool:
 print(("ATOMIC131_PASS " if ok else "ATOMIC131_FAIL ")+msg)
 if not ok:failures+=1
 return ok
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func scene():
 if is_instance_valid(g):g.queue_free();await process_frame
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(6)
func bytes(path:String)->PackedByteArray:
 return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()
func put(path:String,raw:PackedByteArray):
 var f:=FileAccess.open(path,FileAccess.WRITE);f.store_buffer(raw);f.close()
func data(path:String)->Dictionary:
 var d=JSON.parse_string(FileAccess.get_file_as_string(path))
 return d if d is Dictionary else {}
func tap(b:Control):
 var e:=InputEventScreenTouch.new();e.index=17;e.position=root.get_final_transform()*b.get_global_rect().get_center();e.pressed=true
 root.push_input(e,false);await frames(2);e.pressed=false;root.push_input(e,false);await frames(8)
func dir(path:String)->int:
 return DirAccess.make_dir_absolute(ProjectSettings.globalize_path(path))
func remove_dir(path:String)->void:
 DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
func finish():
 print("ATOMIC131_RESULT ",failures);RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 await scene()
 for b in g.ui.menu.find_children("*","Button",true,false):
  if b.text=="NEW GAME  ·  STORY MISSION":b.pressed.emit();break
 g.ui.confirm_class();await frames(10)
 var first:=bytes(Slots.STORY);var prev:=Slots.STORY+Slots.PREVIOUS
 if not check(not first.is_empty() and data(Slots.STORY).story.awakening_stage==1 and bytes(prev).is_empty(),"Actual first awakening fully saved; no fabricated previous file"):await finish();return
 await tap(g.ui.action_buttons["talk"])
 var second:=bytes(Slots.STORY)
 check(not g.resting and data(Slots.STORY).story.awakening_stage==2 and bytes(prev)==first,"Actual raw Rise creates a new good save and retains prior exact bytes")
 check(g._save_checkpoint(true) and bytes(prev)==second and data(Slots.STORY).story.awakening_stage==2,"Actual subsequent checkpoint retains last valid fully written Story")
 var current:=bytes(Slots.STORY);var previous:=bytes(prev)
 print("ATOMIC131_HASH primary ",current.hex_encode().sha256_text()," previous ",previous.hex_encode().sha256_text())
 # Force actual write-open failure for the staged file. Primary and previous
 # are both untouched; no file is removed outside this isolated test.
 var staging:=Slots.STORY+".next"
 check(dir(staging)==OK,"Injected directory prevents opening staged path")
 check(not g._save_checkpoint(true) and bytes(Slots.STORY)==current and bytes(prev)==previous,"Real staging failure leaves both good files byte-identical")
 remove_dir(staging)
 var backing:=prev+".tmp"
 check(dir(backing)==OK,"Injected directory prevents opening backup staging path")
 check(not g._save_checkpoint(true) and bytes(Slots.STORY)==current and bytes(prev)==previous,"Real backup-stage failure also leaves both good files byte-identical")
 remove_dir(backing)
 # Abrupt truncation fixture simulates a damaged primary from an older build.
 var corrupt:PackedByteArray='{"x":1,"story":'.to_utf8_buffer()
 put(Slots.STORY,corrupt)
 check(Slots.has_story() and Slots.read_path(false,false)==prev and not Slots.has_chill(),"Malformed primary selects previous Story only")
 await scene()
 check(not g.ui.continue_button.disabled and g.ui.chill_continue_button.disabled,"Actual title Continue stays available after primary damage")
 await capture("01_recovery_available")
 g.ui.continue_button.pressed.emit();await frames(6)
 check(g.mode=="play" and not g.campaign.chill and not g.resting and g.campaign.story.awakening_stage==2 and g.campaign.goal().contains("Mara"),"Actual Continue recovers genuine Story at preceding good checkpoint")
 check(g.message.contains("Previous checkpoint recovered") and bytes(prev)==previous and bytes(Slots.STORY)==corrupt,"Recovery is clearly reported and does not modify backup or damaged primary")
 await capture("02_recovered_story")
 check(g._save_checkpoint(true) and data(Slots.STORY).story.awakening_stage==2 and bytes(prev)==previous,"Next valid checkpoint atomically replaces damaged primary, retains previous good bytes")
 var repaired:=bytes(Slots.STORY)
 put(prev,corrupt)
 check(Slots.read_path(false,false)==Slots.STORY and Slots.has_story(),"Damaged previous never overrides a good primary")
 check(g._save_checkpoint(true) and bytes(prev)==repaired,"Next successful save restores previous as exact last good primary")
 # Simulate an abandoned staged temp; it must never be a Continue candidate.
 put(Slots.STORY+".next","{}".to_utf8_buffer())
 check(Slots.read_path(false,false)==Slots.STORY,"Unfinished staged file never becomes a Continue candidate")
 check(not FileAccess.file_exists(Slots.CHILL) and not FileAccess.file_exists(Slots.SURVIVAL),"Story writes and recovery never create other mode saves")
 await finish()
