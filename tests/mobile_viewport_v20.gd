extends SceneTree
var failures:=0
var events:Array[String]=[]
func _initialize():call_deferred("run")
func check(v:bool,detail:String)->void:
 print(("CONTROL20_PASS " if v else "CONTROL20_FAIL ")+detail)
 if not v:failures+=1
func frames(n:int)->void:
 for i in n:await process_frame
func visible_names(ui:CanvasLayer)->Array:
 var names:=[]
 for key in ui.action_buttons:
  if ui.action_buttons[key].is_visible_in_tree():names.append(key)
 names.sort()
 return names
func event(ui:CanvasLayer,name:String,index:int,down:bool)->void:
 var b:Control=ui.action_buttons[name]
 var e:=InputEventScreenTouch.new();e.index=index;e.position=b.get_global_rect().get_center();e.pressed=down
 b._input(e)
func hit(ui:CanvasLayer,name:String,index:int=3)->void:
 event(ui,name,index,true);event(ui,name,index,false)
func correct_layout(ui:CanvasLayer)->bool:
 var viewport:Rect2=ui.play.get_viewport_rect()
 var visible:=visible_names(ui)
 for i in visible.size():
  var a:Control=ui.action_buttons[visible[i]]
  if not viewport.encloses(a.get_global_rect()):return false
  for j in range(i+1,visible.size()):
   var b:Control=ui.action_buttons[visible[j]]
   if a.get_global_rect().intersects(b.get_global_rect()):return false
 return true
