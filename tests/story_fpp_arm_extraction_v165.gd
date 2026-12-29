extends SceneTree
# Exact source C112 extraction fingerprints, independent of object IDs.
# Verified from original 4.3 native and Compatibility GL on all playable rigs.
const EXPECTED:Dictionary={
 "fallen_knight_false":"ccb40423871c5acd11a4c9b3589f625ca5c76bd47e699ab89b6010cd842978ff",
 "hero_rigged_false":"51407041523e449c08cc92056f7b690d847a8ffef175f7b7456b2e45360a944c",
 "dwarf_false":"89f6d1ad0eef4265fc5980be28274c78e0ce985750cc983cb82586f238ec9ed7",
 "dwarf_true":"5d2265ea10fdbae2d03254c5d8c1969cea919926d1d2ebf0959c250f19b055b4",
 "mage_false":"03273a3980742675c4feb8554bd0e44cbeffc22454cf0cf476c70efc3ba198ac",
 "mage_true":"c7e865c850fa5e06552a530f67672b04833b62ec4edb7354f44a587170ed494d",
 "elf_false":"2501a6973cfdc0f3be7cb4ca85f7ba07c43554a495aeb3e8688de6cc59dc9253",
 "elf_true":"65206d3950e1231b7928127ff20231d1b2d439187c931386b47b1ba6c131c981",
}
var failed:=0
func check(ok:bool,msg:String):
 print(("FPP165_PASS " if ok else "FPP165_FAIL ")+msg)
 if not ok:failed+=1
func frames(n:int):
 for i in n:await physics_frame
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func _initialize():call_deferred("run")
func signature(parts:Dictionary,actor:Node3D)->String:
 var body:MeshInstance3D=actor.visual.find_child("ForgedHeroBody",true,false)
 if not is_instance_valid(body):body=actor.visual.find_child("Medieval_Body",true,false)
 var keys:Array=parts.keys();keys.sort()
 var data:Array=[]
 for tag in keys:
  var n:MeshInstance3D=parts[tag]
  var surfaces:Array=[]
  for i in n.mesh.get_surface_count():
   var material:Material=n.mesh.surface_get_material(i)
   var orig_idx:int=-1
   for j in body.mesh.get_surface_count():
    if body.get_active_material(j)==material:orig_idx=j;break
   if orig_idx<0:push_error("Unexpected material for "+str(tag));return "invalid-material"
   surfaces.append([var_to_bytes(n.mesh.surface_get_arrays(i)).hex_encode().sha256_text(),orig_idx,n.mesh.surface_get_array_len(i)])
  data.append([tag,surfaces,n.get_meta("segment_length",0.),n.get_meta("wrist_offset",Vector3.ZERO),int(n.cast_shadow)])
 return var_to_bytes(data).hex_encode().sha256_text()
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 var geometry:GDScript=preload("res://combat/weapon_geometry_v22.gd")
 for model in ["fallen_knight","hero_rigged","dwarf","mage","elf"]:
  var kind:String="swordsman" if model in ["fallen_knight","hero_rigged"] else model
  var a:Node3D=load("res://combat/actor.gd").new();root.add_child(a)
  a.configure("res://assets/actors/player_v22/"+model+".glb","hero",100.,Vector3.ZERO,1.)
  await process_frame
  for drink:bool in ([false] if kind=="swordsman" else [false,true]):
   var parts:Dictionary=geometry.arms(a,kind,drink)
   var key:String=model+"_"+str(drink)
   var digest:=signature(parts,a)
   print("FPP165_SIGNATURE ",key," ",digest)
   check(digest==EXPECTED[key],"Exact original C112 mesh arrays, material source indices, segment length, wrist metadata and shadow for "+key)
   for n in parts.values():n.free()
  a.queue_free();await process_frame
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(12);g.ui.request_start(true,false,false,false);g.ui.confirm_class();await frames(20)
 var z:=14.;g._teleport(Vector3(g.realm.path_x(z)+2.1,g.realm.road_y(z)+.08,z));g.camera_yaw=0.;g.smooth_yaw=0.;await frames(15)
 g.action("sheathe");await frames(10);g.action("view");await frames(15)
 check(g.first_person and not g.hero.sword_sheathed and is_instance_valid(g.fpp_melee) and g.fpp_melee.visible and g.view_weapon.visible,"Actual Simple Chill FPP draws connected original armored arms and blade")
 await capture("fpp_ready")
 var pos:Vector3=g.player_body.position
 g.ui.joystick.active_pointer=-1;g.ui.joystick.axis=Vector2(0.,-.65);await frames(70)
 check(g.first_person and g.fpp_melee.visible and g.hero.rig.current_state=="walk" and g.player_body.position.distance_to(pos)>.8 and g.grounded,"Actual physical FPP walk with original arms and blade")
 await capture("fpp_walk")
 g.ui.joystick.reset();await frames(12);g.action("view");await frames(15)
 check(not g.first_person and not g.view_weapon.visible,"Actual return from FPP to third-person view")
 print("FPP165_RESULT ",failed)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failed)
