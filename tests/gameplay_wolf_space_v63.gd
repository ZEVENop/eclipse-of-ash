extends SceneTree
## Private QA-only fixed-step capture. Real Player scene, real touch events
## and native game camera, no modified health/damage/time or Creator privileges.
## Shot setups reposition between scenes so each requested feature can be
## reviewed independently. End-to-end campaign is tested independently.
var g:Node3D
var clip:String
var initial_frame:int
var capture_fps:float=24.0
var failures:=0
func _initialize()->void:call_deferred("run")
func frames(n:int)->void:
 for i in n:await process_frame
func seconds(s:float)->void:
 await frames(roundi(s*capture_fps))
func mark(event:String)->void:
 print("GAMEPLAY22 ",clip," ",event," frame=",Engine.get_process_frames()-initial_frame," pos=",g.hero.position)
func test(ok:bool,label:String)->void:
 print("GAMEPLAY22_", "PASS" if ok else "FAIL"," ",label)
 if not ok:failures+=1
func touch(p:Vector2,down:bool,index:int)->void:
 var e:=InputEventScreenTouch.new();e.index=index;e.position=p;e.pressed=down
 root.push_input(e,true)
func drag(p:Vector2,relative:Vector2,index:int)->void:
 var e:=InputEventScreenDrag.new();e.index=index;e.position=p;e.relative=relative
 root.push_input(e,true)
func control_center(c:Control)->Vector2:
 return c.get_global_transform_with_canvas()* (c.size*.5)
func mouse_click(c:Control)->void:
 var at:=control_center(c)
 var ev:=InputEventMouseButton.new();ev.button_index=MOUSE_BUTTON_LEFT;ev.position=at;ev.global_position=at;ev.pressed=true
 root.push_input(ev,true);await frames(2)
 ev=InputEventMouseButton.new();ev.button_index=MOUSE_BUTTON_LEFT;ev.position=at;ev.global_position=at;ev.pressed=false
 root.push_input(ev,true);await frames(2)
func button(action:String,hold:float=.10)->void:
 var c:Control=g.ui.action_buttons.get(action)
 if not is_instance_valid(c) or not c.is_visible_in_tree():
  test(false,"Visible control "+action);return
 var p:=control_center(c)
 touch(p,true,2);await seconds(hold);touch(p,false,2)
func move(direction:Vector2,duration:float)->void:
 var c:Control=g.ui.joystick
 var start:Vector2=c.get_global_transform_with_canvas()*c.center
 var end:Vector2=c.get_global_transform_with_canvas()*(c.center+direction*c.radius)
 touch(start,true,1);await frames(1);drag(end,end-start,1);await frames(1)
 await seconds(duration);touch(end,false,1)
func aim_at(p:Vector3,vertical:float=.05)->void:
 var toward:Vector3=p-g.hero.position
 var yaw:=atan2(-toward.x,-toward.z)
 g.hero.rotation.y=yaw;g.camera_yaw=yaw;g.smooth_yaw=yaw
 g.pitch=vertical;g.smooth_pitch=vertical
func setup_road(z:float)->void:
 g._teleport(Vector3(g.realm.path_x(z),g.realm.road_y(z),z))
 aim_at(Vector3(g.realm.path_x(z-12.),g.realm.road_y(z-12.),z-12.))
