extends SceneTree
var fails:=0
func _initialize():call_deferred("run")
func check(ok:bool,label:String)->void:
 print("CROWN66_","PASS" if ok else "FAIL"," ",label)
 if not ok:fails+=1
func run()->void:
 var r:Node3D=load("res://world/realm.gd").new();root.add_child(r);r.build()
 var s:Node3D=r.expanse
 var p:=Vector3(630.636,0.,144.0403);p.y=s.height_at(p.x,p.z)
 s.ensure_at(p);await physics_frame
 var n:Node3D=s.tiles[s._key(p)].node
 var t:MultiMeshInstance3D=n.get_node_or_null("AncientWildernessTrunks")
 var l:MultiMeshInstance3D=n.get_node_or_null("AncientWildernessCanopy")
 if t==null or l==null:print("CROWN66_FAIL actual batches missing");quit(1);return
 var count:int=t.multimesh.instance_count
 var leaf_mat:StandardMaterial3D=l.material_override
 var image:Image=leaf_mat.albedo_texture.get_image()
 if image.is_compressed():image.decompress()
 var coverage:float=0.
 for x in range(image.get_width()):
  for y in range(image.get_height()):
   if image.get_pixel(x,y).a>.37:coverage+=1.
 coverage/=float(image.get_width()*image.get_height())
 check(image.get_size()==Vector2i(512,512) and coverage>.22 and coverage<.33 and leaf_mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,"new native cutout atlas resident same dimensions, bounded measured alpha coverage")
 r.set_quality("medium",true);r.perf_tier=0;s._update_tree_lod(p)
 var detail_count:=0
 for item in s.tiles.values():
  var b:MultiMeshInstance3D=item.node.get_node_or_null("AncientWildernessTrunks")
  if b!=null and b.material_override==s.bark_near:detail_count+=1
 check(t.material_override==s.bark_near and s.bark_near.normal_enabled and s.bark_near.normal_texture==s.bark.normal_texture and detail_count==1,"one exact medium cell uses existing scanned real bark normal")
 r.perf_tier=2;s._update_tree_lod(p)
 check(t.material_override==s.bark and not s.bark.normal_enabled,"adaptive pressure disables detailed bark")
 r.perf_tier=0;r.set_quality("low",true);s._update_tree_lod(p)
 check(t.material_override==s.bark and t.multimesh.instance_count==count,"low returns original material and stable tree count")
 r.set_quality("high",false);s._update_tree_lod(p)
 check(t.material_override==s.bark_near and t.multimesh.instance_count==count,"native high quality restores real bark details without moving roots")
 print("CROWN66_RESULT ",fails," alpha_coverage=",coverage," medium_normal_batches=",detail_count)
 r.queue_free();await process_frame;quit(fails)
