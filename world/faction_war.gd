extends Node3D
## Hostile wilderness patrols share a side: no friendly-fire duel between
## monsters. Once the player approaches, the ordinary combat controller takes
## ownership of the same real actors; visual patrols do not damage each other.
const Actor=preload("res://combat/actor.gd")
const Wings=preload("res://world/astral_wings.gd")
const GALAXY=preload("res://world/colossus_galaxy.gdshader")
const BroomPose=preload("res://world/broom_pose.gd")
const DragonBreath=preload("res://world/dragon_breath.gd")
const SKY_DRAGON_MODEL:="res://assets/actors/b05_31_black_onyx_dragon.glb"
const SKY_KNIGHT_MODEL:="res://assets/actors/b05_28_hollow_winged_knight.glb"
const SITE:=Vector2(-172,95)
var realm:Node3D
var origin:=Vector3.ZERO
var actors:Array[Dictionary]=[]
var palette:Array[StandardMaterial3D]=[]
var active:=false
var clock:=0.0
var restart_wait:=0.0
var damage_events:=0
var melee_events:=0
var punch_events:=0
var spell_events:=0
var casualties:=0
var cycles:=0
var force_show:=false
var flying_ready:=false
var building:=false
var prepared:=false
var spawn_id:=0
var model_cache:Array[PackedScene]=[]
var flybys:Array[Dictionary]=[]
var flyby_breath:Node3D
var next_breath:=1.5
var flyby_center:=Vector3.ZERO
var sky_dragon_floor:=0.0
var mountain_peak_y:=0.0
var flight_clock:=0.0

func setup(owner:Node3D)->void:
 realm=owner
 origin=Vector3(SITE.x,realm.height_at(SITE.x,SITE.y),SITE.y)
 flyby_center=Vector3(-3.5,realm.height_at(-3.5,-187.0)+18.0,-187.0)
 # The enormous sculpted Watching Mountain is NOT terrain height. Its
 # tallest peak is a scaled real mesh and the old western path intersected
 # it. Measure its actual transformed geometry once and put the complete
 # wing envelope above it, including the lowest point of each stroke.
 mountain_peak_y=realm.height_at(-74.0,-153.0)+74.0
 var mountain:Node3D=realm.find_child("GiantWatchingMountain",true,false) as Node3D
 if is_instance_valid(mountain):
  mountain_peak_y=-INF
  for child in mountain.find_children("*","MeshInstance3D",true,false):
   var mi:MeshInstance3D=child
   if is_instance_valid(mi.mesh):
    var bounds:AABB=mi.global_transform*mi.mesh.get_aabb()
    mountain_peak_y=maxf(mountain_peak_y,bounds.end.y)
  if not is_finite(mountain_peak_y):mountain_peak_y=realm.height_at(-74.0,-153.0)+74.0
 sky_dragon_floor=maxf(flyby_center.y+67.0,mountain_peak_y+23.0)
 for col in [Color(.15,.54,1.0),Color(1.0,.095,.24)]:
  var m:=StandardMaterial3D.new();m.albedo_color=col;m.emission_enabled=true;m.emission=col;m.emission_energy_multiplier=2.4;m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
  palette.append(m)
 # Most of these scenes are already present from normal enemies. Retain
 # the cached PackedScenes while the world runs; construction is staged.
 for name in ["demon_knight","monster","troll","goblin_king","goblin_warrior","b05_31_black_onyx_dragon","b05_28_hollow_winged_knight"]:
  var path:String="res://assets/actors/"+str(name)+".glb"
  if ResourceLoader.exists(path):model_cache.append(load(path))

func force_event()->void:
 # QA/drone uses the same normal encounter AI. It never fabricates an animation.
 force_show=true
 if actors.is_empty() or not active:_start()

func _prepare()->void:
 for entry in actors:
  if is_instance_valid(entry.actor) and not bool(entry.get("handed_off",false)):entry.actor.queue_free()
 actors.clear()
 active=false;building=true;prepared=false;spawn_id=0;clock=0.0;restart_wait=0.0
 damage_events=0;melee_events=0;punch_events=0;spell_events=0;casualties=0

