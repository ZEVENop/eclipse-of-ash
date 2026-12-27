extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("RUG109_PASS " if ok else "RUG109_FAIL ")+msg)
 if not ok:failures+=1
func run():
 var room:Node3D=load("res://world/interiors.gd").new();root.add_child(room);room.build()
 var known={"tavern":[32,"b6a6473e7420892a41ec862485fd521751c66ae3d965076ae3e8c6ddd80c9d18",8.8],"alchemist":[17,"391b112249964516d701f6d80bb912894ebc9e2d079d110360cc023f97ee3ef9",6.1]}
 for key in known:
  var n:Node3D=room.rooms[key];var shapes:Array=[]
  for shape in n.find_children("*","CollisionShape3D",true,false):
   shapes.append([str(shape.position),str(shape.rotation),str(shape.shape.size) if shape.shape is BoxShape3D else str(shape.shape)])
  check(shapes.size()==known[key][0] and JSON.stringify(shapes).sha256_text()==known[key][1],key+" all original collision shapes, dimensions and transforms exact")
  var m:MeshInstance3D=n.find_child("Batched_woven_runner",true,false)
  check(is_instance_valid(m) and m.mesh.get_surface_count()==1 and m.material_override is StandardMaterial3D,key+" actual single-surface runner mesh")
  var a:Array=m.mesh.surface_get_arrays(0);var lo:=Vector3.INF;var hi:=-Vector3.INF;var up:float=1.;var uv_ok:=true
  for v in a[Mesh.ARRAY_VERTEX]:lo=lo.min(v);hi=hi.max(v)
  for v in a[Mesh.ARRAY_NORMAL]:up=minf(up,v.y)
  for uv in a[Mesh.ARRAY_TEX_UV]:
   if uv.x<0. or uv.x>1. or uv.y<0. or uv.y>1.:uv_ok=false
  check(absf((hi.z-lo.z)-known[key][2])<.002 and hi.y<.323 and lo.y>.303 and hi.x-lo.x<2.015 and up>.99 and uv_ok and a[Mesh.ARRAY_INDEX].size()==384,key+" exact footprint, under 23mm relief, 128 triangles and up-facing UVs")
  check(m.material_override.albedo_texture.resource_path.ends_with("tavern_woven_runner_v109.jpg") and m.material_override.metallic==0. and m.material_override.roughness>.94 and m.material_override.metallic_specular<.15,key+" real matte woven unshiny cloth material")
  room.set_active(key);var p:Vector3=room.ROOM_DEFS[key].center+Vector3(0,room.FLOOR_Y,1)
  check(room.legal_position(p) and room.floor_height(p)==room.FLOOR_Y,key+" actual runner area remains walkable at original floor height")
 check(not is_instance_valid(room.rooms["shrine"].find_child("Batched_woven_runner",true,false)) and not is_instance_valid(room.rooms["blacksmith"].find_child("Batched_woven_runner",true,false)),"Unrelated rooms unchanged")
 print("RUG109_RESULT ",failures)
 room.queue_free();await process_frame;quit(failures)
