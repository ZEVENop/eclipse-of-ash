extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("DEATH96_PASS " if ok else "DEATH96_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 # Controlled native test of an actual boss, physical route tested separately.
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(4)
 g.campaign.tavernkeeper=true;g.campaign.riel=true;g.campaign.scouts=3;g.campaign.warriors=2
 g.campaign.fiend=true;g.campaign.sigil=true;g.campaign.undead=2;g.campaign.elites=2
 g.campaign.rode_storm=true;g.campaign.beacon=true;g.campaign.warden=true
 g._activate_demon_realm();await frames(5);g.set_physics_process(false)
 g.battle._sync_demon_boss()
 var a:Node3D=g.battle.demon_boss
 if not is_instance_valid(a):check(false,"Actual Banshee spawned");quit(1);return
 var p:Vector3=a.position
 g._teleport(Vector3(p.x,g.demon_realm.height_at(p.x,p.z),p.z+5.))
 a.set_meta("ai_suspended",false)
 var xp:int=g.battle.experience
 g.battle.damage_enemy(a,a.health+1.)
 check(a.dead and g.campaign.vespera and g.campaign.quest_id()=="plague","Actual defeat grants next quest immediately")
 var duration:float=float(a.get_meta("normal_death_remaining",0.))
 check(a.visible and duration>=1.25 and a.rig.current_state=="death","Original authored death clip remains visible")
 var first_y:float=a.position.y
 g.battle._sync_demon_boss()
 check(is_instance_valid(a) and g.battle.demon_boss==a,"Next stage waits while old keeper death pose plays")
 g.battle.damage_enemy(a,100.)
 check(g.battle.experience==xp+int(a.get_meta("level",1))*35,"Dead keeper cannot grant duplicate reward")
 g.battle._normal_corpse_tick(a,duration*.5)
 check(a.visible and a.has_meta("normal_death_remaining") and a.position.y<=first_y,"Actual corpse retained through midpoint; airborne actor descends")
 g.battle._normal_corpse_tick(a,duration)
 check(not a.visible and not a.has_meta("normal_death_remaining"),"Defeat animation completes then original corpse hides")
 g.battle._sync_demon_boss()
 var next:Node3D=g.battle.demon_boss
 check(is_instance_valid(next) and next!=a and next.get_meta("roster_id","")=="plague_lord","Next real boss spawns only after corpse completes")
 print("DEATH96_DURATION ",duration," initial_y ",first_y)
 print("DEATH96_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
