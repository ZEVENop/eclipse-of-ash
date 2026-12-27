extends SceneTree
const Rune=preload("res://combat/story_rune_fx_v110.gd")
var failures:=0
func _initialize():call_deferred("run")
func check(ok:bool,msg:String):
 print(("RUNE110_PASS " if ok else "RUNE110_FAIL ")+msg)
 if not ok:failures+=1
func frames(n:int):
 for i in n:await physics_frame
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(5)
 var a:Node3D
 for enemy in g.battle.enemies:
  if enemy.get_meta("story_patrol","")=="scout:0":a=enemy;break
 if not is_instance_valid(a):check(false,"Actual scout found");quit(failures);return
 # Actual skill activation on current real story scout, controlled
 # placement for isolated regression; physical opening separately tested.
 var p:Vector3=a.position
 g._teleport(p+Vector3(0,0,2.1));await frames(3)
 g.battle.skills_unlocked=true
 var before:float=a.health;var mana:float=g.battle.mana
 check(g.battle.skill(2) and g.battle.mana==mana-32.0 and a.health==maxf(0.,before-58.),"Original actual skill damage and mana unchanged")
 var node:MeshInstance3D=g.battle.find_child("GuidedEmeraldRuneRibbon",true,false)
 check(is_instance_valid(node) and node.mesh==Rune.mesh() and node.mesh.get_surface_count()==1 and node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Actual one-surface shared ribbon without shadows")
 var arr:Array=node.mesh.surface_get_arrays(0);var min_r:=INF;var max_r:float=0;var min_alpha:=1.;var max_alpha:=0.
 for v in arr[Mesh.ARRAY_VERTEX]:
  var r:float=Vector2(v.x,v.z).length();min_r=minf(min_r,r);max_r=maxf(max_r,r)
 for c in arr[Mesh.ARRAY_COLOR]:min_alpha=minf(min_alpha,c.a);max_alpha=maxf(max_alpha,c.a)
 var m:StandardMaterial3D=node.material_override
 check(min_r>.70 and max_r<1.052 and min_alpha==0. and max_alpha<.80 and m.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA and m.blend_mode==BaseMaterial3D.BLEND_MODE_ADD and node.get_child_count()==0,"No solid disk or collider; thin alpha-faded open bands")
 var cap:float=node.get_meta("rune_visual_radius",4.9)
 var starting:float=node.scale.x
 g.battle._tick_transient_fx(.24)
 check(node.scale.x>=starting and node.scale.x<=cap and node.scale.y==1.0 and m.albedo_color.a<.5,"Actual time step expands horizontally and fades without solid screen fill")
 if is_finite(g.realm.bridge_surface_at(node.global_position.x,node.global_position.z)):
  var inside:=true
  for i in range(24):
   var angle:float=TAU*float(i)/24.;var q:Vector3=node.global_position+Vector3(cos(angle),0,sin(angle))*cap
   if not is_finite(g.realm.bridge_surface_at(q.x,q.z)):inside=false
  check(inside,"Visible rune limit stays inside original bridge deck")
 g.battle._tick_transient_fx(.25);await process_frame
 check(not is_instance_valid(node),"Actual effect frees after original short visual response")
 print("RUNE110_RESULT ",failures);g.queue_free();await process_frame;quit(failures)