func run()->void:
 root.size=Vector2i(960,540)
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g);await frames(5)
 g.start_game(false,false);await frames(10)
 g.realm.quality="medium";g.realm._apply_mobile_render_target();await frames(4)
 check(root.content_scale_mode==Window.CONTENT_SCALE_MODE_VIEWPORT,"Mobile medium uses bounded viewport target")
 var ui:CanvasLayer=g.ui
 ui.action.connect(func(name:String):events.append(name))
 ui.set_context_controls(false,false);ui.set_arm_menu(false);ui.set_power_menu(false)
 await frames(2)
 check(visible_names(ui)==["arm_menu","guard","jump","mount","roll","strike","view"],"Direct Horse and FPP/TPP plus five basic actions visible on exploration")
 check(correct_layout(ui),"No default combat button overlaps at 16:9")
 for size_idx in range(3):
  ui.set_joystick_size(size_idx,false);await frames(1)
  var stick_rect:Rect2=ui.joystick.get_global_rect()
  var mount_rect:Rect2=ui.action_buttons["mount"].get_global_rect()
  var view_rect:Rect2=ui.action_buttons["view"].get_global_rect()
  check(not stick_rect.intersects(mount_rect) and not stick_rect.intersects(view_rect) and mount_rect.position.x<stick_rect.end.x+50 and view_rect.position.x<stick_rect.end.x+50,"Horse and FPP/TPP close to joystick without overlap: size %d"%size_idx)
 ui.set_joystick_size(1,false);await frames(1)
 var old_view:bool=g.first_person
 hit(ui,"view")
 check(g.first_person!=old_view and not ui.arm_open,"FPP/TPP toggles actual view directly with menu closed")
 hit(ui,"view")
 g._teleport(Vector3(0,g.realm.road_y(5),5))
 await frames(6)
 if g.riding:hit(ui,"mount")
 g.grounded=true
 hit(ui,"mount")
 check(events.has("mount") and g.riding and not ui.arm_open,"Horse actually mounts directly with menu closed")
 hit(ui,"mount")
 check(not g.riding,"Horse directly dismounts")
 await frames(3)

 # Simultaneous distinct pointer indices retain movement, guard and attack.
 var stick:Control=ui.joystick
 var touch:=InputEventScreenTouch.new();touch.index=1;touch.pressed=true;touch.position=stick.get_global_transform_with_canvas()* (stick.center+Vector2(25,-25))
 stick._input(touch)
 event(ui,"guard",2,true);event(ui,"strike",3,true)
 check(stick.active_pointer==1 and stick.axis.length()>.2 and ui.guard_held and events.has("strike"),"Three simultaneous touch pointers: movement, guard and attack")
 event(ui,"strike",3,false);event(ui,"guard",2,false)
 touch.pressed=false;stick._input(touch)
 check(not ui.guard_held and stick.axis==Vector2.ZERO,"Pointer releases reset held controls")
 hit(ui,"arm_menu")
 check(ui.arm_open and not ui.power_open and visible_names(ui).size()==17 and ui.action_buttons["hero_party"].visible,"Single More menu exposes eight gear actions and optional four-hero party")
 check(correct_layout(ui),"Gear actions and primary buttons do not overlap at 16:9")
 hit(ui,"power_menu")
 check(ui.power_open and not ui.arm_open and visible_names(ui).size()==12,"Skills tab exposes all four skills, hides gear")
 check(correct_layout(ui),"Skill menu fits at 16:9")
 hit(ui,"power_menu");check(ui.arm_open and not ui.power_open,"Switch back to gear")
 hit(ui,"view");check(events.has("view") and not ui.arm_open,"View action remains usable and closes menu")
 hit(ui,"arm_menu");hit(ui,"flask")
 check(events.has("flask") and not ui.arm_open,"Healing works from secondary menu")
 root.size=Vector2i(2048,922);await frames(5)
 print("RENDER20 viewport=",root.get_visible_rect()," physical=",root.size," transform=",root.get_final_transform())
 check(correct_layout(ui),"Default ultra-wide controls remain in viewport and separate")
 hit(ui,"arm_menu");check(correct_layout(ui),"Gear menu stays in bounds ultra-wide")
 ui.set_arm_menu(false);ui.set_context_controls(true,false)
 check(ui.action_buttons["talk"].visible,"Interaction appears only in context")
 ui.set_context_controls(false,true);ui.set_arm_menu(true)
 check(not ui.action_buttons["talk"].visible and not ui.action_buttons["mount"].visible,"No irrelevant talk or horse while indoors")
 ui.open_overlay("map")
 check(not ui.controls_layer.visible and ui.overlay_open(),"Map overlay blocks controls")
 ui.close_overlay();ui.set_context_controls(false,false)
 check(visible_names(ui).size()==7,"Closing overlay restores clean default controls")
 if is_instance_valid(g.creator_editor):
  g.creator_editor.toggle_edit()
  await frames(3)
  check(visible_names(ui).is_empty() and ui.joystick.is_visible_in_tree(),"Creator editor hides conflicting combat controls while preserving movement")
  g.creator_editor.open_catalog();await frames(2)
  check(visible_names(ui).is_empty(),"Creator asset grid keeps combat input out")
  var picker=g.creator_editor.chooser
  var card:Button=picker.cards[1]
  var pointer:=InputEventScreenTouch.new();pointer.index=6;pointer.position=root.get_final_transform()*card.get_global_rect().get_center();pointer.pressed=true
  root.push_input(pointer,false);await frames(1)
  pointer.pressed=false;root.push_input(pointer,false);await frames(1)
  check(picker.selected==1,"Creator picker selects the correct card from raw stretched phone touch")
  var other:Button=picker.cards[2]
  pointer.index=8;pointer.position=root.get_final_transform()*other.get_global_rect().get_center();pointer.pressed=true;root.push_input(pointer,false)
  var drag:=InputEventScreenDrag.new();drag.index=8;drag.position=pointer.position+Vector2(0,36);drag.relative=Vector2(0,36);root.push_input(drag,false)
  pointer.position=drag.position;pointer.pressed=false;root.push_input(pointer,false);await frames(1)
  check(picker.selected==1,"Creator picker drag remains non-selecting after stretch mapping")
  g.creator_editor.close_catalog();g.creator_editor.toggle_edit();await frames(3)
  check(visible_names(ui).size()==7,"Creator exit restores fly-combat controls")
 # Push actual window-space touch coordinate through engine stretch transform.
 ui.set_context_controls(false,false);ui.set_arm_menu(false);ui.set_power_menu(false)
 var b:Control=ui.action_buttons["arm_menu"];var screen_point:Vector2=root.get_final_transform()*b.get_global_rect().get_center()
 var screen_touch:=InputEventScreenTouch.new();screen_touch.index=7;screen_touch.position=screen_point;screen_touch.pressed=true
 root.push_input(screen_touch,false);await frames(2)
 screen_touch.pressed=false;root.push_input(screen_touch,false);await frames(2)
 check(ui.arm_open,"Raw physical touchscreen input passes through capped viewport transform")
 g.realm.quality="high";g.realm._apply_mobile_render_target();await frames(2)
 check(root.content_scale_mode==Window.CONTENT_SCALE_MODE_CANVAS_ITEMS,"High option restores native pixel rendering")
 g.queue_free();await frames(2)
 quit(failures)
