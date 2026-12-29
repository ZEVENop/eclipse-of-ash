extends SceneTree
## Exact preservation of original actor, combat stats and Legacy homes;
## actual guided southern route placement, no player teleport.
var fails:=0
var g:Node3D
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("WARRIOR160_PASS " if ok else "WARRIOR160_FAIL ")+msg)
 if not ok:fails+=1
func run():
 root.size=Vector2i(960,540)
 var capture_dir:=OS.get_environment("NPC_CAPTURE_DIR")
 var real_gl:=not capture_dir.is_empty()
 if real_gl:RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(8)
 var originals:Dictionary={};var actors:Dictionary={}
 for a in g.battle.enemies:
  if not is_instance_valid(a):continue
  var id:String=str(a.get_meta("story_patrol",""))
  if id.is_empty():continue
  actors[id]=a;originals[id]={"home":a.home,"health":a.health,"kind":a.kind,"visual":a.visual,"rig":a.rig,"actor":a.get_instance_id()}
 check(actors.has("warrior:0") and actors.has("warrior:1") and actors.has("warrior:2"),"Three original Deep Forest patrols present before Story")
 g.ui.request_start(false,false,false,true);g.ui.confirm_class();await frames(12)
 check(g.campaign.story.guided_start and g.campaign.story.simple_knight and not g.campaign.chill,"Normal guided single Knight starts")
 var good:=true;var untouched:=true;var positions:Array[Vector3]=[]
 for key in actors:
  var a:Node3D=actors[key];var o:Dictionary=originals[key]
  good=good and a.health==o.health and a.kind==o.kind and a.visual==o.visual and a.rig==o.rig and a.get_instance_id()==o.actor
  if key in ["warrior:0","warrior:1"]:
   var p:Vector3=a.home;positions.append(p);var expected:float=-98. if key=="warrior:0" else -108.5
   var dx:float=absf(p.x-g.realm.path_x(p.z))
   check(bool(a.get_meta("guided_warrior_route",false)) and absf(p.z-expected)<.001 and dx<1. and p.z<g.realm.HELIAC_SOUTH-4. and g.realm.legal_position(p) and not is_finite(g.realm.water_surface_at(p.x,p.z)) and not g.battle._safe(p),"Actual dry southern road home "+key)
   print("WARRIOR160_HOME ",key," ",p," original ",o.home," HP ",a.health)
  elif not key.begins_with("scout:"):
   untouched=untouched and a.home==o.home and not bool(a.get_meta("guided_warrior_route",false))
 check(good,"All original patrol IDs, actor instances, rigs, visuals, kind and combat HP unchanged")
 check(untouched and actors["warrior:2"].home==originals["warrior:2"].home,"Optional shaman and remaining non-scout patrol homes untouched")
 check(positions.size()==2 and positions[0].distance_to(positions[1])>10.,"Two guided warrior homes separated on dry road")
 g.battle.configure_story_patrol_approach(false)
 var restored:=true
 for key in actors:
  restored=restored and actors[key].home==originals[key].home and actors[key].health==originals[key].health and not bool(actors[key].get_meta("guided_warrior_route",false))
 check(restored,"Exact original home and stats restore for Legacy route")
 g.battle.configure_story_patrol_approach(true)
 check(actors["warrior:0"].home==positions[0] and actors["warrior:1"].home==positions[1],"Re-enable same deterministic guided homes")
 if real_gl:
  RenderingServer.render_loop_enabled=true;await process_frame;await RenderingServer.frame_post_draw
  root.get_texture().get_image().save_png(capture_dir+"/00_original_start.png")
 print("WARRIOR160_RESULT ",fails);RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(fails)
