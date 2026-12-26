extends SceneTree
# Offline baker: actual height service including stream and cliff geometry.
func _initialize():call_deferred("run")
func write_height(r:Node3D,region:String,extent:float,n:int):
 var out:=ProjectSettings.globalize_path("res://QA/v10/atlas_bake")
 DirAccess.make_dir_recursive_absolute(out)
 var f:=FileAccess.open(out+"/heights_"+region+".csv",FileAccess.WRITE)
 for j in range(n):
  var line:=PackedStringArray()
  for i in range(n):
   var p:=Vector2(lerpf(-extent,extent,float(i)/(n-1)),lerpf(-extent,extent,float(j)/(n-1)))
   line.append(str(r.height_at(p.x,p.y)))
  f.store_line(",".join(line))
 print("BAKED ",region," ",n," x ",n)
func run():
 var r:Node3D=load("res://world/realm.gd").new()
 root.add_child(r);r.build()
 write_height(r,"realm",4800.0,161)
 write_height(r,"heart",400.0,193)
 r.queue_free();await process_frame;quit()
