extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("GROUND107_PASS " if ok else "GROUND107_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 var r:Node3D=g.realm;var t:Node3D=r.terrain_fill
 var mat:ShaderMaterial=t.terrain_material
 var sky:String=r.day_night.sky_shader.shader.code
 var physical:int=t.find_children("*","StaticBody3D",true,false).size()
 var obstacles:int=r.obstacles.size()
 var meshes:Array[Mesh]=[]
 for n in t.find_children("*","MeshInstance3D",true,false):
  if n.material_override==mat:meshes.append(n.mesh)
 var positions:Array[Vector2]=[]
 for z:float in [-80.,-35.,-16.,0.,18.,54.,85.]:
  for x:float in [-18.,-6.,0.,6.,18.]:
   positions.append(Vector2(r.path_x(z)+x,z))
 var ground:Array[Vector2]=[]
 for p in positions:ground.append(Vector2(r.height_at(p.x,p.y),t.mesh_height(p.x,p.y)))
 check(float(mat.get_shader_parameter("story_meadow_surface"))==0.,"Legacy default remains exactly disabled")
 check(mat.get_shader_parameter("hamlet_grass").resource_path.ends_with("leafy_grass_diff_1k.jpg") and mat.get_shader_parameter("hamlet_normal").resource_path.ends_with("leafy_grass_nor_gl_1k.jpg"),"Original credited local CC0 diffuse and normal scan loaded")
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(5)
 check(float(mat.get_shader_parameter("story_meadow_surface"))==1.,"Actual guided New Game activates hamlet terrain material")
 for level in ["low","medium","high"]:t.set_quality(level)
 check(float(mat.get_shader_parameter("story_meadow_surface"))==1.,"All quality tiers retain guided branch")
 var exact:=true
 for i in positions.size():
  var q:Vector2=positions[i]
  if ground[i]!=Vector2(r.height_at(q.x,q.y),t.mesh_height(q.x,q.y)):exact=false
 var after:Array[Mesh]=[]
 for n in t.find_children("*","MeshInstance3D",true,false):
  if n.material_override==mat:after.append(n.mesh)
 check(exact and meshes==after and t.find_children("*","StaticBody3D",true,false).size()==physical and r.obstacles.size()==obstacles,"All 35 world/mesh heights and existing geometry/physical bodies/obstacles unchanged")
 check(r.day_night.sky_shader.shader.code==sky,"Existing living sky shader stays exact")
 t.set_story_stone_realism(false)
 check(float(mat.get_shader_parameter("story_meadow_surface"))==0.,"Legacy restoration returns original terrain shader branch")
 print("GROUND107_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
