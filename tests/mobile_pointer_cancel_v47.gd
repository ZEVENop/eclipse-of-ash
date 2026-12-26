extends SceneTree
var errors:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("CANCEL47_PASS " if ok else "CANCEL47_FAIL ")+label)
 if not ok:errors+=1
func touch(b:Control,index:int,down:bool,canceled:bool=false)->void:
 var e:=InputEventScreenTouch.new();e.index=index;e.position=b.get_global_rect().get_center();e.pressed=down;e.canceled=canceled;b._input(e)
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame;g.start_game(false,false);await physics_frame
 g.set_physics_process(false);g._select_class("elf");await process_frame
 var site:=Vector3(218.,g.realm.height_at(218.,-118.),-118.)
 g._teleport(site,true);await physics_frame
 g.battle.campaign.chill=false;g.battle.cool=0.;g.battle.stamina=100.
 check(not g.battle._safe(g.hero.position),"Actual non-sanctuary test site permits a normal ranged attack")
 var ui:CanvasLayer=g.ui
 var actions:Array[String]=[];ui.action.connect(func(n:String):actions.append(n))
 var attack:Control=ui.action_buttons["strike"]
 touch(attack,3,true)
 check(g.aiming and attack.held,"Real Elf attack touch starts native aim")
 var phase:float=g.battle.ranged_phase()
 touch(attack,3,false,true)
 check(not g.aiming and not attack.held and g.battle.ranged_phase()==phase and not actions.has("aim_release"),"Canceled attack never releases charged arrow")
 touch(attack,3,true);touch(attack,3,false)
 check(actions.has("aim_release") and g.battle.ranged_phase()>=0.,"Ordinary release still executes genuine ranged attack")
 g.battle._cancel_ranged()
 var stick:Control=ui.joystick
 var e:=InputEventScreenTouch.new();e.index=1;e.position=stick.get_global_transform_with_canvas()* (stick.center+Vector2(0,-stick.radius*.95));e.pressed=true;stick._input(e)
 touch(ui.action_buttons["guard"],2,true)
 touch(attack,3,true)
 check(stick.axis.length()>.8 and ui.guard_held and g.aiming,"Three simultaneous normal touch controls active")
 # Explicit Android pointer cancellation also clears sprint lock immediately.
 e.pressed=false;e.canceled=true;stick._input(e)
 check(stick.axis==Vector2.ZERO and not stick.locked,"Canceled movement pointer cannot leave sprint locked")
 e.pressed=true;e.canceled=false;stick._input(e)
 g.touch_look_id=5
 var a0:=actions.count("aim_release")
 g._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
 check(stick.axis==Vector2.ZERO and not stick.locked and not ui.guard_held and not g.aiming and g.touch_look_id==-1 and actions.count("aim_release")==a0,"App switch cancels all touches and never fires an accidental arrow")
 touch(attack,4,true);ui.open_overlay("map")
 check(not g.aiming and not attack.held and actions.count("aim_release")==a0,"Opening map cancels held aim without firing")
 ui.close_overlay()
 var count0:=actions.count("skill3")+actions.count("ultimate")
 ui.set_power_menu(true)
 var skill:Control=ui.action_buttons["skill3"]
 touch(skill,9,true);touch(skill,9,false,true)
 check(not skill.held and ui.skill_three_press_ms==0 and actions.count("skill3")+actions.count("ultimate")==count0,"Canceled charged skill never fires")
 print("CANCEL47_RESULT ",errors);quit(errors)
