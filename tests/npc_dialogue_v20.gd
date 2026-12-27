extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("NPC20_PASS " if ok else "NPC20_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int)->void:
 for i in range(n):await physics_frame
func choose(g:Node3D,id:String)->bool:
 if not g.npc_dialogue.choices.has(id):return false
 var b:Button=g.npc_dialogue.choices[id]
 b.pressed.emit()
 return true
func approach(g:Node3D,room:String,id:String)->void:
 g._enter_interior(room)
 for p in g.interiors.interaction_pins(room):
  if p.id==id:g._teleport(p.position);return
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 await frames(3)
 g.start_game(false,false)
 await frames(3)
 g.set_physics_process(false)
 approach(g,"tavern","tavernkeep")
 g.battle.flasks=1
 var initial_hero:Vector3=g.hero.position
 var initial_yaw:float=g.camera_yaw
 var initial_pitch:float=g.pitch
 var initial_view:bool=g.first_person
 g.action("talk")
 check(g.npc_dialogue.is_open() and g.ui.modal=="dialogue" and g.npc_dialogue.speaker.text=="Barkeeper","TALK opens actual named resident dialogue")
 check(not g.campaign.tavernkeeper and g.battle.flasks==1,"Opening conversation has no unintended quest effect")
 await process_frame
 var plate:Control=g.npc_dialogue.shade.get_node("DialoguePlate")
 var view_size:Vector2=root.get_visible_rect().size
 var panel_ratio:float=plate.size.y/view_size.y
 print("NPC20_VIEW ",view_size," plate=",plate.get_global_rect()," ratio=",panel_ratio)
 check(panel_ratio<=.51 and plate.get_global_rect().end.y<=view_size.y and plate.get_global_rect().end.y>=view_size.y-24,"Dialogue plate is compact and wholly visible at bottom of screen")
 check(is_instance_valid(g.npc_camera) and root.get_camera_3d()==g.npc_camera and is_instance_valid(g.npc_focused_actor),"Conversation camera focuses actual named resident")
 if is_instance_valid(g.npc_focused_actor) and is_instance_valid(g.npc_camera):
  var face:Vector2=g.npc_camera.unproject_position(g.npc_focused_actor.global_position+Vector3.UP*1.65)
  print("NPC20_FACE ",face)
  check(face.x>0 and face.x<view_size.x and face.y>0 and face.y<plate.global_position.y,"NPC face clearly in visible area above dialogue")
 check(g.hero.position==initial_hero and g.camera_yaw==initial_yaw and g.pitch==initial_pitch and g.first_person==initial_view,"Dialogue camera leaves hero and original camera controls untouched")
 check(choose(g,"talk") and g.npc_dialogue.text.text.contains("Riel"),"Readable follow-up dialogue")
 check(choose(g,"leave") and not g.npc_dialogue.is_open() and g.ui.modal.is_empty() and g.ui.controls_layer.visible and root.get_camera_3d()==g.camera,"Leave restores playable controls and original camera")
 g.action("talk")
 check(choose(g,"quest") and g.campaign.tavernkeeper and g.battle.flasks==3,"Explicit reply performs actual existing tavern quest")
 check(not g.npc_dialogue.choices.has("quest"),"Completed reply cannot be claimed twice")
 choose(g,"leave")
 approach(g,"tavern","riel")
 g.action("talk")
 check(choose(g,"quest") and g.campaign.riel and g.battle.skills_unlocked,"Riel quest unlocks actual battle skills")
 var escape:=InputEventKey.new()
 escape.keycode=KEY_ESCAPE
 escape.pressed=true
 g._input(escape)
 check(not g.npc_dialogue.is_open() and g.ui.modal.is_empty() and g.ui.controls_layer.visible and root.get_camera_3d()==g.camera,"Escape cancels dialogue and returns HUD and original camera")
 approach(g,"alchemist","alchemy_vendor")
 g.battle.max_mana=100
 g.action("talk")
 check(choose(g,"quest") and g.battle.max_mana==110,"Alchemist choice changes actual mana stats")
 choose(g,"leave")
 approach(g,"blacksmith","upgrade_forge")
 g.battle.coins=25
 g.battle.weapon_level=0
 g.economy.bag.clear()
 g.action("talk")
 check(choose(g,"quest") and g.battle.coins==10 and g.battle.weapon_level==1,"Forge consumes real coins and reinforces gear")
 choose(g,"leave")
 g._leave_interior()
 var shop:Dictionary={}
 for item in g.settlement_life.shops:
  if item.info.type=="potion" and item.info.position.length()>500:
   shop=item.info;break
 check(not shop.is_empty(),"Outdoor merchant exists")
 if not shop.is_empty():
  g._teleport(shop.position)
  g.battle.coins=35;g.battle.flasks=1
  g.action("talk")
  check(g.npc_dialogue.is_open() and g.npc_dialogue.speaker.text==str(shop.name),"Outdoor merchant speaks by actual name")
  check(choose(g,"trade") and g.ui.modal=="merchant" and not g.npc_dialogue.is_open(),"Trade choice opens original economy panel")
  if g.ui.modal=="merchant":
   g.ui.merchant_modal.action_buttons["flask"].pressed.emit()
   check(g.battle.coins==15 and g.battle.flasks==2,"Actual merchant BUY button retains coin/item accounting")
   g.ui.close_overlay()
 g._teleport(g.gnome.position)
 g.action("talk")
 check(g.npc_dialogue.is_open() and g.npc_dialogue.speaker.text=="Ivo" and g.npc_dialogue.role.text.to_lower().contains("returned soldier"),"Outdoor nonmerchant has a real conversation with his original-story identity")
 # Hardware Back notification follows the same cancellation path.
 g._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
 check(not g.npc_dialogue.is_open() and g.ui.modal.is_empty() and quit_on_go_back and root.get_camera_3d()==g.camera,"Hardware Back cancels dialogue and restores gameplay camera")
 g._teleport(Vector3(g.realm.path_x(5),g.realm.road_y(5),5))
 g.set_physics_process(true)
 var before:Vector3=g.hero.position
 var key:=InputEventKey.new()
 key.keycode=KEY_W
 key.pressed=true
 Input.parse_input_event(key)
 await frames(15)
 key.pressed=false
 Input.parse_input_event(key)
 check(g.hero.position.distance_to(before)>.05,"Real physics movement resumes after dialogue cancellation")
 g.queue_free()
 await process_frame
 print("NPC20_RESULT ",failures)
 quit(failures)