func _build_next()->void:
 if not building:return
 var team:int=floori(float(spawn_id)/3.0)
 var sign:float=-1.0 if team==0 else 1.0
 match spawn_id%3:
  0:_spawn(team,"blade","demon_knight" if team==0 else "monster",Vector3(sign*11.0,0,-4.4),2.35)
  1:_spawn(team,"fist","troll" if team==0 else "goblin_king",Vector3(sign*11.0,0,3.4),2.0)
  2:_spawn(team,"caster","goblin_warrior",Vector3(sign*14.0,0,10.0),1.25)
 var last:Node3D=actors[-1].actor;last.visible=false
 if last.rig and is_instance_valid(last.rig.player):last.rig.player.active=false
 spawn_id+=1
 if spawn_id>=6:building=false;prepared=true

func _activate()->void:
 if not prepared:return
 active=true;prepared=false;cycles+=1;restart_wait=0.0
 for rec in actors:
  rec.actor.visible=true
  if rec.actor.rig and is_instance_valid(rec.actor.rig.player):rec.actor.rig.player.active=true

func _start()->void:
 # Deliberate inspection trigger can prepare immediately; ordinary exploration
 # uses one actor per physics frame while the player is still far away.
 _prepare()
 while building:_build_next()
 _activate()

func _spawn(team:int,role:String,path:String,offset:Vector3,s:float)->void:
 var n:=Actor.new();n.name=("MoonHost_" if team==0 else "EclipseHost_")+role;add_child(n)
 var p:=origin+offset;p.y=realm.height_at(p.x,p.z)+0.0
 n.configure("res://assets/actors/"+path+".glb","faction_"+role,240.0,p,s)
 var mat:=ShaderMaterial.new();mat.shader=GALAXY;mat.set_shader_parameter("astral_atlas",load("res://assets/actors/astral_galaxy_atlas.png"))
 mat.set_shader_parameter("tint",Color(.08,.08,.40) if team==0 else Color(.38,.025,.10))
 mat.set_shader_parameter("hot_tint",Color(.18,.55,1.0) if team==0 else Color(1.0,.27,.045))
 mat.set_shader_parameter("metallic_mix",.47)
 for raw in n.visual.find_children("*","MeshInstance3D",true,false):
  var mesh:=raw as MeshInstance3D
  if role!="caster":mesh.material_override=mat
  mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var wing:Node3D=null
 if role=="caster":n.set_meta("ground_caster",true)
 if role=="blade" and team==0:
  wing=Wings.new();n.add_child(wing);wing.build(s*2.35,mat,palette[team])
 actors.append({"actor":n,"role":role,"team":team,"home":p,"ready":.18+float(actors.size())*.13,"target":null,"windup":-1.0,"phase":float(actors.size())*.63,"wing":wing,"handed_off":false})

func _broom(n:Node3D,s:float,mat:Material)->void:
 var dark:=StandardMaterial3D.new();dark.albedo_color=Color(.11,.055,.035);dark.roughness=.9
 var broom:=Node3D.new();broom.name="SeatedBroom";n.add_child(broom);n.set_meta("broom",broom);n.set_meta("broom_scale",s)
 var shaft:=MeshInstance3D.new();var cyl:=CylinderMesh.new();cyl.height=s*1.95;cyl.top_radius=.035*s;cyl.bottom_radius=.045*s;cyl.radial_segments=6;shaft.mesh=cyl;shaft.material_override=dark
 broom.add_child(shaft);shaft.position=Vector3(0,0,-.08*s);shaft.rotation.x=PI*.5;shaft.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var bundle:=MeshInstance3D.new();var brush:=CylinderMesh.new();brush.height=s*.5;brush.top_radius=.055*s;brush.bottom_radius=.19*s;brush.radial_segments=7;bundle.mesh=brush;bundle.material_override=mat;broom.add_child(bundle);bundle.position=Vector3(0,0,.82*s);bundle.rotation.x=-PI*.5;bundle.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 BroomPose.apply(n)

