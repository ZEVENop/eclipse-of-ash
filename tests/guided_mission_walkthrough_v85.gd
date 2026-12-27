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
 print(("WALK85_PASS " if ok else "WALK85_FAIL ")+msg)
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
   stop();print("WALK85_BLOCKED gameplay state ",g.mode," ",g.ui.modal);return false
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
   stop();print("WALK85_UNEXPECTED_DISPLACEMENT ",step);return false
  if step<.001:stuck+=1
  else:stuck=0
  old=g.player_body.position
  if stuck>100:
   stop();print("WALK85_STUCK ",old," -> ",target);return false
 stop();print("WALK85_TIMEOUT ",g.player_body.position," -> ",target);return false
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
 print("WALK85_RESULT ",failures," metres ",travelled," maximum_physics_step ",max_tick)
 stop();g.queue_free();await process_frame;quit(failures)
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
 await bail()
