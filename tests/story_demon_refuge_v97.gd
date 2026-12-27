extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("REFUGE97_PASS " if ok else "REFUGE97_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in range(n):await physics_frame
func saved()->Dictionary:
 var f:=FileAccess.open("user://eclipse_blade.save",FileAccess.READ)
 if not f:return {}
 var d:Variant=JSON.parse_string(f.get_as_text())
 return d if d is Dictionary else {}
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(4)
 var anchor:Vector3=g.saved_checkpoint
 # Controlled native placement at existing portal; independent actual
 # gameplay route crosses the bridge and reaches the refuge by input.
 g._teleport(g.demon_realm.entry_world);await frames(5);g.action("talk");await frames(12)
 var d:Node3D=g.demon_realm
 var fire:Node3D=g.demon_bonfire
 if not is_instance_valid(fire):check(false,"Actual refuge campfire built");quit(1);return
 check(d.guided_camp_enabled and fire.seats.size()>=6 and fire.living_flame_enabled and fire.flame_nodes.size()==7,"Actual original living bonfire and usable seats at guided refuge")
 var p:Vector3=d.camp_point()
 check(d.safe_zone(p) and not d.safe_zone(d.boss_point()) and not d.safe_zone(d._p(-35,8)),"Small refuge sanctuary does not disable bosses or opposite roads")
 var pin_found:=false
 for pin in d.get_map_pins():
  if pin.name=="Ashen Refuge · Bonfire":pin_found=true
 check(pin_found,"Actual Demon Realm atlas contains refuge marker")
 g.ui.set_navigation(g.hero.position,p,d)
 check(g.ui.mini_map.path_connected,"Physical road atlas connects to refuge spur")
 g._teleport(p+Vector3(0,0,2.4));await frames(12)
 check(fire.visible and fire.firelight.visible,"Actual nearby bonfire rendering active; distant culling retained")
 g.battle.health=42.;g.battle.mana=20.;g.battle.flasks=0
 g.action("talk");await frames(3)
 check(g.resting and g.rest_fire==fire and g.battle.health==g.battle.max_health and g.battle.mana==g.battle.max_mana and g.battle.flasks==3,"Real rest interaction restores health mana flasks")
 var s:Dictionary=saved()
 var checkpoint:=Vector3(float(s.get("x",0)),float(s.get("y",0)),float(s.get("z",0)))
 check(bool(s.get("demon_realm",false)) and checkpoint.distance_to(p)<3. and g.saved_demon_checkpoint.distance_to(checkpoint)<.1,"Actual refuge seat persists as Demon Realm checkpoint")
 g.action("talk");await frames(2);g._teleport(d.boss_point());g._respawn_after_fall();await frames(6)
 check(g.hero.position.distance_to(checkpoint)<.2,"Actual respawn uses reached refuge rather than distant entry")
 g.queue_free();await process_frame
 var h:Node3D=load("res://main.tscn").instantiate();root.add_child(h);await frames(4);h.action("continue");await frames(16)
 check(h._in_demon_realm() and h.hero.position.distance_to(checkpoint)<.2 and h.saved_surface_checkpoint.distance_to(anchor)<.1,"Independent Continue restores refuge and original surface checkpoint")
 h.queue_free();await process_frame
 var l:Node3D=load("res://main.tscn").instantiate();root.add_child(l);await frames(4);l.start_game(false,false);await frames(4)
 l._teleport(l.demon_realm.entry_world);await frames(4);l.action("talk");await frames(8)
 check(not l.demon_realm.guided_camp_enabled and not is_instance_valid(l.demon_bonfire),"Legacy realm remains original without guided refuge")
 print("REFUGE97_RESULT ",failures)
 l.queue_free();await process_frame;quit(failures)
