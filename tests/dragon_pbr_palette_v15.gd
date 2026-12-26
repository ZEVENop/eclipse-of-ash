extends SceneTree
func _initialize():call_deferred("run")
func run():
 var failures:=0
 for path in ["b05_29_frost_wyvern_ice_dragon","b05_30_ember_dragon_fire_dragon","b05_31_black_onyx_dragon"]:
  var a:Node3D=load("res://assets/actors/"+path+".glb").instantiate();root.add_child(a)
  var r:=RigDriver.new().bind(a,"dragon")
  var checked:=0;var nofog:=0;var mats:Dictionary={}
  for mesh in a.find_children("*","MeshInstance3D",true,false):
   for i in range(mesh.mesh.get_surface_count()):
    var m:=mesh.get_active_material(i) as StandardMaterial3D
    if not m:continue
    checked+=1
    if m.disable_fog:nofog+=1
    if not mats.has(m.resource_name):mats[m.resource_name]=[m.metallic,m.roughness,m.disable_fog]
  if checked==0 or checked!=nofog:failures+=1
  print("DRAGON_PBR ",path," actual material surfaces ",checked," localized nofog ",nofog," ",mats)
  a.queue_free();await process_frame
 print("DRAGON_PBR_RESULT ",failures)
 quit(failures)