func _ensure_flybys()->void:
 if flying_ready:return
 for i in range(flybys.size(),mini(flybys.size()+1,4)):
  var a:=Actor.new();a.name="AstralSkySentinel" if i==0 else ("ColossalEclipseSkyDragon" if i==3 else "AstralWingedSentinel");add_child(a)
  var p:=flyby_center+Vector3(i*7.0,0,-i*7.0)
  var s:=3.6 if i==0 else (2.95 if i==3 else 1.7)
  var model_path:=SKY_DRAGON_MODEL if i==3 else SKY_KNIGHT_MODEL
  a.configure(model_path,"dragon_sky_patrol" if i==3 else "sky_patrol",100.0,p,s)
  a.set_meta("sky_model",model_path)
  # Authored plate armor, halberd and real membrane wing geometry remain
  # visible. The former glowing stand-in was not recognizably a knight.
  for child in a.visual.find_children("*","MeshInstance3D",true,false):
   child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  if i!=3 and a.rig:a.set_meta("authored_sky_flight",a.rig.install_sky_knight_flight())
  var wing:Node3D=null
  # Both authored rigs own their membranes. Never append fake second wings.
  # Onyx travels a western sector; three knight lanes lie far to the east.
  var center:Vector3=[Vector3(48,8,0),Vector3(77,18,45),Vector3(80,25,-43),Vector3(-58,sky_dragon_floor-flyby_center.y,-17)][i]
  var radius:Vector2=[Vector2(20,39),Vector2(11,18),Vector2(11,19),Vector2(24,51)][i]
  var rate:float=[.36,.40,.34,.30][i]
  flybys.append({"actor":a,"wing":wing,"phase":float(i)*2.1,"dragon":i==3,"center":center,"radius":radius,"rate":rate})
  a.visible=false
 flying_ready=flybys.size()>=4

func update(dt:float,viewer:Vector3)->void:
 var distance:float=viewer.distance_to(origin)
 var near:bool=distance<120.0
 # Queue one full actor per update at 175m, before the encounter is visible.
 if distance<175.0 or force_show:
  if actors.is_empty() and not building:_prepare()
  if building:_build_next()
 if near or force_show:
  if prepared:_activate()
  if active:_patrol(dt,viewer)
  elif not building and not prepared:
   restart_wait+=dt
   if restart_wait>18.0:_prepare()
 elif not actors.is_empty():
  for rec in actors:
   if bool(rec.get("handed_off",false)):continue
   rec.actor.visible=false
   if rec.actor.rig and is_instance_valid(rec.actor.rig.player):rec.actor.rig.player.active=false
 var sky_distance:float=viewer.distance_to(flyby_center)
 var sky_near:bool=sky_distance<175.0
 if sky_distance<225.0:_ensure_flybys()
 if sky_near:flight_clock+=dt
 for f in flybys:
  var a:Node3D=f.actor
  a.visible=sky_near
  if a.rig and is_instance_valid(a.rig.player):a.rig.player.active=sky_near
  if not sky_near:continue
  var angle:float=flight_clock*float(f.rate)+float(f.phase)
  var radius:Vector2=f.radius
  var center:Vector3=f.center
  var heavy:bool=f.dragon
  # True continuous forward movement through separate air lanes. Altitude
  # follows a gentle climbing/descent curve tied to the stroke, not bobbing
  # a stationary model up/down. The knight's own path cannot intersect Onyx.
  var height:=sin(angle*1.5)* (5.0 if heavy else 2.5)
  var desired:=flyby_center+center+Vector3(cos(angle)*radius.x,height,sin(angle)*radius.y)
  desired.y=maxf(desired.y,realm.height_at(desired.x,desired.z)+(15.0 if heavy else 9.0))
  a.position=desired
  var tangent:=Vector3(-sin(angle)*radius.x,cos(angle*1.5)*(7.5 if heavy else 3.75),cos(angle)*radius.y)
  var yaw:=atan2(-tangent.x,-tangent.z)
  var horizontal:=Vector2(tangent.x,tangent.z).length()
  var bank:=clampf(float(f.rate)*radius.x*radius.y/maxf(20.,horizontal*horizontal),.11,.42)
  a.rotation.y=yaw
  a.rotation.x=clampf(atan2(tangent.y,maxf(1.0,horizontal)),-.29,.29) if heavy else -.40+.48*clampf(atan2(tangent.y,maxf(1.0,horizontal)),-.30,.30)
  a.rotation.z=bank
  if heavy:
   if a.rig:a.rig.dragon_locomotion(true,horizontal*float(f.rate))
  else:
   # Actual authored upper/fore/finger bone cycle, armed body and tucked
   # legs. A slight forward lean accompanies the nose-first lane tangent.
   if a.rig:a.rig.play_state("fly",horizontal*float(f.rate),.17)
  if a.has_meta("broom"):BroomPose.apply(a)
  if heavy:
   if flight_clock>=next_breath and not is_instance_valid(flyby_breath):
    if a.rig:a.trigger_anim("attack")
    flyby_breath=DragonBreath.new();a.add_child(flyby_breath);flyby_breath.configure("dragon_sky_patrol",24.0);flyby_breath.bind_jaw(a,"jaw_upper",-.8);next_breath=flight_clock+6.0
   if is_instance_valid(flyby_breath):
    var forward:=tangent.normalized()
    var mouth:=a.global_position+Vector3.UP*5.5+forward*4.0
    if a.rig and is_instance_valid(a.rig.skeleton):
     var sk:Skeleton3D=a.rig.skeleton;var j:=sk.find_bone("jaw_upper")
     if j>=0:mouth=sk.global_transform*sk.get_bone_global_pose(j).origin+forward*.8
    if not flyby_breath.step(dt,mouth,forward+Vector3.DOWN*.16):flyby_breath=null

