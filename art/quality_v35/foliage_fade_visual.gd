extends SceneTree
const Forest=preload("res://world/forest_art_v31.gd")
func _initialize():call_deferred("run")
func frames(n:int)->void:
 for i in range(n):await process_frame
func snap(n:String)->int:
 await frames(2);await RenderingServer.frame_post_draw
 var img:=root.get_texture().get_image();img.save_png(OS.get_environment("FOLIAGE_VIS_OUT")+"/"+n+".png")
 var count:=0
 for y in range(64,img.get_height()-64):
  for x in range(64,img.get_width()-64):
   var c:=img.get_pixel(x,y)
   if c.g>.10 and c.g>c.r*1.1 and c.g>c.b*1.1:count+=1
 print("FOLIAGE35_VIS ",n," green_pixels=",count)
 return count
func run()->void:
 root.size=Vector2i(640,360)
 var stage:=Node3D.new();root.add_child(stage)
 var world:=WorldEnvironment.new();stage.add_child(world);world.environment=Environment.new()
 world.environment.background_mode=Environment.BG_COLOR;world.environment.background_color=Color(.025,.025,.025)
 world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;world.environment.ambient_light_color=Color(.9,.9,.9);world.environment.ambient_light_energy=1.
 var cam:=Camera3D.new();stage.add_child(cam);cam.fov=55.;cam.make_current()
 var quad:=MeshInstance3D.new();var mesh:=QuadMesh.new();mesh.size=Vector2(1.2,1.2);quad.mesh=mesh;stage.add_child(quad)
 var fade:=Forest.foliage_material()
 var solid:=fade.duplicate() as StandardMaterial3D;solid.distance_fade_mode=BaseMaterial3D.DISTANCE_FADE_DISABLED
 # Set the same angular extent at near and far, only distance changes.
 quad.material_override=solid;quad.position=Vector3(0.,0.,-.80);quad.scale=Vector3.ONE*.80
 var before:=await snap("near_before")
 quad.material_override=fade
 var after:=await snap("near_after")
 quad.position.z=-2.;quad.scale=Vector3.ONE*2.
 var transition:=await snap("transition")
 quad.position.z=-5.;quad.scale=Vector3.ONE*5.
 var far_after:=await snap("far_after")
 quad.material_override=solid
 var far_before:=await snap("far_before")
 var okay:=before>100 and after<before*.10 and transition>after and transition<far_after and absf(float(far_after-far_before))<maxf(30,float(far_before)*.02)
 print("FOLIAGE35_RESULT ",0 if okay else 1," near=",before,"->",after," transition=",transition," far=",far_before,"->",far_after)
 quit(0 if okay else 1)
