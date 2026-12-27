extends SceneTree
var failures:int=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("PREVIEW78_PASS " if ok else "PREVIEW78_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await process_frame
func run():
 root.size=Vector2i(960,540)
 var ui:CanvasLayer=load("res://ui/hud.gd").new()
 root.add_child(ui);await frames(8)
 ui.request_start(false,false,false,true);await frames(4)
 ui.preview_selected_class("mage");await frames(4)
 ui.preview_selected_class("swordsman");await frames(4)
 var preview:SubViewportContainer=ui.class_preview
 check(preview.cache.size()>=2 and is_instance_valid(preview.actor),"Actual guided menu builds real preview instances before gameplay")
 var former:Array=preview.cache.values()
 ui.switch("play");await frames(3)
 check(preview.cache.is_empty() and not is_instance_valid(preview.actor) and preview.gameplay_released and preview.warm_order.is_empty(),"Entering gameplay releases independently rigged menu previews")
 check(former.all(func(n):return not is_instance_valid(n)),"No old preview instances retained")
 check(preview.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED and not root.disable_3d,"Preview does not render, actual game viewport remains active")
 for i in 40:
  if preview.requests.is_empty():break
  await frames(1)
 check(preview.cache.is_empty() and preview.warm_order.is_empty(),"Outstanding resource loads do not instantiate maps during gameplay")
 ui.switch("menu");ui.request_start(false,false,false,true);await frames(5)
 check(not preview.gameplay_released and is_instance_valid(preview.actor) and preview.actor.has_skeleton(),"Return to menu safely rebuilds selected real preview")
 ui.queue_free();await frames(3)
 print("PREVIEW78_RESULT ",failures);quit(failures)
