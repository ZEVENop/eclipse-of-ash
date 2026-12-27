extends RefCounted
## Royal cavalry only. Reuse the already legally credited anatomical
## body from the player's mounted horse on the exact original 50-joint
## skeleton. NPCs keep their original rider, saddle, tack, AI and clips.
## Shared close LOD, original cheap body when distant/low mobile.
const PATH := "res://assets/actors/player_v37/knight_warhorse.glb"
const ROOT := "res://assets/actors/royal_cavalry/"
const ORIGINAL := "res://assets/actors/player_v37/knight_warhorse_BH_Horse_horse_rigged_"
const META := "royal_cavalry_art"
const COATS := ["bay","iron","black"]
const REGIONS := ["main","main_dark","main_light","hair","muzzle","hooves"]
static var detail_mesh:Mesh
static var detail_skin:Skin
static var loaded:=false

const SkinBatch=preload("res://world/skinned_surface_batches_v103.gd")

static func _get_detail()->bool:
 if loaded:return is_instance_valid(detail_mesh) and is_instance_valid(detail_skin)
 loaded=true
 var scene:=load(PATH) as PackedScene
 if not scene:return false
 var model:Node3D=scene.instantiate()
 var node:=model.find_child("Horse",true,false) as MeshInstance3D
 if is_instance_valid(node):
  detail_mesh=node.mesh;detail_skin=node.skin
 model.free()
 return is_instance_valid(detail_mesh) and is_instance_valid(detail_skin)

static func _matches(a:Skin,b:Skin)->bool:
 if not a or not b or a.get_bind_count()!=b.get_bind_count():return false
 for i in a.get_bind_count():
  if a.get_bind_name(i)!=b.get_bind_name(i) or a.get_bind_bone(i)!=b.get_bind_bone(i):return false
  if not a.get_bind_pose(i).is_equal_approx(b.get_bind_pose(i)):return false
 return true

static func _coat_materials(mesh:Mesh,coat:String)->Array:
 var result:Array=[]
 for i in mesh.get_surface_count():
  var base:=mesh.surface_get_material(i) as StandardMaterial3D
  if not is_instance_valid(base):result.append(null);continue
  var region:String=str(base.resource_name).trim_prefix("horse_rigged_")
  if not region in REGIONS:result.append(null);continue
  var path:String=ORIGINAL+region+"_Albedo.png" if coat=="black" or region=="hooves" else ROOT+coat+"_"+region+".png"
  if not ResourceLoader.exists(path):result.append(null);continue
  var variant:=base.duplicate() as StandardMaterial3D
  variant.albedo_color=Color.WHITE;variant.albedo_texture=load(path)
  variant.metallic=0.0;variant.roughness=.73 if region=="hair" else (.66 if region=="muzzle" else .64)
  result.append(variant)
 return result

static func _apply(body:MeshInstance3D,mesh:Mesh,materials:Array)->void:
 body.mesh=mesh
 for i in mesh.get_surface_count():body.set_surface_override_material(i,materials[i])

