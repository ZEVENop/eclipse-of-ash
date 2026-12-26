extends SceneTree
const Driver=preload("res://combat/rig_driver.gd")
var failed:=0
func check(ok:bool,msg:String):
 print(("ARTLOD22_PASS " if ok else "ARTLOD22_FAIL ")+msg)
 if not ok:failed+=1
func _initialize():call_deferred("run")
func stats(a:Node3D)->Array:
 var nm:=0;var rough:=0;var textures:Array=[]
 for child in a.find_children("*","MeshInstance3D",true,false):
  var mesh:=child as MeshInstance3D
  for i in mesh.mesh.get_surface_count():
   var m:=mesh.get_active_material(i) as StandardMaterial3D
   if m==null:continue
   if m.normal_enabled and is_instance_valid(m.normal_texture):nm+=1
   if is_instance_valid(m.roughness_texture):rough+=1
   textures.append([m.albedo_texture,m.emission_texture])
 return [nm,rough,textures]
func run():
 var scene:PackedScene=load("res://assets/actors/b05_31_black_onyx_dragon.glb")
 var a:Node3D=scene.instantiate();var b:Node3D=scene.instantiate();root.add_child(a);root.add_child(b)
 var r=Driver.new().bind(a,"dragon");var r2=Driver.new().bind(b,"dragon")
 r.apply_actor_material_lod("high",90);var full:=stats(a)
 check(full[0]>0 and full[1]>0,"High always retains full original normal and roughness PBR")
 r.apply_actor_material_lod("medium",33)
 var med:=stats(a)
 check(med[0]==full[0] and med[1]==0 and med[2]==full[2],"Approaching outer threshold retains medium full normals and albedo")
 r.apply_actor_material_lod("medium",38);var far:=stats(a)
 check(far[0]==0 and far[1]==0 and far[2]==full[2],"Far medium removes only normal/roughness texture work")
 for d in [32.,34.,35.,31.,33.]:
  r.apply_actor_material_lod("medium",d)
  check(stats(a)==far,"Correct hysteresis in overlap preserves distant tier: "+str(d))
 r.apply_actor_material_lod("medium",28)
 check(stats(a)==med,"Approaching inner threshold restores full normal-detailed medium")
 r.apply_actor_material_lod("low",6)
 var lite:=stats(a)
 check(lite[0]>0 and lite[1]==0 and lite[2]==full[2],"Low close keeps scaled normals, albedo and emission")
 r.apply_actor_material_lod("low",19)
 check(stats(a)==far,"Low distant reduces texture work")
 check(stats(b)==full,"LOD variant never mutates another actor's shared original materials")
 r.apply_actor_material_lod("high",100)
 check(stats(a)==full,"High restores full exact material resources")
 print("ARTLOD22_RESULT ",failed);quit(failed)
