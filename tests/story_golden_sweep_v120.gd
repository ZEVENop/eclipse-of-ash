extends SceneTree
const Sweep=preload("res://combat/story_golden_sweep_v120.gd")
const Old=preload("res://combat/class_power_fx.gd")
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,msg:String):
 print(("GOLD120_PASS " if ok else "GOLD120_FAIL ")+msg)
 if not ok:failures+=1
func shots(b:Node3D)->Array:
 return b.shots.filter(func(s):return s.kind=="golden_slash")
func record(items:Array)->Array:
 var r:Array=[]
 for s in items:
  r.append([s.node.position,s.velocity,s.life,s.damage,s.friendly,s.kind,s.node.scale,s.node.rotation.y])
 return r
func clear_old(b:Node3D,old:Array,prior_effects:int):
 for s in old:s.node.queue_free()
 b.shots=b.shots.filter(func(s):return not s in old)
 for n in b.get_children():
  if n.get_script()==Old:n.queue_free()
 while b.effects.size()>prior_effects:
  var e:Dictionary=b.effects.pop_back()
  if is_instance_valid(e.node):e.node.queue_free()
func run():
 var g:Node3D=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 g.campaign.story.guided_start=true;g.start_game(false,false);await frames(6)
 var z:float=-88.
 g._teleport(Vector3(g.realm.path_x(z),g.realm.road_y(z),z));await frames(3)
 g._select_class("swordsman")
 g.set_physics_process(false)
 var b:Node3D=g.battle
 g.hero.rotation.y=0.
 b.invulnerability=100.
 var effects:int=b.effects.size()
 g.campaign.story.guided_start=false
 b.mana=100;b.ultimate_cd=0.
 check(b.ultimate("swordsman",g.hero.position+Vector3.FORWARD*4.) and b.mana==70. and b.ultimate_cd==10.,"Legacy actual class power spends 30 MP and original 10s cooldown")
 var old:Array=shots(b)
 var original:Array=record(old)
 var old_fx:Node3D
 for n in b.get_children():
  if n.get_script()==Old:old_fx=n;break
 check(old.size()==5 and is_instance_valid(old_fx) and old_fx.mode=="swordsman" and old[0].node.material_override.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and b.effects.size()==effects+1 and b.arc_timer==.65,"Original legacy five opaque waves, original sword and ring retained")
 clear_old(b,old,effects);await process_frame
 g.campaign.story.guided_start=true
 b.mana=100;b.ultimate_cd=0.
 g.hero.rotation.y=0.
 var target_pos:Vector3=g.hero.position+Vector3.FORWARD*3.8
 target_pos.y=g.realm.height_at(target_pos.x,target_pos.z)
 b.spawn_at("scout",target_pos,500.,1.)
 var target:Node3D=b.enemies[-1]
 var initial:float=target.health
 check(b.ultimate("swordsman",target_pos) and b.mana==70. and b.ultimate_cd==10.,"Guided actual class power same cost and cooldown")
 var current:Array=shots(b)
 check(current.size()==5 and record(current)==original,"All five actual projectile starts, 18m/s velocity, damage105, lifetime6, rotation, scale2.3, friendly and kind exactly match legacy")
 var fx:Node3D=b.find_child("GuidedGoldenSwordSweep",false,false)
 check(is_instance_valid(fx) and fx.ribbon.mesh==Sweep.cast_mesh() and fx.ribbon.mesh.get_surface_count()==1 and fx.ribbon.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and fx.get_child_count()==1 and b.arc_timer==0.,"Actual cast uses one no-shadow original feathered arc surface, not giant opaque prop")
 var valid:=true
 for s in current:
  var m:StandardMaterial3D=s.node.material_override
  valid=valid and s.node.mesh==Sweep.wave_mesh() and m.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA and m.blend_mode==BaseMaterial3D.BLEND_MODE_ADD and m.depth_draw_mode==BaseMaterial3D.DEPTH_DRAW_DISABLED and s.node.get_child_count()==0
 check(valid,"All five actual traveling waves use same alpha-faded shared mesh without extra collision or child draws")
 var arr:Array=Sweep.wave_mesh().surface_get_arrays(0)
 var alpha_min:=1.;var alpha_max:=0.;var max_r:=0.;var min_r:=INF
 for c in arr[Mesh.ARRAY_COLOR]:alpha_min=minf(alpha_min,c.a);alpha_max=maxf(alpha_max,c.a)
 for v in arr[Mesh.ARRAY_VERTEX]:
  var r:float=Vector2(v.x,v.z).length();max_r=maxf(max_r,r);min_r=minf(min_r,r)
 check(alpha_min==0. and alpha_max<.92 and alpha_max>.8 and min_r>.90 and max_r<1.14,"Original wave envelope maintained with real soft edge and bright thin center")
 fx._process(.25)
 check(fx.ribbon.material_override.albedo_color.a>.95 and fx.ribbon.scale.x>.58,"Actual cast response expands from blade reach and fades rather than huge solid sword")
 check(not b.ultimate("swordsman",target_pos),"Original cooldown still blocks repeat")
 g.set_physics_process(true)
 await frames(32)
 check(target.health<initial,"Actual original friendly projectile collision still damages controlled physical enemy")
 print("GOLD120_DAMAGE ",initial," -> ",target.health)
 await frames(70)
 check(not is_instance_valid(fx),"Original 1.25 second cast effect lifetime frees node")
 print("GOLD120_RESULT ",failures)
 g.queue_free();await process_frame;quit(failures)
