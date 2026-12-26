extends Node3D
## Terrain-fitted, textured masonry supports for the original main-road
## Thornwick buildings. Footprint/door layout and old colliders stay intact.
## Geometry is sector batched, only the visible skirts/entry support collide.
const TRAVERSAL = preload("res://world/traversal_surfaces_v19.gd")
const HOUSE_OUTLINE := [
 Vector2(-2.34,-1.88),Vector2(-.675,-1.88),Vector2(-.675,-2.435),
 Vector2(.675,-2.435),Vector2(.675,-1.88),Vector2(2.34,-1.88),
 Vector2(2.34,1.88),Vector2(-2.34,1.88)]
const SHOP_OUTLINE := [Vector2(-2.175,-1.6),Vector2(2.175,-1.6),Vector2(2.175,1.6),Vector2(-2.175,1.6)]
var realm:Node3D
var records:Array[Dictionary]=[]
var batches:Array[MeshInstance3D]=[]
var tools:Dictionary={}
var stone:StandardMaterial3D
var cobble:StandardMaterial3D
var actual_triangles:int=0
var shop_ramp:Dictionary={}

func _material(id:String,tint:Color)->StandardMaterial3D:
 var m:=StandardMaterial3D.new()
 m.resource_name="Thornwick anchored "+id
 m.albedo_texture=load("res://assets/pbr/"+id+"_diff.jpg")
 m.normal_texture=load("res://assets/pbr/"+id+"_nor_gl.jpg")
 m.roughness_texture=load("res://assets/pbr/"+id+"_rough.jpg")
 m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
 m.albedo_color=tint;m.roughness=.94;m.metallic=0.;m.metallic_specular=.20
 m.normal_scale=.32;m.normal_enabled=realm.quality!="low" and not realm.mobile_scene
 m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 # Same licensed CC0 source as existing village wall and cobble. Retain
 # exact authored UV repeat on this mesh rather than world triplanar cost.
 m.set_meta("poly_haven_cc0",id)
 realm.surface_amendments["central_footing_"+id]=m
 return m

func _sector(h:Node3D)->Vector2i:
 return Vector2i(floori((h.position.x+14.)/28.),floori((h.position.z+14.)/28.))

func _builder(sector:Vector2i,m:StandardMaterial3D)->Dictionary:
 var key:String="%s:%s"%[sector,m.resource_name]
 if not tools.has(key):
  var org:=Vector3(sector.x*28.,0.,sector.y*28.)
  var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES);st.set_material(m)
  tools[key]={"tool":st,"origin":org,"sector":sector,"material":m}
 return tools[key]

# Vertices in actual world positions, clockwise winding for Godot, outward
# normals. Matching triangle arrays are used for the solid sides.
func _tri(builder:Dictionary,body:Node3D,faces:PackedVector3Array,ps:Array[Vector3],uvs:Array[Vector2],normal:Vector3)->void:
 if (ps[1]-ps[0]).cross(ps[2]-ps[0]).length_squared()<.000000001:return
 var order:=[0,1,2]
 if (ps[1]-ps[0]).cross(ps[2]-ps[0]).dot(normal)>0.:order=[0,2,1]
 var st:SurfaceTool=builder.tool
 for i in order:
  st.set_normal(normal);st.set_uv(uvs[i]);st.add_vertex(to_local(ps[i])-Vector3(builder.origin))
  if is_instance_valid(body):faces.append(body.to_local(ps[i]))
 actual_triangles+=1

func _quad(builder:Dictionary,body:Node3D,faces:PackedVector3Array,a:Vector3,b:Vector3,c:Vector3,d:Vector3,uv:Array[Vector2],normal:Vector3)->void:
 _tri(builder,body,faces,[a,b,c],[uv[0],uv[1],uv[2]],normal)
 _tri(builder,body,faces,[a,c,d],[uv[0],uv[2],uv[3]],normal)

func _ground(p:Vector3)->float:return realm.height_at(p.x,p.z)

func _foundation_body(h:Node3D,name:String)->StaticBody3D:
 var b:=StaticBody3D.new();b.name=name;b.collision_layer=3;b.collision_mask=0
 h.add_child(b);return b

func _wall_shape(body:StaticBody3D,faces:PackedVector3Array)->void:
 if faces.is_empty():body.queue_free();return
 var cs:=CollisionShape3D.new();var shape:=ConcavePolygonShape3D.new()
 shape.backface_collision=true;shape.set_faces(faces);cs.shape=shape;body.add_child(cs)
 body.set_meta("central_footing",true)