func _patrol(dt:float,viewer:Vector3)->void:
 clock+=dt
 for rec in actors:
  if bool(rec.get("handed_off",false)):continue
  var a:Node3D=rec.actor
  if a.dead:continue
  a.visible=true
  if a.rig and is_instance_valid(a.rig.player):a.rig.player.active=true
  var casting:bool=rec.role=="caster"
  var battle:=get_parent()
  if battle.has_method("damage_enemy") and not force_show and not battle.campaign.chill and a.position.distance_to(viewer)<22.0:
   var id:String="goblin_shaman" if casting else ("undead_knight" if rec.role=="blade" else ("horned_minotaur" if int(rec.team)==0 else "goblin_warrior"))
   var spawn_point:Vector3=a.position;spawn_point.y=realm.height_at(spawn_point.x,spawn_point.z)
   if battle.has_method("spawn_roster") and battle.can_spawn_roster(id,spawn_point):
    var real:Node3D=battle.spawn_roster(id,spawn_point)
    if is_instance_valid(real):
     real.set_meta("wild_patrol",true);real.set_meta("spawn_phase",float(rec.phase))
     a.hide();a.queue_free();rec.handed_off=true
   continue
  # Patrol on separated local lanes; neither team acquires a target from the
  # hostile roster. Spellcasts and physical hitboxes are managed by battle.
  var phase_:float=clock*.24+float(rec.phase)
  var dest:Vector3=rec.home+Vector3(cos(phase_)*2.7,0,sin(phase_)*2.0)
  var flat:=dest-a.position;flat.y=0.0
  if flat.length()>.05:
   var speed:=1.4 if casting else .82
   a.position+=flat.normalized()*minf(flat.length(),speed*dt)
   a.rotation.y=lerp_angle(a.rotation.y,atan2(-flat.x,-flat.z),minf(1.0,dt*4.0))
  var target_y:float=realm.height_at(a.position.x,a.position.z)
  if casting and a.has_meta("broom"):target_y+=5.6+sin(clock*1.3+float(rec.phase))*.75
  a.position.y=lerpf(a.position.y,target_y,minf(dt*4.0,1.0))
  a.anim(dt,not casting and flat.length()>.05,1.0,false,0.82 if not casting else 0.0)
  if a.has_meta("broom"):BroomPose.apply(a)
  if is_instance_valid(rec.wing):rec.wing.animate(clock+float(rec.phase),.35)

