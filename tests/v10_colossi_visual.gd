extends SceneTree
class Ground:
 extends Node3D
 var mobile_scene:=false
 var quality:="high"
 func height_at(_x:float,_z:float)->float:return -28.0
 func road_y(_z:float)->float:return 17.55
 func path_x(_z:float)->float:return 8.77
func _initialize():call_deferred("run")
func run():
 var g:=Ground.new();root.add_child(g)
 var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color(.012,.008,.06);env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color(.58,.62,1.0);env.environment.ambient_light_energy=.58;g.add_child(env)
 for i in range(2):
  var light:=DirectionalLight3D.new();light.light_color=Color(.77,.82,1.0) if i==0 else Color(.3,.38,1.0);light.light_energy=.65;g.add_child(light);light.rotation_degrees=Vector3(-36,(-30 if i==0 else 135),0)
 var c:=preload("res://world/cursed_colossi.gd").new();root.add_child(c);c.build(g)
 var cam:=Camera3D.new();root.add_child(cam);cam.current=true;cam.fov=57;cam.far=500
 cam.position=c.view_center+Vector3(0,40,-137);cam.look_at(c.view_center+Vector3.UP*30)
 for j in range(4):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://QA/v10/colossi-giant-stone.png")
 c.force_event()
 for j in range(480):
  c.update(1.0/60,cam.position)
  for rec in c.colossi:rec.actor.rig.player.advance(1.0/60)
 for j in range(3):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://QA/v10/colossi-giant-duel.png")
 print("COLASSAL_VISUAL blades ",c.blade_clashes," closest ",c.closest_blade_distance)
 quit()
