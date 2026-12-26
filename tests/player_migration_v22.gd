extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(v:bool,msg:String):
 print(("PLAYER22_PASS " if v else "PLAYER22_FAIL ")+msg)
 if not v:failures+=1
func run():
 var legacy={"x":-154.0,"y":6.2,"z":-95.0,"class":"monster","keeper":true,"riel":true,"scouts":2,"coins":117,"xp":210,"health":139,"mana":73,"max_mana":100,"flasks":2,"weapon":2,"armor":1,"loot":{"bag":{"health_potion":3,"bone":2}}}
 var raw:=JSON.stringify(legacy)
 var f:=FileAccess.open("user://eclipse_blade.save",FileAccess.WRITE)
 f.store_string(raw);f.close()
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g)
 await process_frame
 g._load_checkpoint()
 g.set_physics_process(false)
 await process_frame
 check(not g.creator_build and not g.battle.creator_allowed and not is_instance_valid(g.creator_editor),"Normal Player build has no Creator editor or invulnerability")
 check(not g.ui.creator_mode and not is_instance_valid(g.ui.creator_toggle) and not is_instance_valid(g.ui.creator_warp_button),"Normal HUD has no Creator controls")
 check(g.current_class=="swordsman" and g.ui.selected_class=="swordsman","Legacy Monster playable identity migrates safely to Knight")
 check(absf(g.battle.health-(139.0/145.0)*g.battle.max_health)<.01 and absf(g.battle.mana-73.)<.01,"Legacy injury fraction and mana preserved after class rebalancing")
 check(g.battle.coins==117 and g.battle.experience==210 and g.battle.weapon_level==2 and g.battle.armor_level==1,"Legacy advancement and gear stats preserved")
 check(g.campaign.tavernkeeper and g.campaign.riel and g.campaign.scouts==2,"Legacy campaign quest progression retained")
 check(g.economy.count("health_potion")==3 and g.economy.count("bone")==2 and g.battle.flasks==2,"Legacy bag items and flasks preserved")
 var backup:=FileAccess.open("user://eclipse_blade.save.pre_four_classes",FileAccess.READ)
 check(backup!=null and backup.get_as_text()==raw,"Private original legacy checkpoint retained byte-for-byte")
 check(g.hero.position.distance_to(Vector3(-154,6.2,-95))<10.,"Previous player location recovered safely")
 print("PLAYER22_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
