extends SceneTree
const Models=preload("res://world/loot_models.gd")
func _initialize():call_deferred("run")
func run():
 var scene:=Node3D.new();root.add_child(scene)
 var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#252a32")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#c0d2ee");env.ambient_light_energy=.62
 var w:=WorldEnvironment.new();w.environment=env;scene.add_child(w)
 var light:=DirectionalLight3D.new();scene.add_child(light);light.rotation_degrees=Vector3(-58,-32,0);light.light_energy=1.35
 var fill:=DirectionalLight3D.new();scene.add_child(fill);fill.rotation_degrees=Vector3(-30,130,0);fill.light_energy=.65;fill.light_color=Color("#abc5ff")
 var model:=Models.new()
 var ids:=["dragon_heart","dragon_scales","water_core","rusty_dagger","coin_pouch"]
 var material:=StandardMaterial3D.new();material.albedo_color=Color("#363f4a");material.roughness=.75
 for i in range(ids.size()):
  var x:float=(i-2)*1.02
  var pedestal:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=Vector3(.91,.10,.92)
  pedestal.mesh=box;pedestal.material_override=material;pedestal.position=Vector3(x,-.05,0);scene.add_child(pedestal)
  var n:Node3D=model.create(ids[i]);scene.add_child(n);n.position=Vector3(x,0,0)
  assert(n.has_meta("pilot_asset"))
 var camera:=Camera3D.new();scene.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=2.4
 camera.position=Vector3(2.1,4.5,6.6);camera.look_at(Vector3(0,.15,0));camera.make_current()
 for i in range(4):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://QA/v13/pilot_loot/pilot_loot_godot.png")
 print("LOOT_PILOT_CAPTURE COMPLETE");scene.queue_free();model=null;await process_frame;quit()
