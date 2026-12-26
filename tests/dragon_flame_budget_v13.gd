extends SceneTree
## Geometry budget, exact mouth-plane world scale, and bounded sample count.
## Run headless; actual GL decoder/visual proof is tested separately.
const Flame=preload("res://world/dragon_breath.gd")
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,s:String)->void:
 print(("FLAME_BUDGET_PASS " if ok else "FLAME_BUDGET_FAIL ")+s)
 if not ok:failures+=1
func run()->void:
 var holder:=Node3D.new();root.add_child(holder);holder.scale=Vector3(2,3,4)
 var origin:=Vector3(4,7,-8);var dir:=Vector3(.35,-.24,-1).normalized()
 for tier in ["low","medium","high"]:
  var fx:=Flame.new();holder.add_child(fx);fx.configure("dragon",30.0,tier)
  fx.step(.05,origin,dir)
  check(fx.extent>0 and fx.extent<30,tier+" real attack growth preserved")
  fx.step(.24,origin,dir)
  var mouth:=fx.jet.to_global(Vector3(0,.5,0))
  var end:=fx.jet.to_global(Vector3(0,-.5,0))
  check(mouth.distance_to(origin)<.001 and end.distance_to(origin+dir*30.0)<.002,tier+" correct 30m world plume under nonuniform parent scale")
  var expected:=5 if tier=="low" else (9 if tier=="medium" else 12)
  check(fx.sample_count==expected and (fx.ember_count==6 if tier=="low" else fx.ember_count<=18),tier+" bounded ray and spark budget")
  check(fx.get_child_count()==2 and fx.jet.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and fx.stream.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,tier+" only volume and spark geometry, no extra lights or shadows")
  fx.step(fx.duration-.15-fx.age,origin,dir)
  var a:float=fx.jet_mat.get_shader_parameter("opacity")
  check(absf(a-.5)<.001,tier+" natural end fade")
  check(not fx.step(.20,origin,dir) and not fx.active and fx.is_queued_for_deletion(),tier+" expires at same attack lifetime")
  await process_frame
 holder.queue_free();await process_frame
 print("FLAME_BUDGET_RESULT ",failures)
 quit(failures)
