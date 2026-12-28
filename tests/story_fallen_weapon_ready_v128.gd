extends SceneTree
## Actual guided model, empty sheath is an index-only subset of original skin.
## Controlled placement only for non-safe attack/mount/rest visual checks.
var g:Node3D
var failures:=0
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
func check(ok:bool,label:String):
 print(("READY128_PASS " if ok else "READY128_FAIL ")+label)
 if not ok:failures+=1
func capture(tag:String):
 if OS.get_environment("NPC_CAPTURE_DIR").is_empty():return
 RenderingServer.render_loop_enabled=true
 await process_frame;await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(OS.get_environment("NPC_CAPTURE_DIR")+"/"+tag+".png")
 RenderingServer.render_loop_enabled=false
func touch(b:Control):
 var ev:=InputEventScreenTouch.new();ev.index=17;ev.pressed=true;ev.position=root.get_final_transform()*b.get_global_rect().get_center()
 root.push_input(ev,false);await frames(2);ev.pressed=false;root.push_input(ev,false);await frames(8)
func run():
 root.size=Vector2i(960,540)
 if not OS.get_environment("NPC_CAPTURE_DIR").is_empty():RenderingServer.render_loop_enabled=false
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(5)
 var story_button:Button
 for n in g.ui.menu.find_children("*","Button",true,false):
  if n.text=="NEW GAME  ·  STORY MISSION":story_button=n;break
 if not is_instance_valid(story_button):quit(1);return
 story_button.pressed.emit();g.ui.confirm_class();await frames(12)
 var h:Node3D=g.hero
 check(h.fallen_ready_visual and h.sword_sheathed and g.resting,"Real original single Knight starts stowed and resting")
 var sheath:MeshInstance3D=h.pivots["SheathedSword"];var sword:MeshInstance3D=h.pivots["Sword"]
 var empty:MeshInstance3D=h.empty_scabbard
 if not check_guard(is_instance_valid(empty),"Actual empty scabbard exists from original indexed skin"):await bail();return
 check(empty.mesh.get_surface_count()==2 and empty.mesh.surface_get_array_index_len(0)==108 and empty.mesh.surface_get_array_index_len(1)==198,"Exact lower 36 leather and 66 band triangles")
 var exact:=true
 for i in range(2):
  var a:Array=empty.mesh.surface_get_arrays(i);var b:Array=sheath.mesh.surface_get_arrays(i)
  for k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
   if a[k]!=b[k]:
    var maximum:=0.0
    if a[k].size()!=b[k].size():maximum=INF
    else:
     for n in a[k].size():
      if a[k][n] is Vector3 or a[k][n] is Vector2:maximum=maxf(maximum,a[k][n].distance_to(b[k][n]))
      else:maximum=maxf(maximum,absf(float(a[k][n])-float(b[k][n])))
    print("READY128_ARRAY_DIFF ",i," attr ",k," size ",a[k].size(),"/",b[k].size()," max ",maximum)
    if (k==Mesh.ARRAY_NORMAL and maximum>.0002) or (k!=Mesh.ARRAY_NORMAL and maximum!=0.):exact=false
 print("READY128_BIND ",empty.skin==sheath.skin," ",empty.skeleton," ",sheath.skeleton," transform ",empty.transform==sheath.transform," sword ",sword.mesh.get_surface_count())
 check(exact and empty.skin==sheath.skin and empty.skeleton==sheath.skeleton and empty.transform==sheath.transform and sword.mesh.get_surface_count()==6,"Original vertices/UV/bones/weights/skin/weapon exact; normal repack <.0002")
 check(not empty.visible and not sheath.visible and not sword.visible,"Seated original wardrobe hides drawn, stowed and empty")
 await touch(g.ui.action_buttons["talk"]);await frames(12)
 check(not g.resting and sheath.visible and not sword.visible and not empty.visible and g.ui.action_buttons["sheathe"].caption=="DRAW","Real raw stand restores stowed sword and Draw label")
 g.ui.set_arm_menu(true);await frames(4)
 await capture("01_stowed_draw")
 await touch(g.ui.action_buttons["sheathe"]);await frames(25)
 check(not h.sword_sheathed and sword.visible and empty.visible and not sheath.visible and g.ui.action_buttons["sheathe"].caption=="STOW","Raw Draw shows actual hand sword and empty scabbard, label changes")
 check(h.rig.has("ready") and str(h.rig.animation_for("ready")).to_lower().contains("idle_sword") and h.rig.current_state=="ready","Actual imported sword-ready idle clip, no new animation")
 check(not g.battle.guard and g.battle.melee_phase()<0. and h.weighted_melee.valid and h.rig.skeleton.get_bone_count()==79,"Ready visual is not physical guard/attack and original rig intact")
 await capture("02_drawn_ready")
 g.ui.set_arm_menu(false)
 # Existing road fixture outside the known safe hamlet.
 var p:=Vector3(g.realm.path_x(-80.),g.realm.road_y(-80.),-80.)
 g._teleport(p);await frames(10)
 var before:int=g.battle.melee_attack_serial
 g.action("strike");await frames(3)
 check(g.battle.melee_phase()>=0. and g.battle.melee_attack_serial>before and sword.visible and empty.visible,"Actual original attack starts with visible sword and empty sheath")
 g.action("sheathe");await frames(2)
 check(not h.sword_sheathed and sword.visible and g.battle.melee_phase()>=0.,"Stow cannot hide the active committed swing")
 await frames(80)
 check(g.battle.melee_phase()<0. and sword.visible and empty.visible and not sheath.visible,"Drawn state keeps sword visible after actual strike recovery")
 g.action("sheathe");await frames(8)
 check(h.sword_sheathed and not sword.visible and not empty.visible and sheath.visible,"Explicit Stow selects the unchanged original sheathed model")
 g.action("sheathe");await frames(8)
 g.action("mount");await frames(20)
 check(g.riding and not empty.visible and not sheath.visible and not sword.visible,"Original mounted pose hides all local weapon wardrobe pieces")
 g.action("mount");await frames(20)
 check(not g.riding and sword.visible and empty.visible and not sheath.visible,"Actual dismount restores drawn sword and empty sheath")
 h.set_seated_wardrobe(true)
 check(not sword.visible and not sheath.visible and not empty.visible,"Rest/hide path handles all three visual nodes")
 h.set_seated_wardrobe(false)
 g._select_class("elf");await frames(5)
 check(not g.hero.fallen_ready_visual and not is_instance_valid(g.hero.empty_scabbard) and g.ui.action_buttons["sheathe"].caption=="STOW","Other classes unchanged")
 await bail()
func check_guard(ok:bool,msg:String)->bool:
 check(ok,msg);return ok
func bail():
 print("READY128_RESULT ",failures)
 RenderingServer.render_loop_enabled=true;g.queue_free();await process_frame;quit(failures)
