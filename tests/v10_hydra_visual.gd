extends SceneTree
func _initialize():call_deferred("run")
func run():
 var stage:=Node3D.new();root.add_child(stage)
 var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color(.028,.018,.085);env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color(.51,.62,.95);env.environment.ambient_light_energy=.5;stage.add_child(env)
 for i in range(2):
  var light:=DirectionalLight3D.new();light.light_color=Color(1.0,.5,.35) if i==0 else Color(.40,.50,1.0);light.light_energy=1.5;stage.add_child(light);light.rotation_degrees=Vector3(-36,(-30 if i==0 else 135),0)
 var actor=load("res://combat/actor.gd").new();stage.add_child(actor)
 actor.configure("res://assets/actors/dragon_hydra.glb","dragon",100.0,Vector3.ZERO,1.66)
 actor.rig.play_state("idle",0.0,0,true)
 var new_wings=preload("res://world/dragon_wings.gd").attach(actor,"dragon",1.66);new_wings.animate(.77,1.28)
 var sk:Skeleton3D=actor.rig.skeleton
 print("HYDRA_BONES ",sk.get_bone_count())
 for name in ["jaw_upper","jaw_upper_l","jaw_upper_r","base","wing_upper.L","wing_upper.R","back1"]:
  print("HEAD ",name," ",sk.find_bone(name),": ",sk.global_transform*sk.get_bone_global_pose(sk.find_bone(name)).origin)
 var cam:=Camera3D.new();stage.add_child(cam);cam.current=true;cam.position=Vector3(29,19,-39);cam.look_at(Vector3(0,9,0));cam.fov=50.0
 actor.rig.player.advance(.85)
 for i in range(7):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://QA/v10/hydra-real-model.png")
 cam.position=Vector3(0,13,-36);cam.look_at(Vector3(0,8,0))
 for i in range(5):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://QA/v10/hydra-real-model-front.png")
 quit()
