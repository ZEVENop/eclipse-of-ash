extends SceneTree
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print(("FACADE_PASS " if ok else "FACADE_FAIL ")+label)
 if not ok:failures+=1
func front_hits(c:Node3D,sites:Array[Vector2])->Dictionary:
 var best:Dictionary={}
 for m:MeshInstance3D in c.find_children("*","MeshInstance3D",true,false):
  if not m.mesh:continue
  var faces:=m.mesh.get_faces()
  var tr:=c.global_transform.affine_inverse()*m.global_transform
  for i in range(0,faces.size(),3):
   var a:=tr*faces[i];var b:=tr*faces[i+1];var d:=tr*faces[i+2]
   if maxf(a.z,maxf(b.z,d.z))<6.6:continue
   for site in sites:
    if site.x<minf(a.x,minf(b.x,d.x)) or site.x>maxf(a.x,maxf(b.x,d.x)) or site.y<minf(a.y,minf(b.y,d.y)) or site.y>maxf(a.y,maxf(b.y,d.y)):continue
    var hit=Geometry3D.ray_intersects_triangle(Vector3(site.x,site.y,12),Vector3.FORWARD,a,b,d)
    if hit is Vector3 and (not best.has(site) or float(best[site].z)<hit.z):
     best[site]={"z":hit.z,"name":str(m.name),"glass":str(m.name).to_lower().contains("glass")}
 return best
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await process_frame;g.start_game(false,false);g.set_physics_process(false)
 var castles:Array[Node3D]=[g.realm.keep_node]
 for f in g.realm.retro_world.floaters:
  var c:Node3D=f.node.find_child("cathedral",true,false)
  if is_instance_valid(c):castles.append(c)
 check(castles.size()==4,"Ground and three real sky cathedral assets present")
 var sites:Array[Vector2]=[]
 for x in [-5.4,-3.4,3.4,5.4]:
  for ox in [-.30,.30]:
   sites.append(Vector2(x+ox,6.4));sites.append(Vector2(x+ox,7.8))
 for q in [Vector2(.7,10.64),Vector2(-.65,10.65),Vector2(.45,9.85),Vector2(-.44,9.84),Vector2(1.5,10.8),Vector2(-1.5,10.8)]:sites.append(q)
 sites.append(Vector2(0,2.0))
 for c in castles:
  var hits:=front_hits(c,sites);var window_count:=0;var rose_count:=0
  for i in sites.size()-1:
   var h:Dictionary=hits.get(sites[i],{})
   if h.get("glass",false) and float(h.z)>7.06:
    if i<16:window_count+=1
    else:rose_count+=1
  check(window_count>=12 and rose_count>=3,"Original panes are visibly frontmost through true geometry on "+str(c.name)+" lancet="+str(window_count)+" rose="+str(rose_count))
  check(not hits.has(Vector2(0,2.0)),"Actual open front entrance remains unobstructed")
  var styles:=0
  for m:MeshInstance3D in c.find_children("*Glass","MeshInstance3D",true,false):
   var mat:=m.get_active_material(0) as StandardMaterial3D
   if mat and mat.emission_enabled and mat.albedo_texture and mat.albedo_texture.resource_path.ends_with("gothic_leaded_glass_v22.png"):styles+=1
  check(styles==4,"Four restored leaded glass materials with visible emissive pigment")
 print("FACADE_RESULT ",failures)
 quit(failures)
