extends RefCounted
## Ground only the actual house surfaces in Simple daylight. No changes to
## original meshes, sky, day/night trajectory, window emission, lanterns,
## collisions, imported source material, or themed town identity.
var requested:=false
var amount:float=-1.
var central:Array[Dictionary]=[]
var compact:Array[Dictionary]=[]
var compact_materials:Dictionary={}
var compact_ground:Array[Dictionary]=[]

static func tier(m:StandardMaterial3D)->String:
 if not is_instance_valid(m):return ""
 var k:=m.resource_name.to_lower()
 # No windows, ironwork, furniture or character cloth.
 if k.contains("warmglass") or k.contains("glass") or m.emission_enabled:return ""
 if k.contains("masonry") or k.contains("limestone"):return "stone"
 if k.contains("plaster"):return "plaster"
 if k.contains("oak"):return "oak"
 if k.contains("slate") or k.contains("terracotta"):return "roof"
 return ""

static func muted(base:Color,kind:String)->Color:
 # Retain each authored palette/material color and real texture but
 # recover wall/wood highlight detail under full direct daylight.
 var scale:=Color(.66,.72,.81)
 if kind=="stone":scale=Color(.63,.70,.81)
 elif kind=="oak":scale=Color(.70,.77,.87)
 elif kind=="roof":scale=Color(.85,.90,.96)
 elif kind=="paving":scale=Color(.54,.61,.69)
 return Color(base.r*scale.r,base.g*scale.g,base.b*scale.b,base.a)

func setup(r:Node3D,v:Node3D)->void:
 var seen:Dictionary={}
 for key in r.grounded_materials:
  if not str(key).begins_with("house.glb:") and not str(key).begins_with("potion_shop.glb:"):continue
  var m:StandardMaterial3D=r.grounded_materials[key]
  var k:=tier(m)
  if k.is_empty() or seen.has(m):continue
  seen[m]=true
  central.append({"material":m,"original":m.albedo_color,"grade":muted(m.albedo_color,k),"kind":k})
 if not is_instance_valid(v):return
 # The remote district's connected cobblestones also clipped in full
 # sunlight. Its own original shared paving/foundation materials are
 # safe to grade without touching the central galaxy paths or imported
 # materials used elsewhere.
 for key in ["stone","foundation"]:
  if not v.materials.has(key):continue
  var m:StandardMaterial3D=v.materials[key]
  if not is_instance_valid(m) or m.emission_enabled:continue
  compact_ground.append({"material":m,"original":m.albedo_color,"grade":muted(m.albedo_color,"paving" if key=="stone" else "stone")})
 var templates:Dictionary={}
 for entry in v.house_mesh_templates:templates[entry.mesh]=true
 for raw in v.find_children("*","MultiMeshInstance3D",true,false):
  var n:=raw as MultiMeshInstance3D
  if not n.multimesh or not templates.has(n.multimesh.mesh) or n.multimesh.mesh.get_surface_count()!=1:continue
  var old:Material=n.material_override
  var m:StandardMaterial3D=old if old is StandardMaterial3D else n.multimesh.mesh.surface_get_material(0) as StandardMaterial3D
  var k:=tier(m)
  if k.is_empty():continue
  if not compact_materials.has(m):
   var fresh:=m.duplicate() as StandardMaterial3D
   compact_materials[m]={"material":fresh,"original":m.albedo_color,"grade":muted(m.albedo_color,k),"kind":k}
  compact.append({"node":n,"old":old,"original_material":m,"new":compact_materials[m].material})

func set_requested(on:bool,daylight:float)->void:
 requested=on
 refresh(daylight)

func refresh(daylight:float)->void:
 var desired:float=clampf(daylight,0.,1.) if requested else 0.
 if absf(desired)<.005:desired=0.
 elif desired>.995:desired=1.
 if absf(desired-amount)<.004 and not (desired in [0.,1.] and desired!=amount):return
 amount=desired
 for d in central:d.material.albedo_color=d.original.lerp(d.grade,desired)
 for d in compact_ground:d.material.albedo_color=d.original.lerp(d.grade,desired)
 for d in compact_materials.values():d.material.albedo_color=d.original.lerp(d.grade,desired)
 for d in compact:
  if not is_instance_valid(d.node):continue
  var mat:Material=d.new if desired>0. else d.old
  if d.node.material_override!=mat:d.node.material_override=mat
