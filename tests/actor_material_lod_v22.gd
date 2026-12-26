extends SceneTree
const Driver=preload("res://combat/rig_driver.gd")
var failed:=0
func check(ok:bool,msg:String):
 print(("ACTOR_LOD22_PASS " if ok else "ACTOR_LOD22_FAIL ")+msg)
 if not ok:failed+=1
func _initialize():call_deferred("run")
func collect(a:Node3D)->Array:
 var out:Array=[]
 for n in a.find_children("*","MeshInstance3D",true,false):
  var mesh:=n as MeshInstance3D
  if mesh.mesh==null:continue
  for i in mesh.mesh.get_surface_count():
   var mat:=mesh.get_active_material(i) as StandardMaterial3D
   if mat:out.append({"mesh":mesh,"surface":i,"mat":mat})
 return out
func run():
 var p:PackedScene=load("res://assets/actors/b04_19_shadow_dire_wolf.glb")
 var a:Node3D=p.instantiate();var b:Node3D=p.instantiate();root.add_child(a);root.add_child(b)
 var r=Driver.new().bind(a,"pedestrian");var r2=Driver.new().bind(b,"pedestrian")
 r.apply_actor_material_lod("high",100);var original:=collect(a)
 check(not original.is_empty(),"Authored monster real material surfaces")
 r.apply_actor_material_lod("medium",21)
 var medium:=collect(a)
 check(medium[0].mat.albedo_texture==original[0].mat.albedo_texture and medium[0].mat.normal_texture==original[0].mat.normal_texture,"Small creature preserves full medium near normal and albedo detail")
 r.apply_actor_material_lod("medium",25);var far:=collect(a)
 var correct:=true
 for i in far.size():
  correct=correct and not far[i].mat.normal_enabled and far[i].mat.albedo_texture==original[i].mat.albedo_texture and far[i].mat.emission_texture==original[i].mat.emission_texture
 check(correct,"Medium distant keeps original albedo/emission and drops normal sampling")
 r.apply_actor_material_lod("medium",20)
 check(collect(a)[0].mat==far[0].mat,"Small monster hysteresis preserves lower tier between 18–22m")
 r.apply_actor_material_lod("medium",15)
 check(collect(a)[0].mat==medium[0].mat,"Small monster returns normal-detailed medium near <18m")
 # A different actual material chosen by an appearance system remains intact.
 var changed:StandardMaterial3D=original[0].mat.duplicate() as StandardMaterial3D;changed.albedo_color=Color(.61,.34,.23)
 original[0].mesh.set_surface_override_material(original[0].surface,changed)
 r.apply_actor_material_lod("medium",26)
 var current:StandardMaterial3D=collect(a)[0].mat
 check(current!=changed and current.albedo_color==changed.albedo_color,"Appearance tint retained by simplified copy")
 r.apply_actor_material_lod("high",100)
 check(collect(a)[0].mat==changed,"High restores latest appearance override")
 check(collect(b)[0].mat!=changed,"Independent actor keeps its original appearance")
 print("ACTOR_LOD22_RESULT ",failed);quit(failed)
