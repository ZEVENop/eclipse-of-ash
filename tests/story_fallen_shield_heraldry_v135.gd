extends SceneTree
## Original actual Fallen Knight heater shield panel only. Real Story, Chill,
## selector and legacy assets; original skeleton and combat still active.
var g:Node3D
var failures:=0
var samples:int=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func check(ok:bool,msg:String):
 print(("SHIELD135_PASS " if ok else "SHIELD135_FAIL ")+msg)
 if not ok:failures+=1
func scene():
 if is_instance_valid(g):g.queue_free();await process_frame
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(6)
func inspect(visual:Node3D,label:String):
 var sh:MeshInstance3D=visual.find_child("KnightHeaterShield",true,false)
 if not is_instance_valid(sh):check(false,label+" actual shield node missing");return
 var am:ArrayMesh=sh.mesh
 var count:Array[int]=[];var vertices:Array[int]=[]
 for i in am.get_surface_count():
  count.append(am.surface_get_array_index_len(i));vertices.append(am.surface_get_array_len(i))
 check(count==[192,192,138,4080] and vertices==[132,132,105,938],label+" original four surfaces, vertices, indices")
 var m:StandardMaterial3D=sh.get_active_material(1)
 check(is_instance_valid(m) and m.resource_name=="Fallen Knight · scorched royal heraldry" and not m.has_meta("fallen_ash_finish") and is_zero_approx(m.metallic),label+" actual dedicated matte painted shield material")
 if is_instance_valid(m):
  check(is_instance_valid(m.albedo_texture) and m.albedo_texture.get_size()==Vector2(1024,1024) and is_instance_valid(m.normal_texture) and m.normal_texture.get_size()==Vector2(512,512) and is_instance_valid(m.roughness_texture) and m.roughness_texture.get_size()==Vector2(512,512),label+" real color 1024 and compact roughness/normal 512 textures")
 var a:Array=am.surface_get_arrays(1);var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV];var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
 var front:=0;var back:=0;var mixed:=0;var bounds:=true
 for v in uv:bounds=bounds and v.x>=0. and v.x<=1. and v.y>=0. and v.y<=1.
 for i in range(0,idx.size(),3):
  var left:=0
  for k in 3:
   if uv[idx[i+k]].x<.5:left+=1
  if left==3:front+=1
  elif left==0:back+=1
  else:mixed+=1
 print("SHIELD135_UV ",label," front ",front," backAndEdges ",back," mixed ",mixed)
 check(bounds and front==33 and back==31 and mixed==0,label+" only exterior triangles use original heraldry")
 var cape:MeshInstance3D=visual.find_child("ThickTatteredCloak",true,false)
 check(is_instance_valid(cape) and cape.get_blend_shape_count()>0 and cape.get_active_material(0).resource_name=="Knight cloth" and not cape.get_active_material(0).resource_name.contains("heraldry"),label+" original cape motion and separate cloth unchanged")
 samples+=1
func finish():
 check(samples==3,"Actual three supported hero presentations inspected")
 print("SHIELD135_RESULT ",failures)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 await scene()
 check(g._player_model_path("swordsman").ends_with("/hero_rigged.glb"),"Legacy original Cobalt Knight still default outside guided modes")
 g.ui.request_start(false,false,false,true);g.ui.preview_selected_class("swordsman");await frames(4)
 inspect(g.ui.class_preview.actor.visual,"Selector")
 await capture("01_selector")
 g.ui.confirm_class();await frames(7)
 inspect(g.hero.visual,"Story")
 check(g.hero.rig.skeleton.get_bone_count()==79 and g.hero.weighted_melee.valid and g.hero.foot_plant!=null and g.hero.knight_mantle!=null,"Original Story rig, melee collision, feet and cape")
 g.action("talk");await frames(12)
 g.action("sheathe");await frames(15)
 check(not g.resting and not g.hero.sword_sheathed and g.hero.pivots["Sword"].visible and g.hero.empty_scabbard.visible,"Original Story stand and real draw retained")
 await capture("02_story_draw")
 await scene()
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(10)
 check(g.campaign.chill and g.campaign.story.simple_knight and g.hero.visual.scene_file_path.ends_with("/fallen_knight.glb"),"Actual Chill uses same one Fallen Knight")
 inspect(g.hero.visual,"Chill")
 await capture("03_chill")
 check(g._player_model_path("elf").ends_with("/elf.glb"),"Original other-class asset unchanged")
 await finish()
