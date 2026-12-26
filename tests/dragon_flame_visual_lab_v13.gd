extends SceneTree
## Fast visual/type probe in a neutral lit scene. Actual gameplay validation
## is separate in dragon_flame_game_v13.gd.
const Flame=preload("res://world/dragon_breath.gd")
var world:Node3D
var cam:Camera3D
var env:WorldEnvironment
var failures:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,s:String)->void:
 print(("FLAME_LAB_PASS " if ok else "FLAME_LAB_FAIL ")+s)
 if not ok:failures+=1
func frame()->void:
 await process_frame
 await RenderingServer.frame_post_draw
func save(name:String)->void:
 await frame();await frame()
 var img:=root.get_texture().get_image()
 if not img.is_empty():
  img.save_png("res://QA/v13/flame-lab-"+name+".png")
  print("FLAME_LAB_SAVED ",name)
func run()->void:
 world=Node3D.new();root.add_child(world)
 env=WorldEnvironment.new();env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color(.095,.115,.155)
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color(.6,.66,.8);env.environment.ambient_light_energy=.50
 world.add_child(env)
 var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-45,-60,0);sun.light_energy=.9;world.add_child(sun)
 var floor_mesh:=MeshInstance3D.new();var plane:=PlaneMesh.new();plane.size=Vector2(110,110);floor_mesh.mesh=plane;floor_mesh.position.y=-.15
 var ground:=StandardMaterial3D.new();ground.albedo_color=Color(.23,.24,.27);floor_mesh.material_override=ground;world.add_child(floor_mesh)
 cam=Camera3D.new();world.add_child(cam);cam.position=Vector3(18,8,4);cam.look_at(Vector3(0,3,-12));cam.fov=54;cam.make_current()
 var fx:=Flame.new();world.add_child(fx);fx.configure("dragon",25.0,"high")
 check(fx.step(.43,Vector3(0,4,0),Vector3.FORWARD),"High quality actual volume created")
 check(fx.jet.mesh is CylinderMesh and fx.sample_count==12,"12-step closed frustum")
 await save("high-side")
 fx.step(.13,Vector3(0,4,0),Vector3.FORWARD)
 await save("high-motion")
 cam.position=Vector3(3,7,-28);cam.look_at(Vector3(0,4,-4))
 await save("high-axial")
 cam.position=Vector3(18,8,4);cam.look_at(Vector3(0,3,-12))
 env.environment.background_color=Color(.56,.66,.78)
 await save("high-day")
 fx.queue_free();await frame()
 var low:=Flame.new();world.add_child(low);low.configure("dragon",25.0,"low")
 low.step(.43,Vector3(0,4,0),Vector3.FORWARD)
 check(low.sample_count==5 and low.ember_count==6 and low.stream.multimesh.instance_count==6,"Low quality constrained volume and sparks")
 await save("low-day")
 env.environment.background_color=Color(.095,.115,.155)
 await save("low-night")
 low.queue_free();await frame()
 var cold:=Flame.new();world.add_child(cold);cold.configure("dragon_frost",25.0,"medium")
 cold.step(.43,Vector3(0,4,0),Vector3.FORWARD)
 await save("frost")
 cold.queue_free();await frame()
 print("FLAME_LAB_RESULT ",failures);quit(failures)
