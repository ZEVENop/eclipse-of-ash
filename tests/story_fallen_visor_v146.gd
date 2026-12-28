extends SceneTree
var g:Node3D
var errors:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("VISOR146_PASS " if ok else "VISOR146_FAIL ")+msg)
 if not ok:errors+=1
func shot(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 for i in 3:await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func tris(m:MeshInstance3D,i:int)->int:return m.mesh.surface_get_array_index_len(i)/3
func inspect(a:Node3D,label:String)->Dictionary:
 var body:MeshInstance3D=a.visual.find_child("ForgedHeroBody",true,false)
 var sk:Skeleton3D=a.visual.find_children("*","Skeleton3D",true,false)[0]
 var head:int=sk.find_bone("Head")
 var bevel:int=-1;var cavity:int=-1;var fragments:int=-1;var original:int=-1
 for i in body.mesh.get_surface_count():
  var key:String=body.get_active_material(i).resource_name
  if key=="Fallen Knight · forged visor relief":bevel=i
  elif key=="Fallen Knight · recessed breathing slots":cavity=i
  elif key=="Fallen Knight · tempered scanned steel":
   if tris(body,i)>3000:original=i
   else:fragments=i
 var present:=bevel>=0 and cavity>=0 and fragments>=0 and original>=0
 check(present and body.mesh.get_surface_count()==12,label+" actual twelve original-plus-refined body surfaces")
 if not present:return {}
 print("VISOR146_TRIANGLES ",label," ",tris(body,original)," ",tris(body,bevel)," ",tris(body,cavity)," ",tris(body,fragments))
 check(tris(body,original)==6331 and tris(body,bevel)==240 and tris(body,cavity)==144 and tris(body,fragments)==1011,label+" actual original shell cuts, fitted bevel, inset cavity and clipped fragments")
 var exact:=true;var nverts:=0
 for i in [bevel,cavity,fragments]:
  var ar:Array=body.mesh.surface_get_arrays(i)
  var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var b:PackedInt32Array=ar[Mesh.ARRAY_BONES];var w:PackedFloat32Array=ar[Mesh.ARRAY_WEIGHTS]
  for k in v.size():
   nverts+=1
   if not v[k].is_finite() or absf(w[k*4]-1.)>.001:exact=false
   var bind:int=b[k*4];var bone:int=body.skin.get_bind_bone(bind)
   if bone<0:bone=sk.find_bone(str(body.skin.get_bind_name(bind)))
   if bone!=head:exact=false
 check(exact and nverts>1000 and sk.get_bone_count()==79,label+" every new imported vertex is actual Head-bound and existing 79-bone rig")
 return {"body":body,"sk":sk,"head":head,"bevel":bevel}
func pos(info:Dictionary)->Vector3:
 var m:MeshInstance3D=info.body;var sk:Skeleton3D=info.sk
 var ar:Array=m.mesh.surface_get_arrays(info.bevel);var verts:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var bones:PackedInt32Array=ar[Mesh.ARRAY_BONES]
 var q:int=bones[0];var bn:int=m.skin.get_bind_bone(q)
 if bn<0:bn=sk.find_bone(str(m.skin.get_bind_name(q)))
 return sk.global_transform*(sk.get_bone_global_pose(bn)*m.skin.get_bind_pose(q)*verts[0])
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(10)
 check(g.hero.visual.scene_file_path.ends_with("hero_rigged.glb") and g.hero.visual.find_child("ForgedHeroBody",true,false).mesh.get_surface_count()==7,"Original legacy Knight unchanged")
 g.ui.request_start(true,false,false,false);g.ui.preview_selected_class("swordsman");await frames(4)
 var selector:Dictionary=inspect(g.ui.class_preview.actor,"Selector")
 g.ui.confirm_class();await frames(18)
 var info:Dictionary=inspect(g.hero,"Chill")
 if info.is_empty():
  print("VISOR146_RESULT ",errors);quit(errors);return
 check(g.hero.weighted_melee.valid and g.hero.foot_plant!=null and g.hero.knight_mantle!=null,"Original melee, foot planting and physical cape retained")
 g.realm.day_night.set_hour(14.);g.realm.day_night.set_cycle_enabled(false)
 var p:=pos(info)
 var bone:Transform3D=info.sk.global_transform*info.sk.get_bone_global_pose(info.head)
 var local:Vector3=bone.affine_inverse()*p
 var start:Vector3=g.player_body.position
 g.ui.joystick.axis=Vector2(0.,-.75);g.ui.joystick.active_pointer=-1;await frames(74)
 g.ui.joystick.reset();await frames(4)
 var walk:float=g.player_body.position.distance_to(start)
 var after:=pos(info)
 var bone2:Transform3D=info.sk.global_transform*info.sk.get_bone_global_pose(info.head)
 var error:float=(bone2.affine_inverse()*after).distance_to(local)
 print("VISOR146_MOTION walk ",walk," world_delta ",after.distance_to(p)," local_error ",error)
 check(walk>.5 and after.distance_to(p)>.5 and error<.00002 and g.player_body.is_on_floor(),"Actual uninterrupted walk, fitted visor follows real bone with exact local offset")
 var h:Node3D=g.hero;var f:Vector3=-h.global_basis.z.normalized();var s:Vector3=h.global_basis.x.normalized()
 var camera:Camera3D=g.camera;var focus:Vector3=h.global_position+Vector3.UP*1.63;var old:Transform3D=camera.global_transform;var old_fov:float=camera.fov
 g.process_mode=Node.PROCESS_MODE_DISABLED
 camera.fov=43.;camera.global_position=focus+f*1.40+Vector3.UP*.03;camera.look_at(focus);await shot("01_actual_front_after_walk")
 camera.global_position=focus+f*.86+s*1.26;camera.look_at(focus);await shot("02_actual_side_after_walk")
 camera.global_transform=old;camera.fov=old_fov;g.process_mode=Node.PROCESS_MODE_INHERIT
 check(g._player_model_path("elf").ends_with("elf.glb"),"Other class source still original")
 print("VISOR146_RESULT ",errors)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(errors)
