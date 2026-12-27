extends SceneTree
## Full opening quest from actual New Game, no test teleports or stat cheats.
## Uses actual player direction input and physical room-door interactions.
const D=preload("res://story/debt_of_heaven_mission.gd")
var g:Node3D
var failures:=0
var travelled:=0.0
var max_tick:=0.0
func _initialize()->void:call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String)->bool:
 print(("FIGHT88_PASS " if ok else "FIGHT88_FAIL ")+msg)
 if not ok:failures+=1
 return ok
func click(id:String)->bool:
 if not g.npc_dialogue.choices.has(id):return false
 g.npc_dialogue.choices[id].pressed.emit()
 return true
func stop():
 g.ui.joystick.reset()
func walk(target:Vector3,within:float=.85,expected_exit:bool=false)->bool:
 var count:int=maxi(250,ceili(g.player_body.position.distance_to(target)*45.))
 var old:Vector3=g.player_body.position
 var stuck:=0
 for i in range(mini(count,2500)):
  var p:Vector3=g.player_body.position
  var d:=Vector3(target.x-p.x,0,target.z-p.z)
  if d.length()<within:
   stop();await frames(15);return true
  if not g.hero.visible or g.mode!="play" or g.fall_death_timer>0. or g.ui.overlay_open():
   stop();print("FIGHT88_BLOCKED gameplay state ",g.mode," ",g.ui.modal);return false
  g.camera_yaw=atan2(-d.x,-d.z);g.smooth_yaw=g.camera_yaw
  g.ui.joystick.axis=Vector2(0.,-.78)
  g.ui.joystick.active_pointer=-1
  await physics_frame
  # Real room exit triggers auto-return to the authored outdoor door.
  # This is the only allowed transition during a physical walk segment.
  if expected_exit and g.interior_kind.is_empty():
   stop();await frames(6);return true
  var step:float=Vector2(g.player_body.position.x-old.x,g.player_body.position.z-old.z).length()
  travelled+=step;max_tick=maxf(max_tick,step)
  if step>.8:
   stop();print("FIGHT88_UNEXPECTED_DISPLACEMENT ",step);return false
  if step<.001:stuck+=1
  else:stuck=0
  old=g.player_body.position
  if stuck>100:
   stop();print("FIGHT88_STUCK ",old," -> ",target);return false
 stop();print("FIGHT88_TIMEOUT ",g.player_body.position," -> ",target);return false
func road(z:float)->Vector3:
 return Vector3(g.realm.path_x(z),g.realm.road_y(z),z)
func follow_road(z:float)->bool:
 var current:float=g.hero.position.z
 if not await walk(road(current),.65):return false
 var direction:float=signf(z-current)
 while absf(z-current)>3.1:
  current+=direction*3.
  if not await walk(road(current),.65):return false
 return await walk(road(z),.65)
func room_point(room:String,x:float,z:float)->Vector3:
 var center:Vector3=g.interiors.ROOM_DEFS[room].center
 return center+Vector3(x,g.interiors.FLOOR_Y,z)
func open_door(room:String)->bool:
 var door:Vector3=g.interiors.exit_spawn(room)
 if not await follow_road(door.z):return false
 if not await walk(door,1.35):return false
 g.action("talk");await frames(6)
 return g.interior_kind==room
func leave(room:String)->bool:
 var def:Dictionary=g.interiors.ROOM_DEFS[room]
 if not await walk(room_point(room,0.,def.size.y*.5-2.0),.50):return false
 if not await walk(room_point(room,0.,def.size.y*.5-.55),.24,true):return false
 if not g.interior_kind.is_empty():
  g.action("talk");await frames(6)
 return g.interior_kind.is_empty()
func reach_mara()->bool:
 if not await walk(room_point("tavern",0.,-3.6),.6):return false
 if not await walk(room_point("tavern",-1.9,-3.7),.65):return false
 g.action("talk");await frames(3)
 return g.npc_dialogue.is_open() and g.npc_context.id=="tavernkeep"
func reach_riel()->bool:
 if not await walk(room_point("tavern",0.,-2.5),.55):return false
 if not await walk(room_point("tavern",0.,.85),.55):return false
 if not await walk(room_point("tavern",1.0,.85),.5):return false
 g.action("talk");await frames(3)
 return g.npc_dialogue.is_open() and g.npc_context.id=="riel"
