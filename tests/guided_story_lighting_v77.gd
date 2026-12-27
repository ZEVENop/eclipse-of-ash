extends SceneTree
var failures:int=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("MOOD77_PASS " if ok else "MOOD77_FAIL ")+msg)
 if not ok:failures+=1
func run():
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g);await process_frame
 g.start_game(false,false);g.set_physics_process(false)
 var realm:Node3D=g.realm
 var d:Node=realm.day_night
 d.set_cycle_enabled(false);d.set_hour(22.7)
 var old:Dictionary=d.sample_state()
 var sun:Node3D=realm.sun;var moon:Node3D=realm.moon
 var lantern_before:float=d.lantern_multiplier
 check(not d.story_chiaroscuro and absf(old.ambient-.73)<.001,"Original legacy night remains unchanged")
 d.set_story_chiaroscuro(true)
 var dark:Dictionary=d.sample_state()
 check(dark.ambient<old.ambient and dark.ambient>=.50 and dark.primary_energy<old.primary_energy and dark.primary_energy>=.70,"Guided night is darker but has visible ambient and moon key")
 check(dark.fog_density==old.fog_density and dark.daylight==old.daylight and dark.phase==old.phase and realm.sun==sun and realm.moon==moon and dark.moon_visible==old.moon_visible and d.lantern_multiplier==lantern_before,"Original sky objects, sky state, fog and lantern glow retained")
 d.set_hour(12.0)
 var new_day:Dictionary=d.sample_state()
 d.set_story_chiaroscuro(false)
 check(d.sample_state()==new_day,"Daytime presentation unchanged")
 g.campaign.story.guided_start=true
 g.start_game(false,false)
 check(d.story_chiaroscuro,"Actual story route enables its night grade")
 g._save_checkpoint(true);g._load_checkpoint();g.set_physics_process(false)
 check(d.story_chiaroscuro,"Resume restores grade from existing story save")
 g.start_game(true,false)
 check(not d.story_chiaroscuro,"Chill still uses original world lighting")
 print("MOOD77_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
