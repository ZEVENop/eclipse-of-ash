extends SceneTree
const Models=preload("res://world/loot_models.gd")
func _initialize():call_deferred("run")
func run():
 var scene:=Node3D.new();root.add_child(scene)
 var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#242932")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#c2d1ee");env.ambient_light_energy=.68
 var w:=WorldEnvironment.new();w.environment=env;scene.add_child(w)
 var light:=DirectionalLight3D.new();scene.add_child(light);light.rotation_degrees=Vector3(-52,-34,0);light.light_energy=1.4
 var fill:=DirectionalLight3D.new();scene.add_child(fill);fill.rotation_degrees=Vector3(-25,139,0);fill.light_energy=.72;fill.light_color=Color("#abc7ff")
 var models:=Models.new()
 var groups:=[["ruby_soul_gem","sapphire_soul_gem","mana_crystal","dragon_fang"],["skull","health_potion","void_orb","rune_stone"],["dragon_claw","demon_core","abyssal_shard","eclipse_crown"]]
 var material:=StandardMaterial3D.new();material.albedo_color=Color("#363e48");material.roughness=.78
 for i in range(4):
  var x:float=(i-1.5)*1.00
  var p:=MeshInstance3D.new();var box:=BoxMesh.new();box.size=Vector3(.89,.10,.89);p.mesh=box;p.material_override=material;p.position=Vector3(x,-.05,0);scene.add_child(p)
 var camera:=Camera3D.new();scene.add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.size=2.3
 camera.position=Vector3(1.6,3.6,5.4);camera.look_at(Vector3(0,.12,0));camera.make_current()
 for idx in range(groups.size()):
  var art:=Node3D.new();scene.add_child(art)
  for i in range(4):
   var id:String=groups[idx][i];var n:Node3D=models.create(id);art.add_child(n);n.position=Vector3((i-1.5)*1.,0,0)
   assert(n.get_meta("roster_asset","")==Models.ROSTER_ASSETS[id])
  for i in range(4):await process_frame
  await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png("res://QA/v13/roster_loot/roster_loot_godot_group_%d.png"%(idx+1))
  print("ROSTER_LOOT_RENDER_GROUP ",idx+1);art.free()
 print("ROSTER_LOOT_RENDER COMPLETE");scene.queue_free();models=null;await process_frame;quit()
