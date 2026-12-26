extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("V12_ECO_PASS " if ok else "V12_ECO_FAIL ")+msg)
 if not ok:failures+=1
func wait_frames(n:int):
 for i in range(n):await physics_frame
func merchant(g:Node3D,kind:String,id:String)->bool:
 var chosen:Dictionary={}
 for item in g.settlement_life.shops:
  if str(item.info.type)==kind and item.info.position.length()>500:
   chosen=item.info;break
 if chosen.is_empty():return false
 g._teleport(chosen.position)
 g._interact()
 if g.ui.modal=="dialogue":g.npc_dialogue.choices["trade"].pressed.emit()
 if g.ui.modal!="merchant" or not g.ui.merchant_modal.action_buttons.has(id):return false
 print("MERCHANT BEFORE ",kind," ",id," active=",g.active_merchant," distance=",g.hero.position.distance_to(g.active_merchant.position)," disabled=",g.ui.merchant_modal.action_buttons[id].disabled," mode=",g.mode)
 g.ui.merchant_modal.action_selected.connect(func(n:String):print("MERCHANT SELECTED ",n),CONNECT_ONE_SHOT)
 g.ui.merchant_modal.action_buttons[id].pressed.emit()
 print("MERCHANT AFTER ",g.ui.merchant_modal.feedback_label.text," bag=",g.economy.bag)
 g.ui.close_overlay()
 return true
func bag_action(g:Node3D,e:Node3D,id:String,which:String)->bool:
 g.ui.close_overlay()
 e.update_nearby(.1)
 e.bag_button.pressed.emit()
 if g.ui.modal!="loot" or not e.ui_panel.visible:return false
 var found:=false
 for row in e.ui_panel.list.get_children():
  if row is HBoxContainer and row.get_child(0).text.begins_with(e.name_of(id)+" ×"):
   for child in row.get_children():
    if child is Button and child.text.begins_with(which):
     child.pressed.emit();found=true;break
  if found:break
 g.ui.close_overlay();e.update_nearby(.1)
 return found
func run():
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g);await wait_frames(3)
 var economy:Node3D
 var survival:Node3D
 if "economy" in g:economy=g.economy
 else:
  economy=load("res://world/loot_economy.gd").new();g.add_child(economy);economy.configure(g);economy.attach_ui()
 if "survival" in g:survival=g.survival
 else:
  survival=load("res://story/survival.gd").new();g.add_child(survival);survival.build(g);g.battle.survival=survival
 g.start_game(false,false);await wait_frames(3)
 var b:Node3D=g.battle
 g.set_physics_process(false)
 var p:Vector3=g.hero.position
 p.z=-95.0;p.x=g.realm.path_x(p.z);p.y=g.realm.height_at(p.x,p.z)
 g._teleport(p)
 b.coins=0
 for i in range(3):
  b.spawn_at("scout",p+Vector3(.1*i,0,-.6),1.0,.75)
  b.damage_enemy(b.enemies[-1],10)
 check(b.coins==0 and economy.drops.size()>0,"Actual kills create physical loot first, no automatic coins")
 economy.update_nearby(.5)
 check(b.coins==30 and economy.count("goblin_scrap")==3,"Approaching glowing spoils collects coin and item counts")
 check(merchant(g,"forge","craft_iron_sword"),"TALK at a forge opens merchant and its actual CRAFT button")
 check(economy.count("iron_sword")==1 and economy.count("goblin_scrap")==0,"Forge consumes real ingredients")
 var old:int=b.weapon_level
 check(bag_action(g,economy,"iron_sword","EQUIP"),"Touch BAG and equip its actual item button")
 check(economy.count("iron_sword")==0 and b.weapon_level==old+1,"Crafted sword equips and alters battle power")
 g._teleport(p)
 b.spawn_at("dragon",p+Vector3(.45,0,-.4),1.0,1.0)
 b.damage_enemy(b.enemies[-1],10);economy.update_nearby(.5)
 check(economy.count("dragon_heart")==2 and economy.count("dragon_scales")==4 and economy.count("ruby_soul_gem")==2 and economy.count("dragon_fang")==3 and economy.count("dragon_claw")==3 and economy.count("dragon_gem")==1 and economy.count("dragon_sword")==1,"Authoritative Ember Dragon loot includes named rare items and compatible legacy trophies")
 check(bag_action(g,economy,"dragon_gem","SELECT"),"Select a rare trophy from actual BAG")
 old=b.coins;check(merchant(g,"general","sell"),"Sell selected through actual general shop button")
 check(economy.count("dragon_gem")==0 and b.coins>old,"Sell selected recovered item for gold")
 old=b.coins;check(merchant(g,"tavern","ale"),"Buy a drink through the actual tavern button")
 check(economy.count("ale")==1 and b.coins==old-8,"Tavern ale purchase credits inventory and charges coin")
 b.health=20.0;check(bag_action(g,economy,"ale","DRINK"),"Consume tavern ale with actual BAG DRINK button")
 check(b.health>20.0 and economy.count("ale")==0,"Drinking ale restores health and consumes item")
 economy.open_bag()
 check(economy.ui_panel.visible and g.ui.modal=="loot","Actual bag overlay opens")
 g.ui.close_overlay();economy.update_nearby(.1)
 var bag_before:Dictionary=economy.bag.duplicate(true)
 var saved:Dictionary=economy.save_state();economy.load_state(saved)
 check(economy.bag==bag_before and economy.count("dragon_heart")==2 and economy.count("goblin_ear")==3,"Full inventory save/load round trip including authoritative dragon loot")
 check(survival.districts.size()==5 and survival.grave_roots.size()==5,"Five settlement graveyards exist in normal mode")
 check(not b.survival_mode and b._safe(Vector3(0,g.realm.road_y(-5),-5)),"Normal mode remains safe in Thornwick")
 survival.activate()
 var center:Vector3=survival.districts[0].center
 g._teleport(center);survival.update_world(.5)
 check(b.survival_mode and not b._safe(center),"Survival makes populated town hostile")
 check(g.realm.villagers.is_empty() and g.villages.villagers.is_empty() and not g.settlement_life.visible and g.companions.active_count()==0,"Only player remains alive; NPC and crew removed")
 var zombies:=0;var skeletons:=0;var target:Node3D
 for e in b.enemies:
  if e.kind=="zombie":zombies+=1;target=e
  if e.kind=="skeleton":skeletons+=1
 check(zombies>=4 and skeletons>=4,"Infected villagers and skeleton models loaded across town/grave")
 if is_instance_valid(target):
  b.creator_allowed=false;b.creator_one_hit=false
  b.damage_enemy(target,target.health+1.0)
  check(survival.defeated.size()==1 and g.campaign.survival_kills==1,"Real combat advances survival story")
  var id:String=str(target.get_meta("survival_id"))
  var grave:Vector3=survival.districts[0].grave
  g._teleport(grave);survival.update_world(.5)
  check(survival.grave_roots[0].visible,"Graveyard visible when player approaches")
  survival._unload_district(0);survival._load_district(0)
  var respawn:=false
  for enemy in survival.loaded[0]:
   if str(enemy.get_meta("survival_id"))==id:respawn=true
  check(not respawn,"Defeated infected stays dead on re-entry")
 print("V12_ECO_RESULT ",failures)
 g.queue_free();await process_frame
 quit(failures)
