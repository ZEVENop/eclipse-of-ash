extends SceneTree
var failures:=0
var g:Node3D
var hits:Array[String]=[]
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,label:String):
 print(("TALK123_PASS " if ok else "TALK123_FAIL ")+label)
 if not ok:failures+=1
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func touch(point:Vector2,index:int=7):
 var e:=InputEventScreenTouch.new();e.index=index;e.position=root.get_final_transform()*point;e.pressed=true
 root.push_input(e,false);await frames(2)
 e.pressed=false;root.push_input(e,false);await frames(2)
func fixture_npc():
 if g.npc_dialogue.is_open():g._close_npc_dialogue()
 if g.interior_kind!="tavern":g._enter_interior("tavern")
 for p in g.interiors.interaction_pins("tavern"):
  if p.id=="riel":g._teleport(p.position);break
 await frames(15)
func test_at(w:Vector2i,tag:String):
 root.size=w;await frames(8);await fixture_npc()
 var b:Control=g.ui.action_buttons["talk"]
 var rect:Rect2=b.get_global_rect();var viewport:Rect2=g.ui.play.get_viewport_rect()
 check(b.is_visible_in_tree() and b.caption=="TALK" and rect.size.x>=110 and rect.size.y>=54 and viewport.encloses(rect),"Large readable Talk stays within phone viewport "+tag)
 var separate:=true
 for key in g.ui.action_buttons:
  var other:Control=g.ui.action_buttons[key]
  if key!="talk" and other.is_visible_in_tree() and other.get_global_rect().intersects(rect):separate=false
 check(separate,"Talk does not touch any visible combat or travel control "+tag)
 # Tap near the edge: inside the broad rectangle, outside original circular radius.
 var edge:=rect.position+Vector2(7,rect.size.y*.5)
 check(b.local_hit(edge) and g.ui.ui_blocks_input(edge),"Wide rectangular edge is an actual touch target and blocks camera "+tag)
 await capture(tag+"_talk_visible")
 var serial:int=g.battle.melee_attack_serial;var yaw:float=g.camera_yaw
 hits.clear()
 await touch(edge)
 check(g.npc_dialogue.is_open() and str(g.npc_context.get("id",""))=="riel" and hits.count("talk")==1 and g.battle.melee_attack_serial==serial and g.touch_look_id==-1 and absf(g.camera_yaw-yaw)<.001,"Raw stretched screen tap opens real Riel once, no attack/camera stealing "+tag)
 check(not b.is_visible_in_tree() and g.ui.overlay_open(),"World Talk hides behind conversation modal "+tag)
 await capture(tag+"_dialogue")
 if g.npc_dialogue.is_open():
  var talk_choice:Button=g.npc_dialogue.choices.get("talk")
  var text_before:String=g.npc_dialogue.text.text
  var c:=talk_choice.get_global_rect().get_center()
  var e:=InputEventScreenTouch.new();e.index=9;e.pressed=true;e.position=root.get_final_transform()*c
  root.push_input(e,false);await frames(1)
  var drag:=InputEventScreenDrag.new();drag.index=9;drag.position=e.position+root.get_final_transform().basis_xform(Vector2(30,0));drag.relative=drag.position-e.position
  root.push_input(drag,false);await frames(1)
  e.position=drag.position;e.pressed=false;root.push_input(e,false);await frames(1)
  check(g.npc_dialogue.is_open() and g.npc_dialogue.text.text==text_before,"Dragging across choice never activates it "+tag)
  await touch(c,10)
  check(g.npc_dialogue.is_open() and g.npc_dialogue.text.text!=text_before,"Raw touch on specific dialogue choice produces actual reply "+tag)
  await capture(tag+"_reply")
 if g.npc_dialogue.is_open():
  var leave:Button=g.npc_dialogue.choices.get("leave")
  check(is_instance_valid(leave) and g.npc_dialogue.plate.get_global_rect().encloses(leave.get_global_rect()),"Leave button visible inside dialogue panel "+tag)
  if is_instance_valid(leave):await touch(leave.get_global_rect().get_center(),8)
  check(not g.npc_dialogue.is_open(),"Raw touch on visible Leave actually closes conversation "+tag)
  if g.npc_dialogue.is_open():g._close_npc_dialogue()
 await frames(12)
 check(b.is_visible_in_tree(),"Talk returns after close while NPC remains nearby "+tag)
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 var story_button:Button
 for node in g.ui.menu.find_children("*","Button",true,false):
  if node.text=="NEW GAME  ·  STORY MISSION":story_button=node;break
 check(is_instance_valid(story_button),"Actual Simple Story menu entry exists")
 if not is_instance_valid(story_button):quit(1);return
 story_button.pressed.emit();g.ui.confirm_class();await frames(10)
 check(g.mode=="play" and g.campaign.story.simple_knight and g.hero.visual.scene_file_path.ends_with("/fallen_knight.glb") and g.resting,"Real single Fallen Knight wakes at original bonfire")
 g.ui.action.connect(func(name:String):hits.append(name))
 await frames(10)
 var rise:Control=g.ui.action_buttons["talk"]
 check(rise.is_visible_in_tree(),"Context Talk available during initial awakening")
 await touch(rise.get_global_rect().get_center(),12);await frames(6)
 check(not g.resting and g.campaign.story.awakening_stage==2,"Real raw Talk tap stands up from prologue fire")
 await test_at(Vector2i(960,540),"16x9")
 g.realm.quality="medium";g.realm._apply_mobile_render_target();await frames(4)
 await test_at(Vector2i(2048,922),"ultrawide_medium")
 # Move to a fixture deliberately well away from all interactions, still in room.
 var def:Dictionary=g.interiors.ROOM_DEFS["tavern"]
 g._teleport(def.center+Vector3(0,g.interiors.FLOOR_Y,-def.size.y*.5+1.0));await frames(15)
 check(not g.ui.action_buttons["talk"].is_visible_in_tree(),"No NPC interaction target when far from pins")
 print("TALK123_RESULT ",failures);RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
