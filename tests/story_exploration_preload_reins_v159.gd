extends SceneTree
## Both changes preserve original gameplay: staged resource preparation, exact leather triangle array submission.
var fails:=0
var g:Node3D
var m:Node3D
var stages:Array=[]
var reference:=ImmediateMesh.new()
var endpoints:Array[Vector3]=[]
var expected_segments:=0
var real_gl:=false
var draw_counts:Dictionary={}
var exact_comparisons:=0
var maximum_pos:=0.
var maximum_normal:=0.
var maximum_uv:=0.
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("STAGE159_PASS " if ok else "STAGE159_FAIL ")+msg)
 if not ok:fails+=1
func observe(n:Node):
 if n.name!="EclipseOfAsh":return
 g=n as Node3D
 g.boot_progress.connect(func(p:float,s:String):stages.append([p,s,Engine.get_process_frames()]))
func ref_vertex(v:Vector3,n:Vector3,u:float,w:float):
 reference.surface_set_normal(n);reference.surface_set_uv(Vector2(u,w));reference.surface_add_vertex(v)
func old_writer(armed:bool):
 reference.clear_surfaces();reference.surface_begin(Mesh.PRIMITIVE_TRIANGLES,m.live_rein_material)
 endpoints.clear();expected_segments=0
 var up:Vector3=m.horse.global_basis.y.normalized();var right:Vector3=m.horse.global_basis.x.normalized()
 for i in range(2):
  var side:String="L" if i==0 else "R";var sign_value:float=1. if i==0 else -1.
  var start:Vector3=m.hsk.global_transform*m.hsk.get_bone_global_pose(m.rein_head_bone)*m.rein_bit_local[i]
  var resting:bool=armed and (side==m.weapon_hand or (m.weapon_kind=="bow" and m.action_name=="ranged"))
  var end:Vector3=m._saddle_point(Vector3(sign_value*.0032,-.0105,.0415)) if resting else m._bone_world("Middle1."+side)
  if not end.is_finite():continue
  endpoints.append(end)
  var points:Array[Vector3]=[]
  for k in range(9):
   var f:float=float(k)/8.;points.append(start.lerp(end,f)+(right*-sign_value*.055-up*.035)*sin(f*PI))
  for k in range(8):
   var a:Vector3=points[k];var b:Vector3=points[k+1]
   var axis:Vector3=(b-a).normalized();var width:Vector3=axis.cross(up).normalized()
   if width.length_squared()<.01:width=right
   var normal:Vector3=width.cross(axis).normalized();var w:Vector3=width*.010;var h:Vector3=normal*.003
   var offsets:Array[Vector3]=[w+h,-w+h,-w-h,w-h]
   for face in range(4):
    var next:int=(face+1)%4;var n:Vector3=(offsets[face]+offsets[next]).normalized()
    ref_vertex(a+offsets[face],n,float(k)/8.,0.)
    ref_vertex(b+offsets[face],n,float(k+1)/8.,0.)
    ref_vertex(b+offsets[next],n,float(k+1)/8.,1.)
    ref_vertex(a+offsets[face],n,float(k)/8.,0.)
    ref_vertex(b+offsets[next],n,float(k+1)/8.,1.)
    ref_vertex(a+offsets[next],n,float(k)/8.,1.)
   expected_segments+=1
 reference.surface_end()
func compare(armed:bool)->bool:
 old_writer(armed);m._update_live_reins(armed)
 var ok:bool=m.rein_hand_endpoints==endpoints and m.rein_rendered_segments==expected_segments and expected_segments==16 and m.live_rein_mesh is ArrayMesh
 if not real_gl:return ok
 var orig:Array=reference.surface_get_arrays(0);var got:Array=m.live_rein_mesh.surface_get_arrays(0)
 if orig.size()!=Mesh.ARRAY_MAX or got.size()!=Mesh.ARRAY_MAX:return false
 var v0:PackedVector3Array=orig[Mesh.ARRAY_VERTEX];var v1:PackedVector3Array=got[Mesh.ARRAY_VERTEX];var n0:PackedVector3Array=orig[Mesh.ARRAY_NORMAL];var n1:PackedVector3Array=got[Mesh.ARRAY_NORMAL];var u0:PackedVector2Array=orig[Mesh.ARRAY_TEX_UV];var u1:PackedVector2Array=got[Mesh.ARRAY_TEX_UV]
 if v0.size()!=384 or v1.size()!=384 or n0.size()!=384 or n1.size()!=384 or u0.size()!=384 or u1.size()!=384:return false
 for i in v0.size():
  maximum_pos=maxf(maximum_pos,v0[i].distance_to(v1[i]));maximum_normal=maxf(maximum_normal,n0[i].distance_to(n1[i]));maximum_uv=maxf(maximum_uv,u0[i].distance_to(u1[i]));exact_comparisons+=1
 return ok and maximum_pos<.00001 and maximum_normal<.002 and maximum_uv<.0001 and m.live_rein_mesh.surface_get_material(0)==m.live_rein_material
