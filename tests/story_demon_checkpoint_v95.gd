extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("DEMON95_PASS " if ok else "DEMON95_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func saved()->Dictionary:
 var f:=FileAccess.open("user://eclipse_blade.save",FileAccess.READ)
 if not f:return {}
 var d:Variant=JSON.parse_string(f.get_as_text())
 return d if d is Dictionary else {}
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(4)
 var anchor:Vector3=g.saved_checkpoint
 # Controlled native setup at the real portal; actual route separately tested.
 g._teleport(g.demon_realm.entry_world);await frames(4)
 g.action("talk");await frames(12)
 var d:Dictionary=saved()
 check(g._in_demon_realm() and bool(d.get("demon_realm",false)),"Actual guided portal talk immediately persists Demon Realm checkpoint")
 var saved_position:=Vector3(float(d.get("x",0)),float(d.get("y",0)),float(d.get("z",0)))
 check(saved_position.distance_to(g.demon_realm.entry_point())<.05,"Persisted safe real Demon Realm entry")
 var surface:Dictionary=d.get("surface_checkpoint",{})
 check(Vector3(float(surface.get("x",999)),float(surface.get("y",999)),float(surface.get("z",999))).distance_to(anchor)<.05,"Original surface bonfire saved separately")
 var before:String=FileAccess.get_file_as_string("user://eclipse_blade.save")
 g.queue_free();await process_frame
 var h:Node3D=load("res://main.tscn").instantiate();root.add_child(h);await frames(4)
 h.action("continue");await frames(12)
 check(h._in_demon_realm() and h.hero.position.distance_to(h.demon_realm.entry_point())<1.,"Real Continue resumes at safe pocket entry")
 check(FileAccess.get_file_as_string("user://eclipse_blade.save")==before and h.saved_surface_checkpoint.distance_to(anchor)<.05,"Restore does not rewrite or lose original surface checkpoint")
 h._teleport(h.demon_realm.return_point());await frames(4);h.action("talk");await frames(12)
 d=saved();saved_position=Vector3(float(d.get("x",0)),float(d.get("y",0)),float(d.get("z",0)))
 check(not h._in_demon_realm() and not bool(d.get("demon_realm",true)),"Actual return talk persists surface checkpoint")
 check(saved_position.distance_to(anchor)<.05,"Original surface bonfire remains the saved respawn position")
 print("DEMON95_RESULT ",failures)
 h.queue_free();await process_frame;quit(failures)
