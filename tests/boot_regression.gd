extends SceneTree
func _initialize():call_deferred("run")
func run():
 var b=load("res://boot.tscn").instantiate()
 root.add_child(b);current_scene=b
 await process_frame
 var painted:bool=b.heading.text=="ECLIPSE BLADE" and b.bar.visible
 var deadline:=Time.get_ticks_msec()+180000
 while Time.get_ticks_msec()<deadline:
  if not is_instance_valid(b):break
  await process_frame
 var g=current_scene
 var ready:bool=not is_instance_valid(b) and is_instance_valid(g) and g.has_method("start_game") and g.mode=="menu"
 print("BOOT "+("PASS" if painted and ready else "FAIL")+" painted="+str(painted)+" menu="+str(ready))
 quit(0 if painted and ready else 1)
