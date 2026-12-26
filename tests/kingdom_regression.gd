extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func wait_frames(n:int):
 for i in range(n):await physics_frame
func check(ok:bool,s:String):
 print(("KINGDOM_PASS " if ok else "KINGDOM_FAIL ")+s)
 if not ok:failures+=1
func key(code:int,down:bool):
 var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down
 Input.parse_input_event(e)
func walk(game:Node3D,from:Vector3,to:Vector3)->bool:
 game._teleport(from)
 await wait_frames(4)
 key(KEY_W,true);key(KEY_CTRL,true)
 var reached:=false
 for i in range(800):
  var p:Vector3=game.player_body.position
  var d:=Vector3(to.x-p.x,0,to.z-p.z)
  if d.length()<.6:reached=true;break
  game.camera_yaw=atan2(-d.x,-d.z);game.smooth_yaw=game.camera_yaw
  await physics_frame
 key(KEY_W,false);key(KEY_CTRL,false)
 return reached
func run():
 var game=load("res://main.tscn").instantiate()
 root.add_child(game);await wait_frames(4)
 game.start_game(true,false);await wait_frames(5)
 var counts:Dictionary=game.villages.settlement_counts
 print("HOMES ",counts)
 check(counts.size()==5 and counts.Thornwick>=20 and counts.Embermere>=20 and counts.Moonwillow>=50 and counts.Gloamreach>=50 and counts.Ironhollow>=50,"Five real settlements meet owner residential count")
 check(game.settlement_life.shops.size()>=17 and game.settlement_life.guards.size()>=8,"Real NPCs at merchants and patrols across five settlements")
 # In-world shop interaction with actual coin checks, not just UI action.
 var potion:Dictionary={}
 for item in game.settlement_life.shops:
  if item.info.type=="potion":potion=item.info;break
 if not potion.is_empty():
  game._teleport(potion.position)
  await wait_frames(5)
  game.battle.coins=35;game.battle.flasks=2
  game._interact()
  if game.ui.modal=="dialogue":game.npc_dialogue.choices["trade"].pressed.emit()
  check(game.ui.modal=="merchant","Actual TALK at potion shop opens modal")
  game.action("merchant_potion_flask")
  check(game.battle.flasks==3 and game.battle.coins==15,"Actual potion purchase charges gold and grants flask")
  game.action("merchant_potion_flask")
  check(game.battle.flasks==3 and game.battle.coins==15,"Insufficient gold rejected")
  game.ui.close_overlay()
 # Separate physically walkable cave entrances.
 var cave_targets:Array=[game.lairs.dragon_points[0],game.lairs.goblin_king_point,game.lairs.dragon_points[1]]
 for i in range(3):
  var reached:=await walk(game,game.lairs.entrances[i],cave_targets[i])
  check(reached,"Continuous physical approach into actual cave %d" % i)
 var roster:Dictionary={}
 for e in game.battle.enemies:
  roster[e.kind]=true
  check(not game.battle._safe(e.position),"Hostile "+str(e.kind)+" outside sanctuary")
 check(roster.has("goblin3") and roster.has("goblin4") and roster.has("goblin_king") and roster.has("dragon") and roster.has("dragon_frost"),"Real Goblin ranks/King and two dragon encounters")
 check(game.battle._safe(game.castle.boss_point()) and game.battle._safe(game.palace.king_point()) and not game.battle._safe(game.dark_fortress.boss_point()),"Private home and royal palace safe, hostile fortress hostile")
 game.campaign.chill=false
 game._teleport(game.lairs.dragon_points[0]+Vector3(3,0,2))
 await wait_frames(5)
 check(game.ui.boss.visible and game.ui.boss.text.contains("DRAGON"),"Mission dragon displays real boss HP")
 game.campaign.chill=true
 await wait_frames(4)
 check(not game.ui.boss.visible,"CHILL suppresses dragon boss HP")
 print("KINGDOM RESULT "+("PASS" if failures==0 else "FAIL"))
 game.queue_free();await process_frame
 quit(failures)
