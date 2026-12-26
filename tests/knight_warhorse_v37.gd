extends SceneTree
const Warhorse := preload("res://core/knight_warhorse_v37.gd")
var errors:=0
func _initialize():call_deferred("run")
func frames(n:int)->void:
 for i in n:await physics_frame
func check(ok:bool,label:String)->void:
 print(("HORSE_PASS " if ok else "HORSE_FAIL ")+label)
 if not ok:errors+=1
func surfaces(n:Node)->int:
 var total:=0
 for mesh:MeshInstance3D in n.find_children("*","MeshInstance3D",true,false):
  if mesh.mesh:total+=mesh.mesh.get_surface_count()
 return total
func run()->void:
 var g=load("res://main.tscn").instantiate();root.add_child(g);await frames(4);g.start_game(true,false);await frames(8)
 g._select_class("swordsman")
 var z:float=-160.;g._teleport(Vector3(g.realm.path_x(z),g.realm.road_y(z),z),true);await frames(6)
 var h=g.horse
 var orig:MeshInstance3D=h.visual.find_child("Horse",true,false)
 var mesh:Mesh=orig.mesh
 var skin:Skin=orig.skin
 var rig:Skeleton3D=h.visual.find_children("*","Skeleton3D",true,false)[0]
 var oldsurfs:=surfaces(h.visual)
 var original_states:PackedStringArray=h.rig.player.get_animation_list()
 g.action("mount");await frames(12)
 check(g.riding and h.visible,"Actual Knight mount on galaxy road")
 check(h.has_meta(Warhorse.META) and h.get_meta(Warhorse.META).active,"Warhorse variant automatically selected")
 check(orig.mesh!=mesh and orig.skin==skin and rig==h.visual.find_children("*","Skeleton3D",true,false)[0],"Existing live mesh node, skin and skeleton identity preserved")
 check(surfaces(h.visual)==15 and oldsurfs==46,"Actual material surfaces 46 to 15")
 check(h.rig.player.get_animation_list()==original_states and original_states.size()>=26,"All original live horse animations preserved")
 var companion:Node=load("res://assets/actors/horse_rigged.glb").instantiate()
 check(surfaces(companion)==46,"Original shared NPC horse remains unchanged")
 companion.free()
 g._select_class("mage");await frames(3)
 check(orig.mesh==mesh and surfaces(h.visual)==46,"Mage restores original horse mesh")
 g._select_class("swordsman");await frames(3)
 check(orig.mesh!=mesh and surfaces(h.visual)==15,"Knight reapplies variant")
 g.action("mount");await frames(6)
 check(not g.riding and not h.visible,"Normal dismount works")
 print("HORSE_RESULT ",errors);quit(errors)
