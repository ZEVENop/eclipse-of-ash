extends SceneTree
const Drink=preload("res://core/potion_drink_v19.gd")
func _initialize():call_deferred("run")
func run():
 var vp:=SubViewport.new();vp.size=Vector2i(256,256);vp.transparent_bg=true;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;vp.msaa_3d=Viewport.MSAA_4X;root.add_child(vp)
 var world:=Node3D.new();vp.add_child(world)
 var env:=WorldEnvironment.new();env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color(0,0,0,0)
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color(.75,.83,1.);env.environment.ambient_light_energy=.62
 world.add_child(env)
 var cam:=Camera3D.new();world.add_child(cam);cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=.255;cam.near=.01;cam.far=3.;cam.position=Vector3(.10,.075,.43);cam.look_at(Vector3(0,.012,0),Vector3.UP);cam.make_current()
 var key:=DirectionalLight3D.new();world.add_child(key);key.rotation_degrees=Vector3(-28,-28,15);key.light_color=Color(1.,.89,.74);key.light_energy=1.65
 var rim:=DirectionalLight3D.new();world.add_child(rim);rim.rotation_degrees=Vector3(-10,145,-15);rim.light_color=Color(.67,.85,1.);rim.light_energy=1.75
 for id in Drink.DRINK_IDS:
  var model:Node3D=Drink.make_bottle(id);world.add_child(model);model.rotation=Vector3(.02,-.20,-.10)
  # Tiny UI icon receives a slightly denser glass highlight for readable
  # clear neck contour, same real bottle mesh, material and contents.
  var glass:MeshInstance3D=model.get_node("Glass")
  var gm:StandardMaterial3D=glass.material_override.duplicate()
  gm.albedo_color=Color(.77,.84,.87,.58);gm.emission_enabled=true;gm.emission=Color(.25,.32,.37);gm.emission_energy_multiplier=.12
  glass.material_override=gm
  for i in range(4):await process_frame
  await RenderingServer.frame_post_draw
  var im:Image=vp.get_texture().get_image();im.resize(128,128,Image.INTERPOLATE_LANCZOS)
  var output:String=OS.get_environment("OUT")+"/"+id+".png";var result:=im.save_png(output)
  print("CN_ICON ",id," result=",result," format=",im.get_format()," size=",im.get_size())
  model.queue_free();await process_frame
 print("CN_ICON_RESULT 0");quit()
