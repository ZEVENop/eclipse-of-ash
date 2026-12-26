extends SceneTree
const Profiles=preload("res://core/class_profiles.gd")
var failures:=0
var events:Array[String]=[]
var starts:=0
var endings:Array[String]=[]
func _initialize()->void:call_deferred("run")
func check(ok:bool,description:String)->void:
 print(("ORIGIN22_PASS " if ok else "ORIGIN22_FAIL ")+description)
 if not ok:failures+=1
func frames(n:int)->void:
 for i in n:await process_frame
func click(button:Control)->void:
 var pos:Vector2=button.get_global_rect().get_center()
 var e:=InputEventMouseButton.new()
 e.position=pos;e.global_position=pos;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=true
 root.push_input(e,true);await process_frame
 e=InputEventMouseButton.new()
 e.position=pos;e.global_position=pos;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=false
 root.push_input(e,true);await frames(2)
func layout(ui:CanvasLayer)->bool:
 var vp:Rect2=ui.class_modal.get_viewport_rect()
 for n in ui.class_modal.find_children("*","Control",true,false):
  if n.is_visible_in_tree() and not vp.grow(1).encloses(n.get_global_rect()):
   print("ORIGIN22_OVERFLOW ",n.name," ",n.get_global_rect()," ",vp)
   return false
 return true
func run()->void:
 root.size=Vector2i(960,540)
 var ui:CanvasLayer=load("res://ui/hud.gd").new()
 root.add_child(ui);await frames(5)
 ui.action.connect(func(n):events.append(n))
 ui.start_game.connect(func(_chill,_intro):starts+=1)
 ui.ending.connect(func(n):endings.append(n))
 check(Profiles.ORDER.size()==4 and Profiles.PROFILES.size()==4 and Profiles.get_profile("monster").name=="Knight","Four origins; legacy Monster normalizes safely to Knight")
 ui.set_class("monster")
 check(ui.selected_class=="swordsman" and ui.class_label.text=="CLASS · KNIGHT","Legacy class label entirely migrated")
 if not OS.has_feature("creator_testing") and not "--creator-qa" in OS.get_cmdline_user_args():
  ui.set_creator_mode(true)
  check(not ui.creator_mode and not is_instance_valid(ui.creator_toggle) and not is_instance_valid(ui.creator_warp_button),"Player build constructs no Creator UI and cannot enable it at runtime")
 ui.request_start(false,false);await frames(4)
 check(ui.class_options.size()==4 and ui.class_modal.visible and ui.preview_class=="swordsman","New Game opens four origin cards, default Knight")
 check(layout(ui),"Selector layout in 960x540 bounds")
 var weapons:Dictionary={"swordsman":"Sword","mage":"ArcaneStaff","elf":"KaelLongbow","dwarf":"StoneforgeWarhammer"}
 for k in Profiles.ORDER:
  await click(ui.class_options[k]);await frames(12)
  var p:Dictionary=Profiles.get_profile(k)
  var actor:Node3D=ui.class_preview.actor
  check(ui.preview_class==k and ui.class_title.text==p.name and ui.class_options[k].button_pressed and is_instance_valid(actor) and actor.has_skeleton() and actor.visual.find_child(weapons[k],true,false)!=null and actor.visual.find_child(weapons[k],true,false).is_visible_in_tree() and ui.class_ability.text.contains(str(p.ability)),"Real rigged equipped class and exact selected state: "+k)
  print("ORIGIN22_ASSET ",k," ",ui.class_preview._asset_path(k))
  if "--v22-authored-only" in OS.get_cmdline_user_args():
   check(ui.class_preview._asset_path(k).begins_with("res://assets/actors/player_v22/previews/"),"Uses v22 authored asset instead of fallback: "+k)
   if k=="swordsman":
    var shield:Node3D=actor.visual.find_child("KnightHeaterShield",true,false)
    check(is_instance_valid(shield) and shield.is_visible_in_tree(),"Knight's new heater shield is visible in live preview")
  if DisplayServer.get_name()!="headless":
   await RenderingServer.frame_post_draw
   root.get_texture().get_image().save_png("/tmp/origin22-"+k+".png")
 await click(ui.class_right);check(ui.preview_class=="swordsman","Arrow wraps after Dwarf")
 await click(ui.class_left);check(ui.preview_class=="dwarf","Arrow wraps backward; Monster not selectable")
 var prev:Control=ui.class_preview
 var old_yaw:float=prev.orbit_yaw
 var e:=InputEventScreenTouch.new();e.index=2;e.position=Vector2(100,100);e.pressed=true;prev._gui_input(e)
 var d:=InputEventScreenDrag.new();d.index=2;d.position=Vector2(195,100);d.relative=Vector2(95,0);prev._gui_input(d)
 e.pressed=false;prev._gui_input(e)
 check(absf(prev.orbit_yaw-old_yaw)>1.0,"Touch-indexed swipe rotates actual 3D actor")
 root.size=Vector2i(1280,540);await frames(6)
 check(layout(ui),"Selector layout fits ultrawide viewport")
 if DisplayServer.get_name()!="headless":
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("/tmp/origin22-ultrawide.png")
 var active:=0
 for actor in prev.cache.values():
  if actor.visible and actor.process_mode!=Node.PROCESS_MODE_DISABLED:active+=1
 check(prev.cache.size()==4 and active==1,"Four cached previews, only selected model animates")
 await click(ui.class_begin)
 check(events.has("class_dwarf") and starts==1 and not ui.class_modal.visible,"Begin commits only chosen origin and starts game")
 check(prev.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED and not prev.selector_active,"Hidden preview disables rendering")
 ui.switch("play");await frames(4)
 check(ui.action_buttons["view"].is_visible_in_tree() and ui.action_buttons["mount"].is_visible_in_tree(),"Direct FPP/TPP and Horse remain accessible next to joystick")
 for n in ["view","mount"]:
  var btn:Control=ui.action_buttons[n]
  var te:=InputEventScreenTouch.new();te.index=7;te.position=btn.get_global_rect().get_center();te.pressed=true;btn._input(te)
  te.pressed=false;btn._input(te)
 check(events.has("view") and events.has("mount") and not ui.arm_open,"Direct joystick-side touch controls emit view and horse actions without opening menu")
 ui.finish(false,"",{"title":"CHOICE","body":"A story ending.","covenant":true})
 check(ui.ending_title.text=="CHOICE" and ui.ending_body.text=="A story ending." and ui.ending_covenant_button.visible,"Story epilogue and earned third choice")
 ui.finish(false,"",{"title":"CHOICE","covenant":false})
 check(not ui.ending_covenant_button.visible,"Third choice hidden without earned story conditions")
 check(ui.ending_explore_button.visible and not ui.ending_return_button.visible,"Pending ending allows continued exploration")
 await click(ui.ending_explore_button);check(endings.has("return"),"Keep Exploring emits nonfinal return choice")
 ui.finish(false,"freedom",{"title":"EPILOGUE","body":"A realm remade."})
 check(not ui.ending_explore_button.visible and ui.ending_return_button.visible,"Finalized ending returns to title")
 ui.queue_free();await frames(2)
 quit(failures)
