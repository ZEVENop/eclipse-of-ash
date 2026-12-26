extends SceneTree
func _initialize():call_deferred("run")
func run():
 var env:=WorldEnvironment.new()
 var e:=Environment.new();e.background_mode=Environment.BG_COLOR;e.background_color=Color(.009,.008,.025);e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color(.55,.62,.91);e.ambient_light_energy=.75;env.environment=e;root.add_child(env)
 var light:=DirectionalLight3D.new();root.add_child(light);light.rotation_degrees=Vector3(-33,-28,0);light.light_energy=1.2
 var names:=["moon_crescent","moon","moon_laughing"]
 for i in range(names.size()):
  var scene:PackedScene=load("res://assets/cosmic/"+names[i]+".glb")
  var n:Node3D=scene.instantiate();root.add_child(n)
  n.position=Vector3((i-1)*2.65,0,0)
  n.rotation.y=PI
 var c:=Camera3D.new();root.add_child(c);c.position=Vector3(0,0,-11);c.look_at(Vector3.ZERO);c.current=true;c.fov=47
 for i in range(5):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://QA/v08/final-lunar-meshes.png")
 print("FINAL_LUNAR_GL_CAPTURE")
 quit()
