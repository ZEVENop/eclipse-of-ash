extends SceneTree
# The original licensed rock source and shader are kept exactly.
const ROCK_PATH="res://assets/pbr/lichen_rock_diff.jpg"
const ORIGINAL_BASE_HEX_SHA="afa60eaaa84341cd2071ffa3f2919fb8282b9f2f13e7096f2fec09766cb38987"
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,detail:String):
 print(("MIP114_PASS " if ok else "MIP114_FAIL ")+detail)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func run():
 var t:Texture2D=load(ROCK_PATH);var image:Image=t.get_image()
 check(image.get_width()==1024 and image.get_height()==1024 and image.get_mipmap_count()==10,"Original 1024px rock now has all ten mip levels")
 var base:Image=image.duplicate()
 base.clear_mipmaps()
 check(base.get_data().hex_encode().sha256_text()==ORIGINAL_BASE_HEX_SHA,"Decoded base texture bytes exactly match original unmipped import")
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 var r:Node3D=g.realm;var terrain:Node3D=r.terrain_fill
 var road:ShaderMaterial=terrain.ascent_road_material;var earth:ShaderMaterial=terrain.terrain_material
 check(road.get_shader_parameter("stone")==t and earth.get_shader_parameter("rock_tex")==t,"Actual original galaxy road and natural terrain share same imported mipmapped asset")
 check(is_instance_valid(r.expanse) and r.expanse.ruin_stone.albedo_texture==t,"Original distant ruin material uses same asset and mipmap filter")
 var original_sky:String=r.day_night.sky_shader.shader.code
 var points:Array[Vector2]=[]
 for z:float in [-120.,-78.,-35.,0.,32.]:
  for dx:float in [-2.,0.,2.]:points.append(Vector2(r.path_x(z)+dx,z))
 var heights:Array[Vector2]=[]
 for p in points:heights.append(Vector2(r.height_at(p.x,p.y),terrain.mesh_height(p.x,p.y)))
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(5)
 var same:=true
 for q in ["low","medium","high"]:
  r.set_quality(q,true)
  if road.get_shader_parameter("stone")!=t or earth.get_shader_parameter("rock_tex")!=t:same=false
 check(same,"All three quality tiers use same original texture and pre-existing shader filters")
 var geometry_same:=true
 for i in points.size():
  var p:Vector2=points[i]
  if heights[i]!=Vector2(r.height_at(p.x,p.y),terrain.mesh_height(p.x,p.y)):geometry_same=false
 check(geometry_same and original_sky==r.day_night.sky_shader.shader.code,"Actual original terrain height samples and sky unchanged through guided activation")
 print("MIP114_RESULT ",failures);g.queue_free();await process_frame;quit(failures)