func bail():
 print("FIGHT88_RESULT ",failures," metres ",travelled," maximum_physics_step ",max_tick)
 stop();g.queue_free();await process_frame;quit(failures)
func ride_road(z:float)->bool:
 var old:Vector3=g.player_body.position
 var steps:int=0
 for i in range(2200):
  var p:Vector3=g.player_body.position
  if p.z<=z:
   stop();await frames(38);return true
  if not g.riding or g.fall_death_timer>0. or g.battle.health<=0.:stop();return false
  var target:Vector3=road(maxf(z,p.z-2.4))
  var d:Vector3=target-p;d.y=0.
  g.camera_yaw=atan2(-d.x,-d.z);g.smooth_yaw=g.camera_yaw
  g.ui.joystick.axis=Vector2(0.,-.92)
  await physics_frame
  var step:float=Vector2(old.x-g.player_body.position.x,old.z-g.player_body.position.z).length()
  travelled+=step;max_tick=maxf(max_tick,step)
  if step>.8:stop();return false
  if step<.001:steps+=1
  else:steps=0
  if steps>100:stop();print("FIGHT88_RIDE_STUCK ",g.hero.position);return false
  old=g.player_body.position
 stop();return false
func run():
 root.size=Vector2i(960,540)
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(4)
 var start:Button
 for n in g.ui.menu.find_children("*","Button",true,false):
  if n.text=="NEW GAME  ·  STORY MISSION":start=n
 start.pressed.emit();g.ui.preview_selected_class("swordsman");await process_frame;g.ui.confirm_class();await frames(8)
 if not check(g.mode=="play" and g.campaign.story.guided_start,"Actual New Game guided start"):await bail();return
 if not check(await open_door("tavern"),"Walk from actual spawn through tavern entrance"):await bail();return
 if not check(await reach_mara() and click("quest"),"Navigate real furniture to Mara, accept first conversation"):await bail();return
 click("leave")
 if not check(await reach_riel() and click("quest") and g.campaign.story.debt_phase==D.FIND_IVO,"Walk to Riel, learn skills and unlock Ivo mission"):await bail();return
 click("leave")
 if not check(await leave("tavern"),"Walk to actual tavern exit"):await bail();return
 var ivo:Vector3=g.gnome.position
 if not check(await follow_road(ivo.z) and g.hero.position.distance_to(ivo)<3.5,"Walk route from village to real Ivo bridge verge"):await bail();return
 g.action("talk");await frames(3)
 if not check(g.npc_dialogue.is_open() and g.npc_focused_actor==g.gnome and click("debt_ivo"),"Speak to Ivo on actual road, unlock coat patch"):await bail();return
 click("leave")
 var patch:Vector3=g.debt_patch.position
 if not check(await follow_road(patch.z) and g.hero.position.distance_to(patch)<2.3,"Walk to genuine coat patch"):await bail();return
 g.action("talk");await frames(3)
 if not check(g.campaign.story.debt_phase==D.RETURN_MARA,"Recover actual patch without cheat"):await bail();return
 if not check(await open_door("tavern") and await reach_mara() and click("debt_return"),"Walk back to village and Mara, return keepsake"):await bail();return
 click("leave")
 if not check(await leave("tavern") and await open_door("blacksmith"),"Walk to forge doorway and enter"):await bail();return
 if not check(await walk(room_point("blacksmith",0.,-1.6),.5) and await walk(room_point("blacksmith",-.7,-1.9),.5),"Walk through forge furnishings"):await bail();return
 g.action("talk");await frames(3)
 var armor:int=g.battle.armor_level
 if not check(g.npc_dialogue.is_open() and g.npc_context.id=="upgrade_forge" and click("debt_brann") and g.campaign.story.debt_phase==D.COMPLETE and g.battle.armor_level==armor+1,"Real Brann quest reward and complete opening mission"):await bail();return
 check(travelled>90. and max_tick<.8,"Real physical gameplay exceeds 90m without test teleport or movement discontinuity")
 click("leave")
 if not check(await leave("blacksmith"),"Walk out of forge after earned reinforcement"):await bail();return
 g.action("mount");await frames(6)
 if not check(g.riding,"Actual mounted travel unlocks on dry village road"):await bail();return
 if not check(await ride_road(-83.5),"Ride the actual old bridge and valley into Outer Forest without teleport"):await bail();return
 g.action("mount");await frames(18)
 if not check(not g.riding and g.battle.health>0.,"Dismount alive on actual forest ground"):await bail();return
 var target:Node3D=g.battle.objective_enemy()
 if not check(is_instance_valid(target) and target.kind=="scout" and target.has_meta("story_patrol"),"Actual tracked scout exists from completed story and GPS"):await bail();return
 var before:int=g.campaign.scouts
 var hp:float=target.health
 var hits_before:int=g.battle.melee_total_contacts
 var reflected_before:int=g.battle.reflected_total_contacts
 var rune_contact:bool=false
 # Normal actual attacks, movement, lock, guard and flask, not altered HP.
 for k in range(22):
  if target.dead or g.campaign.scouts>before:break
  if g.battle.health<=0. or g.fall_death_timer>0.:break
  var p:Vector3=g.player_body.position
  var d:Vector3=target.position-p;d.y=0.
  if d.length()>2.1:
   g.camera_yaw=atan2(-d.x,-d.z);g.smooth_yaw=g.camera_yaw
   g.ui.joystick.axis=Vector2(0.,-.9);await frames(18);stop();await frames(8)
  d=target.position-g.hero.position;d.y=0.
  if d.length()<1.25:
   # Backstep through normal joystick input to keep greatsword reach.
   g.camera_yaw=atan2(-d.x,-d.z);g.smooth_yaw=g.camera_yaw
   g.ui.joystick.axis=Vector2(0.,.85);await frames(16);stop();await frames(3)
   d=target.position-g.hero.position;d.y=0.
  if d.length()<=2.3:
   if is_instance_valid(g.lock_target) and g.lock_target!=target:g.action("lock")
   if not is_instance_valid(g.lock_target):
    g.camera_yaw=atan2(-d.x,-d.z);g.smooth_yaw=g.camera_yaw;g.action("lock")
   print("FIGHT88_LOCK selected ",str(g.lock_target.kind) if is_instance_valid(g.lock_target) else "none"," desired ",g.lock_target==target)
   if not g.first_person:g.action("view")
   if not is_instance_valid(g.lock_target):g.camera_yaw=atan2(-d.x,-d.z);g.smooth_yaw=g.camera_yaw
   g.ui.guard_held=true;g.action("guard")
   # Wait for one real attacker windup/recovery (or bounded idle wait).
   var waited:=0
   var observed_windup:bool=false
   while waited<105:
    if target.dead:break
    var active:bool=bool(target.get_meta("enemy_melee_active",false))
    observed_windup=observed_windup or active
    if observed_windup and not active and g.battle.player_stagger<=0.:break
    await physics_frame;waited+=1
   print("FIGHT88_GUARD actual windup ",observed_windup," held frames ",waited," guard ",g.battle.guard," stamina ",g.battle.stamina)
   g.ui.guard_held=false;g.action("guard_release")
   if not target.dead:
    var serial:int=g.battle.melee_attack_serial
    g.action("heavy");await frames(57)
    print("FIGHT88_COUNTER attack serial ",serial," -> ",g.battle.melee_attack_serial," contacts ",g.battle.melee_total_contacts)

  # Same skill Riel taught during actual opening, use only when ordinary
  # guarded counters cannot connect. Requires unmodified earned mana.
  if k>=1 and not target.dead and g.hero.position.distance_to(target.position)<4. and g.battle.skill_cd[2]<=0. and g.battle.mana>=32.:
   var mana_before:float=g.battle.mana
   var target_hp_before:float=target.health
   g.action("skill3");await frames(15)
   rune_contact=rune_contact or (g.battle.mana<mana_before and target.health<target_hp_before)
   print("FIGHT88_EARNED_RUNE mana ",mana_before," -> ",g.battle.mana," target hp ",target_hp_before," -> ",target.health)
  if g.battle.health<62. and g.battle.flasks>0:g.action("flask");await frames(18)
  print("FIGHT88_METRIC attempt ",k," enemy_hp ",target.health," player_hp ",g.battle.health," distance ",g.hero.position.distance_to(target.position))
 print("FIGHT88_CONTACTS melee ",g.battle.melee_total_contacts-hits_before," reflected ",g.battle.reflected_total_contacts-reflected_before)
 check(target.health<hp and (g.battle.melee_total_contacts>hits_before or g.battle.reflected_total_contacts>reflected_before or rune_contact),"Actual guided Knight blade, player-deflected projectile or earned Riel rune contacts physical story scout")
 check(g.campaign.scouts>before and g.battle.health>0.,"Actual first scout defeated and story objective increments")
 await bail()