func _footing(h:Node3D,outline:Array,kind:String)->void:
 var sector:Vector2i=_sector(h);var builder:Dictionary=_builder(sector,stone)
 var body:StaticBody3D=_foundation_body(h,"TerrainAnchoredMasonryFooting")
 var faces:=PackedVector3Array();var sample_positions:=PackedVector3Array();var sample_bottoms:=PackedVector3Array();var max_gap:=0.;var max_spacing:=0.
 # Existing wall base is y=0. A slight top overlap hides the seam, and
 # 16 cm of burial below actual sampled terrain avoids floating geometry.
 for i in range(outline.size()):
  var a:Vector2=outline[i];var b:Vector2=outline[(i+1)%outline.size()]
  var start:=h.to_global(Vector3(a.x,.012,a.y));var end:=h.to_global(Vector3(b.x,.012,b.y))
  var pieces:int=maxi(1,ceili(start.distance_to(end)/.26))
  var outward:Vector3=Vector3(end.z-start.z,0.,-(end.x-start.x)).normalized()
  var old_top:Vector3;var old_bottom:Vector3
  for k in range(pieces+1):
   var t:float=float(k)/pieces;var local:Vector2=a.lerp(b,t)
   var top:Vector3=h.to_global(Vector3(local.x,.012,local.y))
   var ground:=_ground(top);var low:float=minf(top.y-.025,ground-.16)
   var bottom:=Vector3(top.x,low,top.z)
   max_gap=maxf(max_gap,top.y-ground);sample_positions.append(top);sample_bottoms.append(bottom)
   if k>0:
    max_spacing=maxf(max_spacing,top.distance_to(old_top))
    var u0:float=(float(k-1)/pieces)*start.distance_to(end)*.67
    var u1:float=t*start.distance_to(end)*.67
    var uv:Array[Vector2]=[Vector2(u0,0),Vector2(u1,0),Vector2(u1,(top.y-bottom.y)*.67),Vector2(u0,(old_top.y-old_bottom.y)*.67)]
    _quad(builder,body,faces,old_top,top,bottom,old_bottom,uv,outward)
   old_top=top;old_bottom=bottom
 _wall_shape(body,faces)
 records.append({"node":h,"kind":kind,"body":body,"tops":sample_positions,"bottoms":sample_bottoms,"max_gap":max_gap,"max_spacing":max_spacing,"faces":faces.size()/3})

func _shop_access(h:Node3D)->void:
 # The original shop front platform is ~1.14m higher than the pavement.
 # A visibly sloped cobble approach reaches the actual original counter,
 # not an invisible ramp or relocation. Left of the original alchemist
 # (local x = +.3), preserving the NPC and village road.
 var sector:Vector2i=_sector(h);var top_builder:Dictionary=_builder(sector,cobble);var wall_builder:Dictionary=_builder(sector,stone)
 var body:=StaticBody3D.new();body.name="HerbalistStoneApproach";h.add_child(body)
 var faces:=PackedVector3Array()
 var left:float=-1.325;var right:float=-.075;var front:float=-3.65;var back:float=-1.6
 var rows:int=14
 var heights:=PackedVector3Array()
 var old_a:Vector3;var old_b:Vector3;var old_al:Vector3;var old_bl:Vector3
 var max_slope:=0.
 var first_a:=h.to_global(Vector3(left,0.,front));var first_b:=h.to_global(Vector3(right,0.,front))
 first_a.y=_ground(first_a)+.018;first_b.y=_ground(first_b)+.018
 var last_a:=h.to_global(Vector3(left,.18,back));var last_b:=h.to_global(Vector3(right,.18,back))
 for k in range(rows+1):
  var t:float=float(k)/rows
  var a:Vector3=first_a.lerp(last_a,t);var b:Vector3=first_b.lerp(last_b,t)
  var al:=Vector3(a.x,minf(a.y-.025,_ground(a)-.12),a.z)
  var bl:=Vector3(b.x,minf(b.y-.025,_ground(b)-.12),b.z)
  heights.append(a.lerp(b,.5))
  if k>0:
   max_slope=maxf(max_slope,absf(a.y-old_a.y)/maxf(.001,Vector2(a.x-old_a.x,a.z-old_a.z).length()))
   var uv:Array[Vector2]=[Vector2(0,float(k-1)*.20),Vector2(1.,float(k-1)*.20),Vector2(1.,float(k)*.20),Vector2(0,float(k)*.20)]
   var normal:Vector3=Vector3.UP
   # Actual slope normal, not a flat collision slab.
   var cross:Vector3=(old_b-old_a).cross(a-old_a).normalized()
   if cross.y<0.:cross=-cross
   if cross.y>.1:normal=cross
   _quad(top_builder,body,faces,old_a,old_b,b,a,uv,normal)
   var left_out:Vector3=(a-b).normalized();left_out.y=0.;left_out=left_out.normalized()
   var right_out:Vector3=-left_out
   var ul:Array[Vector2]=[Vector2(float(k-1)*.15,0.),Vector2(float(k)*.15,0.),Vector2(float(k)*.15,(a.y-al.y)*.67),Vector2(float(k-1)*.15,(old_a.y-old_al.y)*.67)]
   var ur:Array[Vector2]=[Vector2(float(k-1)*.15,0.),Vector2(float(k)*.15,0.),Vector2(float(k)*.15,(b.y-bl.y)*.67),Vector2(float(k-1)*.15,(old_b.y-old_bl.y)*.67)]
   _quad(wall_builder,body,faces,old_a,a,al,old_al,ul,left_out)
   _quad(wall_builder,body,faces,old_b,b,bl,old_bl,ur,right_out)
  old_a=a;old_b=b;old_al=al;old_bl=bl
 # Add only the physical top of the ACTUAL original cobble slab, whose
 # displayed surface already lies at local y=.18. Counter and pillars
 # retain all original colliders and positions. No new rendered floor.
 var floor:StaticBody3D=StaticBody3D.new();floor.name="OriginalHerbalistCobbleSupport";h.add_child(floor)
 TRAVERSAL.tag(floor,"central_shop_floor")
 var cs:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=Vector3(4.35,.18,3.2);cs.shape=sh;cs.position=Vector3(0.,.09,0.);floor.add_child(cs)
 TRAVERSAL.set_faces_shape(body,faces,"central_shop_approach")
 shop_ramp={"body":body,"floor":floor,"samples":heights,"max_slope":max_slope,"node":h,"start":heights[0],"end":heights[-1],"faces":faces.size()/3}

