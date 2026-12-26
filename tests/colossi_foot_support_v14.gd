extends SceneTree
## Actual imported skinned boot sole contact, not author-time bounding box.
var failures:=0
class Stub extends Node3D:
 func height_at(_x:float,_z:float)->float:return 4.
 func road_y(_z:float)->float:return 17.55
 func path_x(_z:float)->float:return 0.
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("COLOSSI_SUPPORT_PASS " if ok else "COLOSSI_SUPPORT_FAIL ")+msg)
 if not ok:failures+=1
func run():
 var r:=Stub.new();root.add_child(r)
 var c=load("res://world/cursed_colossi.gd").new();root.add_child(c);c.build(r)
 await process_frame
 var pillars:Array[Node]=c.find_children("IsolatedBasaltStatuePinnacle*","MeshInstance3D",true,false)
 check(pillars.size()==2 and c.stone_foot_support.size()==2,"Two physical real-asset bedrock crowns")
 for i in range(2):
  var info:Dictionary=c.stone_foot_support[i]
  var radius:float=float(pillars[i].get_meta("minimum_cap_radius"))
  print("SOLE_SUPPORT ",i," ",info," guaranteed_polygon_radius ",radius)
  check(bool(info.measured) and float(info.sole_radius)<radius,"Actual skinned sole vertices fully inside irregular top silhouette "+str(i))
  check(absf(float(info.left_y)-float(info.cap_y))<.12 and absf(float(info.right_y)-float(info.cap_y))<.12,"Both sole contacts within 12cm of rock cap, no floating feet "+str(i))
  check(c.colossi[i].actor.position.distance_to(c.origins[i])<.001,"Original duel root unchanged "+str(i))
 print("COLOSSI_SUPPORT_RESULT ",failures)
 quit(failures)
