extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in range(n):await physics_frame
func check(ok:bool,label:String):
 print(("DEMON_SAVE_PASS " if ok else "DEMON_SAVE_FAIL ")+label)
 if not ok:failures+=1
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(3);g.start_game(false,false);await frames(2)
 var surface:=Vector3(g.realm.path_x(5.),g.realm.road_y(5.),5.)
 g._teleport(surface);g._save_checkpoint();var prior_surface:Vector3=g.saved_checkpoint
 check(not g.demon_realm.active,"normal saved checkpoint before portal")
 g._activate_demon_realm();await frames(3)
 var destination:Vector3=g.demon_realm.spawn_points()[1];g._teleport(destination);await frames(3)
 g.campaign.warden=true;g.campaign.demon_ignis=true;g.campaign.roster_defeats["golden_slime"]=true
 g.battle.coins=377;g.economy._add("demon_essence",3);g.economy._add("crystal_armor",1);g.economy.use_item("crystal_armor")
 var drop_point:=destination+Vector3(1.8,0,0);drop_point.y=g.demon_realm.height_at(drop_point.x,drop_point.z)
 g.economy._create_drop(drop_point,12,{"hellfire_core":1});var saved:Vector3=g.hero.position
 g._save_checkpoint();var raw=JSON.parse_string(FileAccess.get_file_as_string("user://eclipse_blade.save"))
 check(raw.demon_realm and raw.demon_ignis and raw.roster_defeats.has("golden_slime") and raw.has("surface_checkpoint"),"Demon region, boss progress and original surface state persisted")
 g.queue_free();await process_frame
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(3);g._load_checkpoint(false);await frames(3)
 check(g.demon_realm.active and g.battle.demon_active,"Continue restores actual Demon Realm environment and combat API")
 check(g.hero.position.distance_to(saved)<3.0,"Demon save restores player point, not ordinary world")
 check(g.campaign.warden and g.campaign.demon_ignis and g.campaign.roster_defeats.has("golden_slime"),"50-roster and boss state survive save/continue")
 check(g.battle.coins>=377 and g.economy.count("demon_essence")==3 and g.economy.equipped_armor=="crystal_armor","Inventory currency, demon materials and wearable armor persisted")
 check(g.saved_surface_checkpoint.distance_to(prior_surface)<1.0,"Original surface checkpoint persisted separately")
 g._leave_demon_realm();await frames(3)
 check(not g.demon_realm.active and not g.battle.demon_active and g.hero.position.distance_to(g.demon_realm.surface_return)<3.5,"Actual portal return safely positions player near surface gate")
 print("DEMON_SAVE_RESULT ",failures);g.queue_free();await process_frame;quit(failures)
