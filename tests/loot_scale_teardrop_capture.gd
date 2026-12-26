extends SceneTree
const Models=preload("res://world/loot_models.gd")
func _initialize():call_deferred("run")
func run():
 var scene:=Node3D.new();root.add_child(scene)
 var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#252a32")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#9aadd0");env.ambient_light_energy=.65
 var w:=WorldEnvironment.new();w.environment=env;scene.add_child(w)
 var l:=DirectionalLight3D.new();scene.add_child(l);l.rotation_degrees=Vector3(-50,-24,0);l.light_energy=1.4
 var fill:=DirectionalLight3D.new();scene.add_child(fill);fill.rotation_degrees=Vector3(-27,145,0);fill.light_energy=.8;fill.light_color=Color("#b0c7ff")
 var model:=Models.new()
 var material:=StandardMaterial3D.new();material.albedo_color=Color("#303844");material.roughness=.75
 var pedestal:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=Vector3(.87,.09,.87);pedestal.mesh=box;pedestal.material_override=material;pedestal.position=Vector3(0,-.045,0);scene.add_child(pedestal)
 var n:Node3D=model.create("dragon_scales");scene.add_child(n);assert(n.has_meta("pilot_asset"))
 var camera:=Camera3D.new();scene.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=1.2
 camera.position=Vector3(.84,1.56,1.3);camera.look_at(Vector3(0,.06,0));camera.make_current()
 for i in range(4):await process_frame
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("res://QA/v13/pilot_loot/pilot_obsidian_scale_godot.png")
 print("TEARDROP_RENDER COMPLETE");scene.queue_free();model=null;await process_frame;quit()
