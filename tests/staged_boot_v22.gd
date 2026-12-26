extends SceneTree
var failures:=0
var stages:Array=[]
var g:Node3D
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print("BOOT22_"+("PASS " if ok else "FAIL ")+msg)
 if not ok:failures+=1
func observe(n:Node)->void:
 if n.name!="EclipseOfAsh":return
 g=n as Node3D
 g.boot_progress.connect(func(p:float,s:String):stages.append([p,s,Engine.get_process_frames()]))
func run()->void:
 root.size=Vector2i(960,540)
 node_added.connect(observe)
 var boot:Control=load("res://boot.tscn").instantiate();root.add_child(boot);current_scene=boot
 await process_frame
 check(is_instance_valid(boot.loading_layer) and boot.loading_layer.layer>100,"loading overlay sits above scene UI")
 var polls:=0
 var last_phase:=-1
 var capture_dir:=OS.get_environment("BOOT_CAPTURE_DIR")
 var visible_progress:=0
 while is_instance_valid(boot) and polls<900:
  if is_instance_valid(boot.bar) and boot.bar.value>0:
   visible_progress+=1
   var phase:=int(boot.bar.value)
   if not capture_dir.is_empty() and DisplayServer.get_name()!="headless" and phase>=10 and phase!=last_phase:
    last_phase=phase
    await RenderingServer.frame_post_draw
    var img:Image=root.get_texture().get_image()
    if is_instance_valid(img) and not img.is_empty():img.save_png(capture_dir.path_join("boot_%03d.png"%phase))
  await process_frame
  polls+=1
 check(is_instance_valid(g) and g.boot_initialized and current_scene==g,"actual production boot reaches interactive kingdom")
 check(stages.size()>=7,"multiple explicit build stages "+str(stages))
 var prior:float=-1
 var frame:int=-1
 var monotonic:=true
 for s in stages:
  if s[0]<=prior or s[2]<=frame:monotonic=false
  prior=s[0];frame=s[2]
 check(monotonic and is_equal_approx(prior,100.) and visible_progress>=6,"loading advances monotonically across actual process-frame boundaries")
 if is_instance_valid(g):
  check(g.process_mode==Node.PROCESS_MODE_INHERIT and is_instance_valid(g.battle) and is_instance_valid(g.ui),"all systems enabled after loading")
  check(g.mode=="menu" and not g.creator_build,"normal Player menu")
  for i in 4:await physics_frame
  check(is_instance_valid(g.sky_waygates) and g.sky_waygates.sites_ready and g.sky_waygates.gates.size()==3,"real ground waygates initialize after staged physics")
  g.start_game(false,false);await process_frame
  check(g.mode=="play" and is_instance_valid(g.hero) and g.hero.visible,"normal new game works after staged boot")
  g.queue_free();await process_frame
 print("BOOT22_RESULT ",failures)
 quit(failures)
