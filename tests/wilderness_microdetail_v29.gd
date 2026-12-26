extends SceneTree
class TerrainStub extends Node3D:
 var tree_templates:Array=[]
 func mesh_height(_x:float,_z:float)->float:return 3.0
class RealmStub extends Node3D:
 var terrain_fill:Node3D
 func _ready():terrain_fill=TerrainStub.new();add_child(terrain_fill)
 func water_surface_at(x:float,z:float)->float:
  return 2.0 if absf(x+475.)<1.7 and absf(z+178.)<1.7 else INF
var failures:=0
func _initialize(): call_deferred("run")
func check(v:bool,msg:String)->void:
 print("MICRO29_","PASS" if v else "FAIL"," ",msg)
 if not v:failures+=1
func settle(m:Node3D,p:Vector3)->void:
 for i in 65:m.tick(p)
func signature(m:Node3D,k:Vector2i)->String:
 if not m.cache.has(k):return ""
 var s:=""
 for a in m.cache[k]:
  for t:Transform3D in a:s+=str(t)
 return s.md5_text()
func run()->void:
 var r:=RealmStub.new();root.add_child(r)
 var stream:Node3D=load("res://world/expanse_stream.gd").new();r.add_child(stream);stream.build(r)
 var p:=Vector3(-470,0,-180);p.y=stream.height_at(p.x,p.z)
 stream.ensure_at(p);await physics_frame
 var m:Node3D=stream.microdetail
 settle(m,p)
 var medium:Dictionary=m.stats()
 check(medium.active and medium.cells==49 and medium.pending==0 and medium.instances>350 and medium.instances<=1568,"medium field bounded within 49 cached patches")
 check(m.get_child_count()==3 and m.find_children("*","PhysicsBody3D",true,false).is_empty(),"three actual instanced mesh species without gameplay collisions")
 var count:=0;var okay:=true
 for k in m.cache.keys():
  for a in m.cache[k]:
   for t:Transform3D in a:
    count+=1
    var q:Vector3=t.origin
    if stream._surface_road_info(q.x,q.z).x<10.7 or stream._pad_mask(q.x,q.z) or is_finite(r.water_surface_at(q.x,q.z)) or absf(q.y-stream.height_at(q.x,q.z))>.02:okay=false
 check(okay and count==medium.instances,"all native roots respect exact triangle height, road, settlement and water")
 var old_center:Vector2i=m.center;var sig:=signature(m,old_center);var n:Vector3=p+Vector3(9,0,0);n.y=stream.height_at(n.x,n.z)
 settle(m,n)
 check(m.center!=old_center and signature(m,old_center)==sig and m.stats().cells==49,"walking across patch retains stable overlapping roots")
 var far:Vector3=p+Vector3(90,0,80);far.y=stream.height_at(far.x,far.z);settle(m,far)
 check(not m.cache.has(old_center),"distant old patches released")
 settle(m,p)
 check(signature(m,old_center)==sig,"deterministic roots return after backtracking")
 m.tick(p+Vector3.UP*60)
 check(not m.active and m.stats().instances==0,"airborne player retires ground microdetail")
 settle(m,p);stream.set_quality("low");settle(m,p)
 var low:Dictionary=m.stats()
 check(low.cells==25 and low.instances>0 and low.instances<=400,"low-quality bounded to 25 patches and 400 roots")
 m.tick(Vector3.ZERO)
 check(not m.active and m.stats().instances==0,"central authored world not overwritten")
 print("MICRO29_RESULT ",failures," medium=",medium," low=",low)
 r.queue_free();await process_frame;quit(failures)
