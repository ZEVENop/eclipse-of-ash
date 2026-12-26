extends SceneTree
func _initialize():call_deferred("run")
func run():
 var env:=WorldEnvironment.new();var e:=Environment.new();e.background_mode=Environment.BG_COLOR;e.background_color=Color(.021,.03,.05);e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color(.85,.87,.98);e.ambient_light_energy=1.05;env.environment=e;root.add_child(env)
 var light:=DirectionalLight3D.new();root.add_child(light);light.rotation_degrees=Vector3(-25,155,0);light.light_energy=1.6
 var camera:=Camera3D.new();root.add_child(camera);camera.position=Vector3(0,1.5,-10.0);camera.look_at(Vector3(0,1.15,0));camera.current=true;camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=5.7
 var groups:=[["royal_sentinel","royal_archer","royal_king","royal_pikeman","royal_captain"],["companion_aldric","companion_seren","companion_riel","companion_bram"]]
 for i in range(groups.size()):
  var stage:=Node3D.new();root.add_child(stage)
  for j in range(groups[i].size()):
   var model:String=groups[i][j]
   var n:Node3D=load("res://assets/actors/"+model+".glb").instantiate();stage.add_child(n);n.position=Vector3((float(j)-(float(groups[i].size())-1.0)*.5)*1.95,0,0)
   var tag:=Label3D.new();tag.text=model.replace("companion_","").replace("_"," ").to_upper();tag.font_size=32;tag.pixel_size=.0055;tag.position=Vector3(0,2.4,0);tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED;tag.modulate=Color(1,.9,.6);n.add_child(tag)
  for j in range(4):await process_frame
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("res://QA/v08/"+("royal-guards" if i==0 else "crew-models")+".png")
  stage.queue_free();await process_frame
 print("GUARD_RENDER_COMPLETE")
 quit()
