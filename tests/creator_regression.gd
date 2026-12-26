extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func assert_ok(ok:bool,label:String):
 print(("CREATOR_PASS " if ok else "CREATOR_FAIL ")+label)
 if not ok:failures+=1
func wait_frames(n:int):
 for i in range(n):await physics_frame
func run():
 var game:Node3D=load("res://main.tscn").instantiate()
 root.add_child(game)
 await wait_frames(4)
 var creator:bool="--creator-qa" in OS.get_cmdline_user_args()
 game.start_game(false,false)
 await wait_frames(4)
 assert_ok(game.creator_build==creator and game.battle.creator_allowed==creator,"Export feature is isolated to authorized test/creator build")
 assert_ok(game.battle.player_level==1 and game.battle.party_capacity()==(4 if creator else 0),"Creator receives party at level one; normal player starts alone")
 game.action("crew")
 await wait_frames(5)
 assert_ok(game.companions.active_count()==(4 if creator else 0),"Crew action respects actual mode and level")
 if creator:game.action("crew")
 # A known high-HP enemy in the actual forest, no CHILL/zone override.
 var enemy:Node3D=game.battle.enemies[7]
 enemy.health=200;enemy.max_health=200
 var p:Vector3=enemy.position+Vector3(0,0,1.5)
 p.y=game.realm.height_at(p.x,p.z)
 game._teleport(p)
 game.hero.rotation.y=0.0
 game.battle.cool=0.0
 game.battle.stamina=100
 game.action("strike")
 assert_ok(enemy.dead==creator,"Real sword input instantly defeats a 200 HP enemy ONLY in Creator")
 if creator:
  game.action("creator_one_hit_toggle")
  assert_ok(not game.battle.creator_one_hit,"Creator can disable one-hit")
 else:
  game.action("creator_one_hit_toggle")
  assert_ok(not game.battle.creator_one_hit,"Public action cannot activate developer cheat")
  game.battle.experience=90
  game.battle.player_level=game.battle.level_for_experience(90)
  assert_ok(game.battle.player_level==2 and game.battle.party_capacity()==1,"Normal progression recruits first ally at Level 2")
 # Enemy damage cannot harm a Creator even when one-hit is disabled.
 game.battle.invulnerability=0.0
 game.battle.health=game.battle.max_health
 game.battle.hurt(19.0)
 assert_ok(is_equal_approx(game.battle.health,game.battle.max_health)==creator,"Creator immunity applies independent of one-hit; normal damage still applies")
 for quiet in [false,true]:
  game.campaign.chill=quiet
  game.saved_checkpoint=Vector3(game.realm.path_x(6.0),game.realm.road_y(6.0),6.0)
  game._teleport(game.saved_checkpoint)
  await wait_frames(5)
  game.player_body.position.y+=12.0
  game.hero.position=game.player_body.position
  game.player_body.velocity=Vector3.ZERO
  game.falling=false
  var died:=false
  for i in range(185):
   await physics_frame
   died=died or game.fall_death_timer>0.0 or game.battle.health<=0.0
  assert_ok(died!=creator and game.battle.health==game.battle.max_health and game.hero.position.distance_to(game.saved_checkpoint)<1.0,"Actual 12m physics fall returns to checkpoint, lethal only for Player in "+("CHILL" if quiet else "MISSION"))
 assert_ok(game.bonfires.size()>=6,"All five villages plus castle approach contain physical bonfires")
 print("CREATOR RESULT "+("PASS" if failures==0 else "FAIL"))
 game.queue_free();await process_frame
 quit(failures)
