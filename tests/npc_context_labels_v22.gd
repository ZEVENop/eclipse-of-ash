extends SceneTree
const Presentation=preload("res://world/npc_presentation_v22.gd")
var failures:int=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,msg:String)->void:
 print(("NPCLABEL22_PASS " if ok else "NPCLABEL22_FAIL ")+msg)
 if not ok:failures+=1
func run()->void:
 var g:Node3D=load("res://main.tscn").instantiate()
 root.add_child(g)
 for i in range(8):await process_frame
 g.start_game(false,false)
 for i in range(3):await process_frame
 g.set_physics_process(false)
 var shop:Dictionary=g.settlement_life.shops[0]
 var tag:Label3D=shop.actor.get_meta("npc_tag")
 check(tag.pixel_size<=.002 and not tag.no_depth_test and not tag.fixed_size,"Small physical depth-tested text")
 var p:Vector3=shop.actor.position
 g._teleport(p+Vector3(2.6,0,0))
 g.settlement_life.update_life(.01)
 var shown:=0
 for item in g.settlement_life.shops+g.settlement_life.guards:
  if item.actor.get_meta("npc_tag").visible:shown+=1
 check(shown<=1,"Only one contextual nameplate in view vicinity")
 check(not g.settlement_life.nearest_merchant(g.hero.position).is_empty(),"Actual contextual TALK target preserved")
 Presentation.label_update(shop.actor,p+Vector3(.2,0,0),true)
 check(not tag.visible,"Near-face label hidden instead of ballooning")
 Presentation.label_update(shop.actor,p+Vector3(2.6,0,0),true)
 check(tag.visible and tag.modulate.a>.5,"Nearby text still legible")
 Presentation.label_update(shop.actor,p+Vector3(12,0,0),true)
 check(not tag.visible,"Distant NPC label hidden")
 Presentation.begin_dialogue(shop.actor)
 check(not tag.visible,"No overlay label across speaking face")
 Presentation.end_dialogue(shop.actor)
 print("NPCLABEL22_RESULT ",failures)
 g.queue_free()
 await process_frame
 quit(failures)
