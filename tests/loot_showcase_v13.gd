extends SceneTree
const Models=preload("res://world/loot_models.gd")
func _initialize():call_deferred("run")
func run():
 var scene:=Node3D.new();root.add_child(scene)
 var environ:=WorldEnvironment.new();var env:=Environment.new()
 env.background_mode=Environment.BG_COLOR;env.background_color=Color("#252830")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#d5e3f6");env.ambient_light_energy=.72
 environ.environment=env;scene.add_child(environ)
 var light:=DirectionalLight3D.new();scene.add_child(light);light.rotation_degrees=Vector3(-55,25,0);light.light_energy=1.7
 var model:=Models.new()
 var ids:=["rusty_dagger","coin_pouch","mana_crystal","skull","health_potion","void_orb","rune_stone","dragon_claw","dragon_heart","dragon_scales","ruby_soul_gem","dragon_fang","gold_hoard","hellfire_core","demon_king_crown"]
 var bg:=StandardMaterial3D.new();bg.albedo_color=Color("#333a45");bg.roughness=.9
 for i in range(ids.size()):
  var x:float=(i%5-2)*1.24;var z:float=(i/5-1)*1.30
  var ped:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=Vector3(1.15,.07,1.15)
  ped.mesh=box;ped.material_override=bg;scene.add_child(ped);ped.position=Vector3(x,-.04,z)
  var item:Node3D=model.create(ids[i]);scene.add_child(item);item.position=Vector3(x,0,z)
 var camera:=Camera3D.new();scene.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=6.6;camera.position=Vector3(0,8,6);camera.look_at(Vector3(0,0,0));camera.make_current()
 for i in range(5):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://QA/v13/roster-loot-model-showcase.png")
 print("LOOT RENDER COMPLETE");quit()