func build(r:Node3D)->void:
 realm=r;name="CentralVillageGroundedFootings"
 stone=_material("castle_brick_01",Color(.65,.63,.57))
 cobble=_material("cobblestone_floor_04",Color(.69,.68,.62))
 # Only the 12 original central buildings, not royal/streamed houses.
 for h:Node3D in realm.scenery:
  if not is_instance_valid(h):continue
  var file:String=str(h.get_meta("static_asset_path","")).get_file()
  if file=="house.glb":_footing(h,HOUSE_OUTLINE,"house")
  elif file=="potion_shop.glb":_footing(h,SHOP_OUTLINE,"shop");_shop_access(h)
 for item in tools.values():
  var st:SurfaceTool=item.tool;st.index();st.generate_tangents()
  var node:=MeshInstance3D.new();node.name="GroundedMasonrySector_%s"%str(item.sector);node.mesh=st.commit()
  node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  add_child(node);node.position=item.origin;batches.append(node)
 tools.clear()
 print("CL_FOOTINGS_BUILT buildings=",records.size()," sectors=",batches.size()," triangles=",actual_triangles," shop_slope=",shop_ramp.get("max_slope",-1.))

func update_visibility(p:Vector3,draw:float)->void:
 for n in batches:
  n.visible=absf(n.position.z-p.z)<draw+16. and absf(n.position.x-p.x)<draw+42.

# The legacy random central grove put one broad fern over the new real
# walking approach. Keep the authored plant/scale/rotation, move only the
# physically overlapping decorative root to the adjacent planting strip.
var relocated_decor:Array[Dictionary]=[]

func clear_approach_decor()->void:
 if shop_ramp.is_empty():return
 var shop:Node3D=shop_ramp.node
 for n:Node3D in realm.scenery:
  if not is_instance_valid(n) or str(n.get_meta("static_asset_path","")).get_file()!="foliage.glb":continue
  var local:Vector3=shop.to_local(n.global_position)
  if local.x< -3. or local.x>2. or local.z< -5. or local.z> -1.:continue
  var lo:=Vector2(local.x,local.z);var hi:=lo
  for mi:MeshInstance3D in n.find_children("*","MeshInstance3D",true,false):
   var box:=mi.get_aabb()
   for x in [box.position.x,box.end.x]:
    for z in [box.position.z,box.end.z]:
     var q:Vector3=shop.to_local(mi.to_global(Vector3(x,box.position.y,z)))
     lo=Vector2(minf(lo.x,q.x),minf(lo.y,q.z));hi=Vector2(maxf(hi.x,q.x),maxf(hi.y,q.z))
  if hi.x<=-1.325 or lo.x>=-.075 or hi.y<=-3.65 or lo.y>=-1.6:continue
  var original:=n.global_position
  # Keep it on the same side of the road and off the original NPC.
  var destination:Vector3=shop.to_global(Vector3(maxf(2.5,local.x+(.25-lo.x)),0.,local.z))
  destination.y=_ground(destination)
  n.global_position=destination
  relocated_decor.append({"node":n,"original":original,"destination":destination,"original_scale":n.scale})
 print("CL_APPROACH_DECOR relocated=",relocated_decor.size())
