extends SceneTree
# Selected PBR data maps only: original artistic images and actor rigs unchanged.
const MAPS:Array=[
 {"path":"res://assets/world/mushroom_cap_normal_v22.png","width":512,"height":512,"normal":true,"format":28,"bytes":262196,"sha":"7cc5fb4ba4822a9dba8f84a31279268b5dfd5b19cd3573ae68081818b6111745"},
 {"path":"res://assets/pbr/wood_planks_dirt_nor_gl.jpg","width":512,"height":512,"normal":true,"format":28,"bytes":349604,"sha":"957e6523cdf9807a3bc30717f59cbd02b60cedddf95cabf3a9847d598a5ec9db"},
 {"path":"res://assets/actors/b05_30_ember_dragon_fire_dragon_Ember scorched obsidian horn V22 keratin normal.png","width":640,"height":640,"normal":true,"format":28,"bytes":546292,"sha":"736c09bc5afa2e6a473786021583e71966bb784eb057fa275e6162c8fe97364b"},
 {"path":"res://assets/actors/b05_30_ember_dragon_fire_dragon_Ember magma throat belly V22 keratin normal.png","width":640,"height":640,"normal":true,"format":28,"bytes":546292,"sha":"17744651e3a337fb8c46581045e8a8e08923265a1b9b8fca55f07ba2b0549b85"},
 {"path":"res://assets/actors/b05_30_ember_dragon_fire_dragon_Ember carbon red lava scales V22 keratin normal.png","width":640,"height":640,"normal":true,"format":28,"bytes":546292,"sha":"a828b0180c99cb89c6c7c6194915e4c11b3f99f349f245127b6bddfe880b0b9a"},
 {"path":"res://assets/actors/b05_30_ember_dragon_fire_dragon_Ember burnt oxblood wing leather V22 membrane tension normal.png","width":512,"height":512,"normal":true,"format":28,"bytes":349604,"sha":"bde3aa40c18a6d7dbf869068dfe643c14aaa14746f48ae9e70336944e52660a8"},
 {"path":"res://assets/actors/b05_29_frost_wyvern_ice_dragon_Ancient glacial ivory horns V22 keratin normal.png","width":640,"height":640,"normal":true,"format":28,"bytes":546292,"sha":"b5fe1320db761af329b8517a562174fe9c02debd594b4e552f0fa6efb81546ea"},
 {"path":"res://assets/actors/b05_29_frost_wyvern_ice_dragon_Frost pale plated underbelly V22 keratin normal.png","width":640,"height":640,"normal":true,"format":28,"bytes":546292,"sha":"4ce07d7c88edc785026ef7d4ce8fbd2ed61f26db137c187d8b244c1691a24685"},
 {"path":"res://assets/actors/b05_29_frost_wyvern_ice_dragon_Frost glacier slate scales V22 keratin normal.png","width":640,"height":640,"normal":true,"format":28,"bytes":546292,"sha":"7a7a9bde52f0b74356b1436d66db916ba0297d58859a9dd44030c95b94a827f3"},
 {"path":"res://assets/actors/b05_31_black_onyx_dragon_OnyxWingRoughness.png","width":512,"height":512,"normal":false,"format":30,"bytes":174828,"sha":"50f5d6d40d0a6bbf1e018c5ad32247843bc840432fb8580d5fe6aae948e43178"},
 {"path":"res://assets/actors/b05_31_black_onyx_dragon_OnyxWingNormal.jpg","width":1024,"height":1024,"normal":true,"format":28,"bytes":1398180,"sha":"4e8ae634b2bea25a7ff1fe564274231c60638fe72c690abd8fe60bfaed8e6ff2"},
 {"path":"res://assets/actors/b05_28_hollow_winged_knight_b05_28_hollow_winged_knight_worn_steel_normal.png","width":512,"height":512,"normal":true,"format":28,"bytes":349604,"sha":"332efab2502598d83a88d22937d12cf9703c93d05ebb0ed599d34970d2434889"},
 {"path":"res://assets/actors/b05_28_hollow_winged_knight_DemonKnight_trim_honed_normal.png","width":512,"height":512,"normal":true,"format":28,"bytes":349604,"sha":"130643feaa1f0a2f44e1d9e474d67f76990fe85f05eb527b55b76df8c1e58e54"},
 {"path":"res://assets/actors/b05_28_hollow_winged_knight_b05_28_hollow_winged_knight_wing_membrane_normal.png","width":512,"height":512,"normal":true,"format":28,"bytes":349604,"sha":"508e0056d54106f541abf2d813ef559bab8758462635236336dc2360a68555be"},
 {"path":"res://assets/actors/player_v22/fallen_knight_Knight steel Normal.png","width":1024,"height":1024,"normal":true,"format":28,"bytes":1398180,"sha":"9f3cd7d71af9e6061b13d7315f8af9fab063b482ec7da659079083545fb12694","embedded":0,"source_sha":"d3cbc467586cbd49745f1de0d4c26132e0cfd098f46c7abefe56ca898a99ce2b"},
 {"path":"res://assets/actors/player_v22/fallen_knight_Fallen_meadow_CC0_normal.jpg","width":2048,"height":2048,"normal":true,"format":28,"bytes":5592484,"sha":"a964ec635c5eb97a92e601f25ab0cb1b6da1b7917dca25b0bb96d0dec14d2e84","embedded":24,"source_sha":"090ed3d149a6853fa27c1bcb5c622edcddc36da8f072b53e6f662cc4c6e030c0"},
 {"path":"res://assets/actors/player_v22/fallen_knight_Knight trim Normal.png","width":512,"height":512,"normal":true,"format":28,"bytes":349604,"sha":"e36440e24cfb2667903508119a453108e0f3f63801cac5bb24e98d880faa3205","embedded":4,"source_sha":"e210aa45eaedb5b7c2d080c4a779d685bf1570373aa259c38ef1af3b78bbd29a"},
 {"path":"res://assets/actors/player_v22/fallen_knight_Knight edge Normal.png","width":512,"height":512,"normal":true,"format":28,"bytes":349604,"sha":"f4a00b96ebd0c0deef6cdead8d9a4574f5b1f25a78845cf30dd7b55d4f08004f","embedded":2,"source_sha":"ebd20b36b580f2389ff0549896557f20bf8caa36f1aed70a09c937189961dec3"},
 {"path":"res://assets/actors/player_v22/fallen_knight_Leather Scabbard Normal.png","width":256,"height":1024,"normal":true,"format":28,"bytes":349636,"sha":"61eb18c0a611659920308bc56dbf31563dd709004079dd13a66b39175e5c9ec5","embedded":14,"source_sha":"2207644b65375b6dee114d9b85c6920c86a2ead2d9d85401870273652355f3b7"},
]