static func prepare(horse:Node3D,index:int)->bool:
 if not is_instance_valid(horse) or not is_instance_valid(horse.visual) or not _get_detail():return false
 var body:=horse.visual.find_child("Horse",true,false) as MeshInstance3D
 if not is_instance_valid(body) or not _matches(body.skin,detail_skin):return false
 var coat:String=COATS[index%COATS.size()]
 var far_mesh:Mesh=body.mesh
 var far_materials:=_coat_materials(far_mesh,coat)
 var near_materials:=_coat_materials(detail_mesh,coat)
 var hsk:Skeleton3D=horse.rig.skeleton
 var saddle:MeshInstance3D=horse.visual.find_child("RiderSaddle",true,false)
 var saddle_bone:int=hsk.find_bone("Torso2")
 var saddle_bind:=Transform3D.IDENTITY;var seat_ok:=false
 if is_instance_valid(saddle) and is_instance_valid(saddle.skin) and saddle_bone>=0:
  for i in saddle.skin.get_bind_count():
   if str(saddle.skin.get_bind_name(i))=="Torso2" or saddle.skin.get_bind_bone(i)==saddle_bone:
    saddle_bind=saddle.skin.get_bind_pose(i);seat_ok=true;break
 var data:Dictionary={"body":body,"far":far_mesh,"near":detail_mesh,"far_materials":far_materials,"near_materials":near_materials,"detail":false,"saddle_bone":saddle_bone,"saddle_bind":saddle_bind,"seat_ok":seat_ok}
 # Only close detail needs the live leather ribbons. Same source bit-end
 # centers and material as the existing player's verified mounted reins.
 var fixed:MeshInstance3D=horse.visual.find_child("RiderReins",true,false)
 var head:int=hsk.find_bone("Head")
 if seat_ok and is_instance_valid(fixed) and fixed.mesh and head>=0:
  var bit:Transform3D=hsk.get_bone_global_rest(head).affine_inverse()*hsk.get_bone_global_rest(saddle_bone)*saddle_bind
  var live:=MeshInstance3D.new();live.name="RoyalCavalryLiveLeatherReins";live.mesh=ImmediateMesh.new();live.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  horse.add_child(live);live.top_level=true;live.global_transform=Transform3D.IDENTITY;live.hide()
  data["fixed_reins"]=fixed;data["live_reins"]=live;data["head"]=head
  data["bits"]=[bit*Vector3(.0034,-.03305,.0379364),bit*Vector3(-.0034,-.03305,.0379364)]
 horse.set_meta(META,data)
 horse.set_meta("royal_coat",coat)
 horse.set_meta("royal_detail",false)
 _apply(body,far_mesh,far_materials)
 var tack:Array[Dictionary]=SkinBatch.prepare(horse.visual,["RiderSaddle","IronChamfron","RiderReins"])
 data["tack_batches"]=tack
 horse.set_meta(META,data)
 return true

static func set_tack_batching(horse:Node3D,enabled:bool)->void:
 if not is_instance_valid(horse) or not horse.has_meta(META):return
 var data:Dictionary=horse.get_meta(META)
 SkinBatch.set_enabled(data.get("tack_batches",[]),enabled)

static func update(horse:Node3D,viewer:Vector3,quality:String)->void:
 if not is_instance_valid(horse) or not horse.has_meta(META):return
 var d:Dictionary=horse.get_meta(META);var body:MeshInstance3D=d.body
 if not is_instance_valid(body):return
 # Hysteresis prevents repeated toggles at one distance. Low mobile
 # always retains the old compact body, even while standing beside it.
 var threshold:float=26.0 if quality=="high" else 16.0
 if d.detail:threshold+=4.0
 var want:bool=quality!="low" and horse.position.distance_squared_to(viewer)<threshold*threshold
 if want==bool(d.detail):return
 _apply(body,d.near if want else d.far,d.near_materials if want else d.far_materials)
 d.detail=want
 horse.set_meta("royal_detail",want)
 if not want and d.has("live_reins"):
  d.live_reins.hide();d.fixed_reins.show()

# Same actual skinned saddle locator used by the player-mounted driver.
# Move only the visual rider, not the authoritative cavalry root/route.
# This removes the original ~15–19cm floating/forward pelvis offset.
static func align_rider(horse:Node3D,rider:Node3D)->void:
 if not is_instance_valid(horse) or not is_instance_valid(rider) or not horse.has_meta(META):return
 var d:Dictionary=horse.get_meta(META)
 if not d.seat_ok or not is_instance_valid(rider.visual):return
 var hsk:Skeleton3D=horse.rig.skeleton
 var rsk:Skeleton3D=rider.rig.skeleton
 if not is_instance_valid(hsk) or not is_instance_valid(rsk):return
 var hip_idx:int=rsk.find_bone("Hips")
 if hip_idx<0:return
 hsk.force_update_all_bone_transforms();rsk.force_update_all_bone_transforms()
 var target:Vector3=hsk.global_transform*hsk.get_bone_global_pose(d.saddle_bone)*d.saddle_bind*Vector3(0,.00075,.0351)+horse.global_basis.y.normalized()*.075
 var hip:Vector3=rsk.global_transform*rsk.get_bone_global_pose(hip_idx).origin
 if not target.is_finite() or not hip.is_finite():return
 if not rider.has_meta("royal_seat_base"):rider.set_meta("royal_seat_base",rider.visual.position)
 var base:Vector3=rider.get_meta("royal_seat_base")
 var local:Vector3=rider.global_basis.inverse()*(target-hip)
 var q:Vector3=rider.visual.position-base+local
 rider.visual.position=base+Vector3(clampf(q.x,-.18,.18),clampf(q.y,-.28,.28),clampf(q.z,-.20,.20))
 rsk.force_update_all_bone_transforms()
 rider.set_meta("royal_seat_error",(rsk.global_transform*rsk.get_bone_global_pose(hip_idx).origin).distance_to(target))