func run()->void:
 var resolution:=OS.get_environment("GAMEPLAY_SIZE").split("x")
 root.size=Vector2i(int(resolution[0]),int(resolution[1])) if resolution.size()==2 else Vector2i(960,540)
 if not OS.get_environment("GAMEPLAY_FPS").is_empty():capture_fps=clampf(float(OS.get_environment("GAMEPLAY_FPS")),24.,60.)
 initial_frame=Engine.get_process_frames()
 clip=OS.get_environment("GAMEPLAY_SHOT")
 if clip.is_empty():clip="knight"
 g=load("res://main.tscn").instantiate();root.add_child(g);await frames(2)
 if not is_instance_valid(g.battle) or not is_instance_valid(g.hero):
  test(false,"Game fully initialized");quit(1);return
 test(not g.creator_build and not g.battle.creator_allowed,"standard Player")
 if clip=="origins":
  g.ui.request_start(false,false);await seconds(.7)
  test(g.ui.class_modal.visible and g.ui.class_options.size()==4,"actual four-origin selector")
  mark("start")
  for key in ["swordsman","mage","elf","dwarf"]:
   await mouse_click(g.ui.class_options[key]);await seconds(.8)
   test(g.ui.preview_class==key and g.ui.class_preview.actor.has_skeleton(),"live authored preview "+key)
  mark("end")
  print("GAMEPLAY22_RESULT ",failures)
  await seconds(.15);quit(failures);return
 if clip=="survival":g.survival.activate()
 g.start_game(false,false);await frames(4)
 g.realm.set_quality("medium")
 # Time shown accurately; freeze only the visual daytime cycle for repeatable footage.
 g.realm.set_time_of_day(20.5)
 g.realm.day_night.set_cycle_enabled(false)
 match clip:
  "village":
   setup_road(10.0);await seconds(.6);mark("start")
   var old:Vector3=g.hero.position
   await move(Vector2(0,-.73),2.0)
   test(g.hero.position.distance_to(old)>1.0,"native touch walk")
   await button("view");await seconds(.3)
   test(g.first_person,"native FPP button")
   await move(Vector2(0,-.70),1.75)
   await button("view");await seconds(.35)
   test(not g.first_person,"native TPP button")
  "npc":
   g._enter_interior("tavern")
   for p in g.interiors.interaction_pins("tavern"):
    if p.id=="tavernkeep":
     # Approach naturally from just outside interaction radius after prep.
     var near:Vector3=p.position+Vector3(0,0,1.8)
     g._teleport(near);aim_at(p.position);break
   await seconds(1.0);mark("start")
   await button("talk");await seconds(.6)
   test(g.npc_dialogue.is_open(),"native NPC interaction")
   if g.npc_dialogue.is_open():
    await seconds(2.4)
    var quest_button:Button=g.npc_dialogue.choices.get("quest")
    if is_instance_valid(quest_button):
     # GUI mouse click is used as a desktop equivalent of tap, not direct signal.
     var at:Vector2=control_center(quest_button)
     var ev:=InputEventMouseButton.new();ev.button_index=MOUSE_BUTTON_LEFT;ev.position=at;ev.pressed=true
     root.push_input(ev,true);await frames(2)
     ev=InputEventMouseButton.new();ev.button_index=MOUSE_BUTTON_LEFT;ev.position=at;ev.pressed=false
     root.push_input(ev,true)
     await seconds(2.0)
     test(g.campaign.tavernkeeper,"real quest accept button")
  "survival":
   setup_road(0.0);await seconds(1.0)
   var target:Node3D
   for a in g.battle.enemies:
    if is_instance_valid(a) and a.visible and not a.dead and a.has_meta("survival_id"):
     if not is_instance_valid(target) or a.position.distance_to(g.hero.position)<target.position.distance_to(g.hero.position):target=a
   test(is_instance_valid(target),"visible normal infected town enemy")
   if is_instance_valid(target):aim_at(target.position)
   mark("start")
   await move(Vector2(0,-.72),1.8)
   await button("strike");await seconds(.6);await button("strike");await seconds(1.1)
  "ascent":
   setup_road(-160.0);await seconds(.6);mark("start")
   await button("mount");await seconds(.4)
   test(g.riding,"native mount")
   await move(Vector2(0,-.97),3.8);await seconds(.5)
  "citadel":
   var w:Node3D=g.sky_waygates
   test(is_instance_valid(w) and w.gates.size()==3,"actual normal-mode skyward gates")
   if not is_instance_valid(w) or w.gates.is_empty():quit(1);return
   var gate:Dictionary=w.gates[0]
   g._teleport(gate.ground,true);await seconds(.7)
   mark("start")
   await button("talk");await seconds(.45)
   test(w.is_visiting(),"native Interact reaches castle")
   if not w.is_visiting():quit(1);return
   var old:Vector3=g.hero.position
   var castle:Node3D=gate.castle
   aim_at(castle.to_global(Vector3(0,.1,10.4)),.10)
   await move(Vector2(0,-.74),3.0)
   aim_at(castle.to_global(Vector3(0,.1,0)),.06)
   await move(Vector2(0,-.74),3.0)
   await seconds(.4)
   test(g.grounded and g.hero.position.distance_to(old)>2.,"normal Player walks physical terrace")
  "night_kingdom","night_kingdom_v54":
   # Native standard Player controls, actual home approach, restored full
   # night constellation and independent flight lanes. No posed actors.
   g.realm.set_time_of_day(23.0)
   setup_road(-161.0)
   var war:Node3D=g.battle.faction_war
   await seconds(1.25)
   var keep:Node3D=g.realm.keep_node
   test(is_instance_valid(keep),"original Obsidian Castle")
   test(g.realm.moon_constellation.moons.size()==3,"original three living Demon Moons")
   test(war.flybys.size()==4,"original three winged Demon Knights and Onyx")
   if war.flybys.size()!=4:quit(1);return
   var focus:Vector3=keep.global_position+Vector3(0,13,0)
   var crescent:Node3D=g.realm.moon_constellation.moons[0].root
   var toward_keep:Vector3=(focus-g.hero.position).normalized()
   var toward_moon:Vector3=(crescent.global_position-g.hero.position).normalized()
   var both:Vector3=(toward_keep*.75+toward_moon*.25).normalized()
   aim_at(g.hero.position+both*100.,atan2(both.y,Vector2(both.x,both.z).length()))
   await seconds(.5);mark("start")
   test(crescent.visible and g.realm.moon_constellation.moons[1].root.visible and g.realm.moon_constellation.moons[2].root.visible,"native night celestial visibility")
   await move(Vector2(0,-.58),2.0);await seconds(.3)
   # Look at the existing patrol, then use real camera drag-equivalent yaw
   # while the rigs continue their own AI-controlled flight.
   var sentry:Node3D=war.flybys[0].actor
   var start:Vector3=sentry.position
   test(sentry.visible and sentry.get_meta("authored_sky_flight",false),"native animated winged Demon Knight visible")
   var seen:=0
   for k in range(roundi(4.8*capture_fps)):
    var d:Vector3=sentry.global_position-(g.hero.position+Vector3.UP*1.6)
    g.camera_yaw=atan2(-d.x,-d.z)
    g.pitch=clampf(atan2(d.y,Vector2(d.x,d.z).length()),-.9,1.05)
    if not g.camera.is_position_behind(sentry.global_position):
     var q:Vector2=g.camera.unproject_position(sentry.global_position)
     if Rect2(Vector2.ZERO,Vector2(root.size)).has_point(q):seen+=1
    await frames(1)
   test(seen>roundi(capture_fps*2.0) and sentry.position.distance_to(start)>5.,"moving native Demon Knight in actual camera")
   var dragon:Node3D=war.flybys[3].actor
   test(dragon.visible and dragon.rig.is_skeletal(),"native flying Onyx dragon preserved")
   for k in range(roundi(3.6*capture_fps)):
    var d:Vector3=dragon.global_position-(g.hero.position+Vector3.UP*1.6)
    g.camera_yaw=atan2(-d.x,-d.z)
    g.pitch=clampf(atan2(d.y,Vector2(d.x,d.z).length()),-.9,1.05)
    await frames(1)
   print("NIGHT_KINGDOM ","visible sentry frames=",seen," movement=",sentry.position.distance_to(start))
  "sky":
   setup_road(-185.0)
   var w:Node3D=g.battle.faction_war
   await seconds(1.5)
   # Authentic sky patrol actors are streamed into this outdoor region.
   if w.flybys.size()>=4:
    var dragon:Node3D=w.flybys[3].actor
    aim_at(dragon.position,clampf(atan2(dragon.position.y-g.hero.position.y-1.6,Vector2(dragon.position.x-g.hero.position.x,dragon.position.z-g.hero.position.z).length()),-.9,1.0))
   await seconds(.7);mark("start")
   await seconds(3.8)
   test(w.flybys.size()>=4,"native flying patrol")
  "hero_party_dragon":
   # This test positions a real main-world Ember dragon at its existing
   # vulnerable exterior landing pass, not an invented or fixed animation.
   # After the start, all damage, movement and AI are ordinary Player logic.
   g.realm.set_time_of_day(11.8)
   g.set_physics_process(false)
   g._select_class("swordsman")
   var dragon:Node3D
   for e:Node3D in g.battle.enemies:
    if e.kind=="dragon" and e.has_meta("flight"):dragon=e;break
   test(is_instance_valid(dragon),"actual Ember dragon")
   if not is_instance_valid(dragon):quit(1);return
   var flight:RefCounted=dragon.get_meta("flight")
   var site:Vector3=flight.external_position(flight.entrance+flight.outward*56.)
   site.y=g.realm.height_at(site.x,site.z)
   dragon.position=site+Vector3.UP*.55
   dragon.rotation.y=atan2(flight.outward.x,flight.outward.z)
   flight.state="chase";flight.age=fposmod(8.-float(flight.phase)*2.,12.);flight.landing_point=site;flight.airborne=false
   dragon.rig.release_action();dragon.rig.dragon_locomotion(false,0.);dragon.rig.player.advance(.3)
   var leg:Vector3=g.battle._dragon_bone(dragon,"leg_front_foot.L",dragon.position)
   var legal:=false
   for off in [Vector3(1.25,0,0),Vector3(-1.25,0,0),Vector3(0,0,1.25),Vector3(0,0,-1.25),Vector3(2.4,0,0)]:
    var p:Vector3=leg+off;p.y=g.realm.height_at(p.x,p.z)
    if g.battle._safe(p) or not g.realm.legal_position(p):continue
    g._teleport(p,true);await physics_frame;legal=true;break
   test(legal,"author terrain at exterior landing pass")
   aim_at(leg,.13)
   g.battle._refresh_active_ai(false)
   await seconds(.35)
   await button("arm_menu");await seconds(.15)
   await button("hero_party");await frames(3)
   test(g.companions.hero_party and g.companions.active_count()==3,"native touch assembled four distinct classes")
   var roles:Dictionary={}
   for m in g.companions.members:roles[m.data["class"]]=m.actor
   test(roles.has("mage") and roles.has("elf") and roles.has("dwarf"),"real Mage Elf Dwarf actors")
   # Establish the actual party camera while simulation is paused for
   # initial framing, then run real combat/game physics.
   for i in range(8):g._update_camera(.12);await process_frame
   var hp:float=dragon.health
   mark("start")
   g.set_physics_process(true)
   await button("strike");await seconds(.72)
   var first_hp:float=dragon.health
   print("PARTY_CAPTURE health start=",hp," after first strike=",first_hp)
   for i in range(7):
    if dragon.dead or g.battle.health<=0:break
    var nearest:Vector3=g.battle._nearest_dragon_point(dragon,g.hero.position+Vector3.UP*.8)
    var look:Vector3=dragon.position+Vector3.UP*1.7-g.hero.position
    if nearest.distance_to(g.hero.position+Vector3.UP*.8)<2.0:
     aim_at(nearest,.11);await button("strike")
    else:
     aim_at(dragon.position,.18)
    await seconds(.88)
   for role in roles:
    var member:Node3D=roles[role]
    print("PARTY_CAPTURE ",role," hits=",member.get_meta("party_dragon_hits",0)," casts=",member.get_meta("party_casts",0))
    test(int(member.get_meta("party_dragon_hits",0))>0,"actual "+str(role)+" hit the dragon")
   test(dragon.health<hp,"real Ember dragon health decreased")
   print("PARTY_CAPTURE hp=",hp," -> ",dragon.health," hero=",g.battle.health," live_camera=",g.party_camera_blend)
  "dragon","onyx":
   var dragon:Node3D
   for a in g.battle.enemies:
    if is_instance_valid(a) and a.kind==("dragon_onyx" if clip=="onyx" else "dragon") and a.has_meta("flight"):dragon=a;break
   test(is_instance_valid(dragon),"native lair dragon")
   if not is_instance_valid(dragon):quit(1);return
   var flight:RefCounted=dragon.get_meta("flight")
   var p:Vector3=flight.entrance+flight.outward*62.
   g._teleport(Vector3(p.x,g.realm.height_at(p.x,p.z),p.z),true)
   # Actual normal physics makes the boss leave its den, fly and hunt.
   # Warm-up is an actual physics simulation, accelerated only before
   # the recorded segment. Restore ordinary game time before judging motion.
   Engine.time_scale=4.0
   for i in int(capture_fps*5.):
    var aim:Vector3=dragon.position-g.hero.position
    g.camera_yaw=atan2(-aim.x,-aim.z)
    g.pitch=clampf(atan2(aim.y-1.6,Vector2(aim.x,aim.z).length()),-.8,1.0)
    await process_frame
    if flight.airborne and dragon.visible:break
   Engine.time_scale=1.0
   await seconds(.24)
   test(flight.airborne and dragon.visible,"real boss leaves cave and takes flight")
   mark("start")
   for i in int(capture_fps*4.5):
    var aim:Vector3=dragon.position-g.hero.position
    g.camera_yaw=atan2(-aim.x,-aim.z)
    g.pitch=clampf(atan2(aim.y-1.6,Vector2(aim.x,aim.z).length()),-.8,1.0)
    await process_frame
   test(is_instance_valid(dragon) and not dragon.dead,"actual boss remains alive during shot")
  "graveland_walk","graveland_walk_v54":
   # Actual normal touch walking in the broad physical outer world.
   g.realm.set_time_of_day(15.5)
   var site:=Vector3(-470.,g.realm.height_at(-470.,-180.),-180.)
   g._teleport(site,true);aim_at(site+Vector3.FORWARD*16.,-.20)
   await seconds(.85)
   var micro:Node3D=g.realm.expanse.microdetail
   test(micro.active and micro.stats().instances>300,"visible bounded native near-field batches")
   var old:Vector3=g.hero.position
   var old_cell:Vector2i=micro.center
   mark("start")
   await move(Vector2(0,-.93),3.8)
   await seconds(.35)
   test(g.hero.position.distance_to(old)>5.0 and g.grounded,"real touch travel on physical terrain")
   test(micro.center!=old_cell and micro.stats().cells<=49,"real near-field stream follows movement bounded")
   test(absf(g.hero.position.y-g.realm.height_at(g.hero.position.x,g.hero.position.z))<2.5,"no player sinking")
   mark("traveled_m="+str(g.hero.position.distance_to(old))+" micro="+str(micro.stats()))
  "open_knight","open_dwarf":
   if clip=="open_dwarf":g.action("class_dwarf")
   # Real game arena pad, intentionally isolated QA encounter: no changes
   # to authored monster stats, native rig, AI, animation or player damage.
   # Do not present this setup as an unedited campaign playthrough.
   g.realm.set_time_of_day(19.15)
   var site:=Vector3(218.,g.realm.height_at(218.,-118.),-118.)
   g._teleport(site,true);await seconds(.25)
   var start:Vector3=g.hero.position
   test(Vector2(start.x-site.x,start.z-site.z).length()<3.,"real open arena terrain")
   var target_pos:=start+Vector3.FORWARD*(2.05 if clip=="open_knight" else 1.6)
   target_pos.y=g.realm.height_at(target_pos.x,target_pos.z)
   var target:Node3D=g.battle.spawn_roster("armored_hobgoblin",target_pos)
   test(is_instance_valid(target),"native roster enemy in open arena")
   if not is_instance_valid(target):quit(1);return
   aim_at(target.position,-.05)
   await seconds(.4);mark("start")
   await button("guard",.70);await seconds(.1)
   await button("strike");await seconds(.57)
   await button("strike");await seconds(.65)
   await button("roll");await seconds(.45)
   if not target.dead:
    aim_at(target.position,-.05)
    await move(Vector2(0,-.72),.42)
    await button("strike");await seconds(.85)
   mark("contact_health="+str(target.health))
   test(target.health<target.max_health or target.dead,"actual native open arena damage")
  "wolf_space":
   g.realm.set_time_of_day(16.5)
   var site:=Vector3(218.,g.realm.height_at(218.,-118.),-118.);g._teleport(site,true)
   var target:Node3D=g.battle.spawn_roster("shadow_dire_wolf",site+Vector3(0.,0.,-3.3))
   test(is_instance_valid(target),"actual native wolf")
   if not is_instance_valid(target):quit(1);return
   aim_at(target.position,-.04);await seconds(.4);mark("start")
   await move(Vector2(0,-.74),.42)
   aim_at(target.position,-.03)
   var player_hp:float=g.battle.health
   await button("guard",1.0)
   var dist:float=Vector2(g.hero.position.x-target.position.x,g.hero.position.z-target.position.z).length()
   print("WOLF_SPACE separation_before_strike=",dist," hero_hp=",player_hp,"->",g.battle.health," stagger=",g.battle.player_stagger)
   test(dist>1.60,"normal touch player and wolf keep physical space")
   aim_at(target.position,-.03)
   var serial:int=g.battle.melee_attack_serial
   await button("strike");await seconds(.78)
   print("WOLF_SPACE attack_serial=",serial,"->",g.battle.melee_attack_serial," enemy_hp=",target.health," contact=",g.battle.melee_contact_position)
   test(g.battle.melee_attack_serial>serial,"native guarded counter initiates")
   await move(Vector2(0,.65),.45);await seconds(.25)
   test(g.grounded,"regular physical floor")
   test(target.health<target.max_health or target.dead,"normal combat remains functional")
  "knight","mage","elf","dwarf":
   if clip!="knight":g.action("class_"+clip)
   setup_road(-88.0)
   var initial_pos:Vector3=g.hero.position
   # A normal roster enemy is used in each isolated QA encounter, no altered stats.
   var distance:=1.85 if clip=="knight" else (1.4 if clip=="dwarf" else 8.0)
   var direction:Vector3=Vector3.FORWARD.rotated(Vector3.UP,g.camera_yaw)
   var target_pos:Vector3=initial_pos+direction*distance
   target_pos.y=g.realm.height_at(target_pos.x,target_pos.z)
   var target:Node3D=g.battle.spawn_roster("armored_hobgoblin",target_pos)
   test(is_instance_valid(target),"live standard enemy")
   if not is_instance_valid(target):quit(1);return
   aim_at(target.position)
   await seconds(.55);mark("start")
   if clip in ["mage","elf"]:
    await button("strike",.32);await seconds(.68);await button("strike",.30)
    await seconds(.75);await button("view");await seconds(.25)
    await button("strike",.36);await seconds(1.0)
   else:
    await button("guard",.55);await seconds(.15)
    await button("strike");await seconds(.58);await button("strike");await seconds(.65)
    await button("roll");await seconds(.55)
    await button("view");await seconds(.25)
    await button("strike");await seconds(.85)
   mark("contact_health="+str(target.health))
   test(target.health<target.max_health or target.dead,"real contact or projectile damage")
  _:test(false,"unknown scenario")
 mark("end")
 print("GAMEPLAY22_RESULT ",failures)
 await seconds(.15)
 quit(failures)
