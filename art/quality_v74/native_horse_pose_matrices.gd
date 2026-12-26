extends SceneTree
func _initialize():call_deferred("run")
func serialize(t:Transform3D)->Array:
 return [[t.basis.x.x,t.basis.y.x,t.basis.z.x,t.origin.x],[t.basis.x.y,t.basis.y.y,t.basis.z.y,t.origin.y],[t.basis.x.z,t.basis.y.z,t.basis.z.z,t.origin.z],[0.,0.,0.,1.]]
func run():
 var original:Node=load("res://assets/actors/horse_rigged.glb").instantiate()
 root.add_child(original);await process_frame
 var src:MeshInstance3D=original.find_child("Horse",true,false)
 var sk:Skeleton3D=original.find_children("*","Skeleton3D",true,false)[0]
 var dr:=RigDriver.new().bind(original,"horse")
 var names:Array=[];var rest:Array=[];var ids:Array=[]
 for i in src.skin.get_bind_count():
  var j:=sk.find_bone(src.skin.get_bind_name(i))
  if j<0:j=src.skin.get_bind_bone(i)
  names.append(str(sk.get_bone_name(j)));ids.append(j)
  rest.append(serialize(sk.global_transform*sk.get_bone_global_rest(j)*src.skin.get_bind_pose(i)))
 var states:Dictionary={}
 for mode:String in ["idle","walk","run","jump"]:
  var c:=dr.animation_for(mode);dr.player.play(c)
  var a:=dr.player.get_animation(c);var poses:Array=[]
  for i in 13:
   dr.player.seek(a.length*float(i)/13.,true);sk.force_update_all_bone_transforms()
   var frame:Array=[]
   for k in ids.size():
    frame.append(serialize(sk.global_transform*sk.get_bone_global_pose(ids[k])*src.skin.get_bind_pose(k)))
   poses.append(frame)
  states[mode]=poses
 var file:=FileAccess.open(OS.get_environment("BH_POSE_OUT"),FileAccess.WRITE);file.store_string(JSON.stringify({"names":names,"rest":rest,"states":states}))
 original.queue_free();await process_frame;quit()