var failures:=0
var expected:Dictionary={}
func _initialize():call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("DATA168_PASS " if ok else "DATA168_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int)->void:
 for i in n:await physics_frame
func sha(b:PackedByteArray)->String:
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(b);return h.finish().hex_encode()
func tex(t:Variant,slot:String,m:Material,found:Dictionary,valid:Dictionary):
 if not t is Texture2D or not expected.has(t.resource_path):return
 var p:String=t.resource_path;found[p]=t
 var allowed:bool=(m is StandardMaterial3D and slot=="normal_texture") if expected[p].normal else (m is StandardMaterial3D and slot in ["roughness_texture","metallic_texture","ao_texture"])
 if not allowed:valid[p]=false
func mat(m:Material,seen:Dictionary,found:Dictionary,valid:Dictionary):
 if m==null or seen.has(m.get_instance_id()):return
 seen[m.get_instance_id()]=true
 if m is ShaderMaterial and m.shader!=null:
  for u in m.shader.get_shader_uniform_list():
   if u.type==TYPE_OBJECT:tex(m.get_shader_parameter(u.name),u.name,m,found,valid)
 else:
  for prop in m.get_property_list():
   if prop.type==TYPE_OBJECT and String(prop.name).ends_with("_texture"):tex(m.get(prop.name),prop.name,m,found,valid)
 mat(m.next_pass,seen,found,valid)
func collect(n:Node,seen:Dictionary,found:Dictionary,valid:Dictionary):
 if n is MeshInstance3D and n.mesh!=null:
  for i in n.mesh.get_surface_count():
   var m:Material=n.material_override
   if m==null and i<n.get_surface_override_material_count():m=n.get_surface_override_material(i)
   if m==null:m=n.mesh.surface_get_material(i)
   mat(m,seen,found,valid)
  mat(n.material_overlay,seen,found,valid)
 elif n is MultiMeshInstance3D and n.multimesh!=null and n.multimesh.mesh!=null:
  for i in n.multimesh.mesh.get_surface_count():mat(n.material_override if n.material_override!=null else n.multimesh.mesh.surface_get_material(i),seen,found,valid)
  mat(n.material_overlay,seen,found,valid)
 for c in n.get_children():collect(c,seen,found,valid)
func run()->void:
 root.size=Vector2i(960,540)
 var gl:=DisplayServer.get_name()!="headless"
 if gl:await process_frame;await RenderingServer.frame_post_draw
 var before:float=Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
 var retained:Dictionary={};var import_ok:=true;var total:=0
 for q in MAPS:
  var path:String=q.path;expected[path]=q
  var t:Texture2D=load(path)
  if t==null or t.get_width()!=q.width or t.get_height()!=q.height or t.resource_path!=path:import_ok=false;continue
  retained[path]=t
 check(import_ok and retained.size()==19,"Actual nineteen selected original PBR data maps retain native dimensions")
 if gl:
  await process_frame;await RenderingServer.frame_post_draw
  await process_frame;await RenderingServer.frame_post_draw
 var after:float=Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
 print("DATA168_GPU_SELECTED_BYTES ",before," ",after," ",after-before)
 check(not gl or (after>before and after-before<24.*1048576.),"Actual desktop GPU budget of selected maps bounded (not handset)")
 var codec_ok:=true;var verified:=0
 for q in MAPS:
  var cfg:=ConfigFile.new()
  if cfg.load(q.path+".import")!=OK:codec_ok=false;continue
  var file:String=cfg.get_value("remap","path.etc2",cfg.get_value("remap","path",""))
  if not file.ends_with(".etc2.ctex"):codec_ok=false;continue
  var b:PackedByteArray=FileAccess.get_file_as_bytes(file)
  if b.size()!=q.bytes or b.slice(0,4).get_string_from_ascii()!="GST2" or b.decode_u16(40)!=q.width or b.decode_u16(42)!=q.height or b.decode_u32(48)!=q.format or sha(b)!=q.sha:codec_ok=false;continue
  total+=b.size();verified+=1
 print("DATA168_ETC2_BYTES ",verified," ",total)
 check(codec_ok and verified==19,"Exact decoder-verified ETC2 payload bytes in all nineteen actual imports")
 var source_path:="res://assets/actors/player_v22/fallen_knight.glb"
 var source_available:=FileAccess.file_exists(source_path)
 var embedded_ok:=true;var embedded_count:=0
 if source_available:
  var b:PackedByteArray=FileAccess.get_file_as_bytes(source_path)
  var json_len:int=b.decode_u32(12)
  var j:Dictionary=JSON.parse_string(b.slice(20,20+json_len).get_string_from_utf8())
  var binary_start:int=28+json_len
  for q in MAPS:
   if not q.has("embedded"):continue
   var v:Dictionary=j.bufferViews[j.images[q.embedded].bufferView]
   var offset:int=binary_start+int(v.get("byteOffset",0))
   var raw:PackedByteArray=b.slice(offset,offset+int(v.byteLength))
   if sha(raw)!=q.source_sha or raw!=FileAccess.get_file_as_bytes(q.path):embedded_ok=false
   embedded_count+=1
 print("DATA168_EMBEDDED ",source_available," ",embedded_count)
 check(embedded_ok and (not source_available or embedded_count==5),"Five explicitly imported Knight normal images are exact original GLB embedded bytes when source available; compiled bytes checked above")
 if gl:RenderingServer.render_loop_enabled=false
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(12)
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(20)
 var found:Dictionary={};var valid:Dictionary={};collect(g,{},found,valid)
 # The original boss is not a combat enemy in Chill. Instantiate the exact
 # original roster in this isolated QA scene to audit its material slots.
 if found.size()!=19:
  var rec:Dictionary=load("res://world/monster_roster_v13.gd").get_record("hollow_winged_knight")
  var wing:Node3D=g.battle.spawn(str(rec.legacy_kind),0.,0.,float(rec.hp),float(rec.scale),300.,"hollow_winged_knight")
  if is_instance_valid(wing):collect(wing,{},found,valid);wing.hide()
 var same:=found.size()==19 and valid.is_empty()
 for p in retained:
  if found.get(p)!=retained[p]:same=false
 print("DATA168_MATERIALS ",found.size()," invalid ",valid)
 check(same,"All original live material references, normal/data slots and same shared resources retained")
 var r:Node3D=g.realm;var z:=14.;var x:float=r.path_x(z)+2.1;var original:Mesh=r.terrain_fill.terrain_mesh.mesh;var h:float=r.height_at(x,z)
 for q in ["low","medium","high"]:r.set_quality(q,true)
 check(r.terrain_fill.terrain_mesh.mesh==original and r.height_at(x,z)==h and g.hero.visual.scene_file_path.ends_with("fallen_knight.glb"),"Original world/character geometry and source identity retained")
 g._teleport(Vector3(x,r.road_y(z)+.08,z));g.camera_yaw=0.;g.smooth_yaw=0.;await frames(20);var old:Vector3=g.player_body.position
 g.ui.joystick.active_pointer=-1;g.ui.joystick.axis=Vector2(0.,-.65);await frames(70);g.ui.joystick.reset()
 check(g.player_body.position.distance_to(old)>.8 and g.grounded,"Actual single-Knight physical movement remains intact")
 if gl:
  RenderingServer.render_loop_enabled=true;await process_frame;await RenderingServer.frame_post_draw
  await process_frame;await RenderingServer.frame_post_draw
  var d:String=OS.get_environment("NPC_CAPTURE_DIR")
  if not d.is_empty():root.get_texture().get_image().save_png(d+"/live.png")
  print("DATA168_LIVE_GPU ",Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
  RenderingServer.render_loop_enabled=false
 print("DATA168_RESULT ",failures)
 g.queue_free();await process_frame;RenderingServer.render_loop_enabled=true;quit(failures)