static func _rein_vertex(mesh:ImmediateMesh,p:Vector3,n:Vector3,u:float,v:float)->void:
 mesh.surface_set_normal(n);mesh.surface_set_uv(Vector2(u,v));mesh.surface_add_vertex(p)

# Two small shared-material live ribbons only at the same close visual
# LOD as the anatomical horse. Original static reins remain on low/far.
static func update_reins(horse:Node3D,rider:Node3D,armed:bool)->void:
 if not horse.has_meta(META):return
 var d:Dictionary=horse.get_meta(META)
 if not d.has("live_reins"):return
 var live:MeshInstance3D=d.live_reins;var fixed:MeshInstance3D=d.fixed_reins
 if not d.detail or not is_instance_valid(rider.rig.skeleton):
  live.hide();fixed.show();return
 var hsk:Skeleton3D=horse.rig.skeleton;var rsk:Skeleton3D=rider.rig.skeleton
 var mesh:ImmediateMesh=live.mesh
 var up:Vector3=horse.global_basis.y.normalized();var right:Vector3=horse.global_basis.x.normalized()
 var endpoint_data:Array=[]
 mesh.clear_surfaces();mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,fixed.get_active_material(0))
 for i in range(2):
  var side:String="L" if i==0 else "R"
  var sign_value:float=1. if i==0 else -1.
  var slot:int=rsk.find_bone("Middle1."+side)
  if slot<0:continue
  var start:Vector3=hsk.global_transform*hsk.get_bone_global_pose(d.head)*d.bits[i]
  var end:Vector3=rsk.global_transform*rsk.get_bone_global_pose(slot).origin
  if armed and side=="R":end=hsk.global_transform*hsk.get_bone_global_pose(d.saddle_bone)*d.saddle_bind*Vector3(sign_value*.0032,-.0105,.0415)
  if not start.is_finite() or not end.is_finite():continue
  endpoint_data.append(end)
  var points:Array[Vector3]=[]
  for k in range(7):
   var f:float=float(k)/6.;points.append(start.lerp(end,f)+(right*-sign_value*.045-up*.035)*sin(f*PI))
  for k in range(6):
   var a:Vector3=points[k];var b:Vector3=points[k+1];var axis:Vector3=(b-a).normalized()
   var w:Vector3=axis.cross(up).normalized()
   if w.length_squared()<.01:w=right
   var n:Vector3=w.cross(axis).normalized();w*=.0085;var h:Vector3=n*.0025
   var offsets:Array[Vector3]=[w+h,-w+h,-w-h,w-h]
   for face in range(4):
    var next:int=(face+1)%4;var normal:Vector3=(offsets[face]+offsets[next]).normalized()
    _rein_vertex(mesh,a+offsets[face],normal,float(k)/6.,0.)
    _rein_vertex(mesh,b+offsets[face],normal,float(k+1)/6.,0.)
    _rein_vertex(mesh,b+offsets[next],normal,float(k+1)/6.,1.)
    _rein_vertex(mesh,a+offsets[face],normal,float(k)/6.,0.)
    _rein_vertex(mesh,b+offsets[next],normal,float(k+1)/6.,1.)
    _rein_vertex(mesh,a+offsets[next],normal,float(k)/6.,1.)
 mesh.surface_end()
 horse.set_meta("royal_rein_endpoints",endpoint_data)
 if endpoint_data.size()==2:live.show();fixed.hide()
 else:live.hide();fixed.show()
