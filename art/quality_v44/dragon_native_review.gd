extends SceneTree
func _initialize():call_deferred("run")
func frames(n:int)->void:
 for i in n:await process_frame
func snap(n:String)->void:
 await frames(2);await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("DRAGON_REVIEW_OUT")+"/"+n+".png")
 print("DRAGON44_RENDER ",n)
func run()->void:
 root.size=Vector2i(960,540)
 var world:=Node3D.new();root.add_child(world)
 var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color(.035,.047,.073);env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color(.52,.60,.73);env.environment.ambient_light_energy=.60;world.add_child(env)
 var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-46,-33,0);sun.light_color=Color(.95,.94,1.);sun.light_energy=1.8;sun.shadow_enabled=true;world.add_child(sun)
 var fill:=OmniLight3D.new();fill.position=Vector3(-4,4,5);fill.light_color=Color(.63,.78,1.);fill.light_energy=1.3;fill.omni_range=18;world.add_child(fill)
 var floor:=MeshInstance3D.new();floor.mesh=PlaneMesh.new();floor.mesh.size=Vector2(36,36);var m:=StandardMaterial3D.new();m.albedo_color=Color(.15,.18,.22);m.roughness=.94;floor.material_override=m;world.add_child(floor)
 var cam:=Camera3D.new();cam.fov=38.;cam.far=100.;world.add_child(cam);cam.make_current()
 var actor:Node3D
 for pair in [["frost","b05_29_frost_wyvern_ice_dragon.glb"],["ember","b05_30_ember_dragon_fire_dragon.glb"]]:
  actor=load("res://combat/actor.gd").new();world.add_child(actor);actor.configure("res://assets/actors/"+pair[1],"dragon_frost" if pair[0]=="frost" else "dragon",100.,Vector3.ZERO)
  var rig=actor.rig;var p:AnimationPlayer=rig.player
  p.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
  rig.release_action();p.stop();rig.dragon_locomotion(false,0.);p.advance(.2);p.seek(.4,true);rig.skeleton.force_update_all_bone_transforms()
  cam.position=Vector3(9,5.4,-10.5);cam.look_at(Vector3(0,2.1,0),Vector3.UP);await snap(pair[0]+"_land")
  cam.position=Vector3(3.8,3.9,-6.4);cam.look_at(Vector3(0,2.9,-2.5),Vector3.UP);await snap(pair[0]+"_head")
  rig.release_action();p.stop();rig.dragon_locomotion(true,7.);p.advance(.2);p.seek(.9,true);rig.skeleton.force_update_all_bone_transforms()
  cam.position=Vector3(8,8.5,-13.4);cam.look_at(Vector3(0,3.,0),Vector3.UP);await snap(pair[0]+"_flight")
  actor.queue_free();await process_frame
 print("DRAGON44_REVIEW_RESULT 0");world.queue_free();await process_frame;quit()