func capture(tag:String):
 RenderingServer.render_loop_enabled=true
 for i in 3:await process_frame;await RenderingServer.frame_post_draw
 var d:=Vector2i(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
 draw_counts[tag]=d;print("STAGE159_RENDER ",tag," ",d.x," ",d.y)
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func bench(old:bool,armed:bool)->int:
 var t:=Time.get_ticks_usec()
 for i in 160:
  if old:old_writer(armed)
  else:m._update_live_reins(armed)
 return Time.get_ticks_usec()-t
func run():
 root.size=Vector2i(960,540);real_gl=not OS.get_environment("NPC_CAPTURE_DIR").is_empty()
 if real_gl:RenderingServer.render_loop_enabled=false
 node_added.connect(observe)
 var boot:Control=load("res://boot.tscn").instantiate();root.add_child(boot);current_scene=boot
 var deadline:=Time.get_ticks_msec()+180000
 while is_instance_valid(boot) and Time.get_ticks_msec()<deadline:await process_frame
 if not is_instance_valid(g) or not g.boot_initialized or current_scene!=g:check(false,"Actual staged boot reaches menu");quit(1);return
 check(g.mode=="menu" and stages.size()==15,"Real production loading adds seven responsive prewarm stages")
 var monotonic:=true;var last:float=-1.;var last_frame:int=-1
 for stage in stages:
  monotonic=monotonic and stage[0]>last and stage[2]>last_frame;last=stage[0];last_frame=stage[2]
 check(monotonic and last==100.,"Original progress advances across actual process-frame boundaries")
 var cached:bool=g.simple_exploration_warm_cache.size()==7
 for path in g.SIMPLE_EXPLORATION_WARM_PATHS:cached=cached and is_instance_valid(g.simple_exploration_warm_cache.get(path)) and ResourceLoader.has_cached(path)
 check(cached and not is_instance_valid(g.ashwood_witness) and not is_instance_valid(g.moonwake) and not is_instance_valid(g.woodland_floor),"All seven original resources held, no premature actor or collision in menu")
 g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(20)
 check(g.campaign.chill and g.campaign.story.simple_knight and g.hero.visible,"Actual single Knight Chill starts normally")
 check(is_instance_valid(g.ashwood_witness) and g.ashwood_witness.active and g.ashwood_witness.route_verified and is_instance_valid(g.woodland_floor) and is_instance_valid(g.moonwake) and g.moonwake._wet_transform(g.moonwake.body.global_transform) and g.moonwake.last_shore.is_finite() and g.moonwake.body.collision_layer==(1 if g.moonwake.art.visible else 0),"Original witness route, physical boat berth and woodland initialized")
 check(g.simple_exploration_warm_cache.is_empty(),"Cached references released after original lazy initialization")
 check(is_instance_valid(g.sky_waygates) and g.sky_waygates.sites_ready and g.sky_waygates.gates.size()==3,"All three original physically verified waygate pairs exist after warm loading")
 g.action("mount");await frames(12);m=g.mounted_rider
 if not g.riding or not m.active:check(false,"Actual normal mount");quit(1);return
 check(m.live_rein_mesh is ArrayMesh and m.live_reins.mesh==m.live_rein_mesh and not m.fixed_reins.visible,"Actual original leather material and live rein mesh, fixed reins suppressed")
 var initial:Vector3=g.player_body.position;g.ui.joystick.axis=Vector2(0.,-.8);g.ui.joystick.active_pointer=-1
 var same:=true
 for phase in range(8):
  await frames(8)
  same=compare(false) and same
  same=compare(true) and same
 g.ui.joystick.reset();await frames(6)
 check(same and initial.distance_to(g.player_body.position)>1.0,"16 armed/unarmed real mounted poses, same attachments and segments, physical movement")
 if real_gl:print("STAGE159_EXACT ",exact_comparisons," max_pos ",maximum_pos," normal ",maximum_normal," uv ",maximum_uv);check(exact_comparisons==6144 and maximum_pos<.00001 and maximum_normal<.002 and maximum_uv<.0001,"All 6,144 actual rendered vertices, normals, UVs match reference")
 # Chill intentionally refuses damage commands. Test the real mounted guard and action-presentation request, not pretend a Chill attack is allowed.
 g.ui.guard_held=true;await frames(6);var guarded:bool=g.battle.guard;var guard_exact:=compare(true);g.ui.guard_held=false;await frames(4)
 m.request_action("attack");await frames(7);var attacked:bool=m.action_name=="attack";var attack_exact:=compare(true);await frames(45)
 print("STAGE159_ARMED ",guarded," ",guard_exact," ",attacked," ",attack_exact)
 check(guarded and attacked and guard_exact and attack_exact,"Actual mounted guard and attack-presentation pose retain exact reins")
 g.process_mode=Node.PROCESS_MODE_DISABLED
 old_writer(false);m._update_live_reins(false)
 if real_gl:
  var actual:Mesh=m.live_rein_mesh;m.live_reins.mesh=reference;await capture("00_original");m.live_reins.mesh=actual;await capture("01_fast");check(draw_counts["00_original"]==draw_counts["01_fast"],"Exact actual frozen draw and triangle counts")
 var faster:=true
 for armed in [false,true]:
  var old:Array[int]=[];var now:Array[int]=[]
  for rep in 6:
   if rep%2==0:old.append(bench(true,armed));now.append(bench(false,armed))
   else:now.append(bench(false,armed));old.append(bench(true,armed))
  old.sort();now.sort();print("STAGE159_TIME ",armed," old ",old," fast ",now);faster=faster and now[3]<old[3]
 if real_gl:check(faster,"Actual repeated rein submission CPU median lower for both states")
 g.process_mode=Node.PROCESS_MODE_INHERIT
 var fixed:MeshInstance3D=m.fixed_reins;var restore:bool=m.fixed_reins_was_visible
 g.action("mount");await frames(10)
 check(not g.riding and not m.active and is_instance_valid(fixed) and fixed.visible==restore and not is_instance_valid(m.live_reins),"Real dismount restores original fixed reins")
 print("STAGE159_RESULT ",fails)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(fails)
